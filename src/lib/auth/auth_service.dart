import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fire_course/notifications/notification_service.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../chat/presence_service.dart';

class AuthService {
  AuthService._internal();
  static final AuthService instance = AuthService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;

  User? get currentUser => _auth.currentUser;
  Map<String, dynamic>? _profile;
  Map<String, dynamic>? get currentUserProfile => _profile;

  static const String _kProfileCompleteKey = 'is_profile_complete';

  /// Sync FCM token for the current user
  Future<void> syncFCMToken() async {
    final token = await FirebaseMessaging.instance.getToken();
    if (token != null) {
      await NotificationService.updateTokenInFirestore(token);
    }
  }

  /// Save profile completion state locally
  Future<void> setProfileComplete(bool complete) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kProfileCompleteKey, complete);
  }

  /// Get profile completion state from local storage
  Future<bool> isProfileComplete() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kProfileCompleteKey) ?? false;
  }

  /// Sign in with email and password
  Future<User?> signInWithEmail(String email, String password) async {
    try {
      UserCredential cred = await _auth.signInWithEmailAndPassword(email: email, password: password);
      if (cred.user != null) {
        await getUserProfile(cred.user!.uid);
        await syncFCMToken();
      }
      return cred.user;
    } catch (e) {
      rethrow;
    }
  }

  /// Sign up with email and password
  Future<User?> signUpWithEmail(String email, String password) async {
    try {
      UserCredential newCred = await _auth.createUserWithEmailAndPassword(email: email, password: password);
      if (newCred.user != null) {
        await syncFCMToken();
      }
      return newCred.user;
    } on FirebaseAuthException catch (signUpError) {
      if (signUpError.code == 'email-already-in-use') {
        throw 'Wrong password for this account. Please try again.';
      }
      rethrow;
    } catch (e) {
      rethrow;
    }
  }

  /// Delete current user from Auth and Firestore
  Future<void> deleteCurrentUser() async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      final uid = user.uid;
      
      // Get profile to find username for deletion
      final profile = await getUserProfile(uid);
      
      final batch = _firestore.batch();
      
      // Delete user document
      batch.delete(_firestore.collection('users').doc(uid));
      
      // Delete username document if exists
      if (profile != null && profile['username'] != null) {
        batch.delete(_firestore.collection('usernames').doc(profile['username'].toString().toLowerCase()));
      }
      
      await batch.commit();
      
      // Delete from Auth
      await user.delete();
      _profile = null;
    } catch (e) {
      // If re-authentication is required, we might fail here, but sign out anyway
      await signOut();
      rethrow;
    }
  }

  /// Sign in with Google
  Future<User?> signInWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.authenticate();
      if (googleUser == null) return null;

      final GoogleSignInAuthentication googleAuth = googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );

      UserCredential userCredential = await _auth.signInWithCredential(credential);
      final user = userCredential.user;
      if (user != null) {
        _profile = await getUserProfile(user.uid);
        await syncFCMToken();
      }
      return user;
    } catch (e) {
      rethrow;
    }
  }

  /// Check if user has a profile in Firestore and return it
  Future<Map<String, dynamic>?> getUserProfile(String uid) async {
    try {
      DocumentSnapshot doc = await _firestore.collection('users').doc(uid).get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>?;
        if (data != null && data.containsKey('username')) {
          _profile = data;
          await setProfileComplete(true);
        }
        return data;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Update user profile data
  Future<void> updateUserProfile(String uid, Map<String, dynamic> data) async {
    try {
      final batch = _firestore.batch();
      final userRef = _firestore.collection('users').doc(uid);

      if (data.containsKey('username')) {
        final newUsername = data['username'].toString().toLowerCase();
        final oldProfile = await getUserProfile(uid);
        final oldUsername = oldProfile?['username']?.toString().toLowerCase();

        if (newUsername != oldUsername) {
          if (await isUsernameTaken(newUsername)) {
            throw 'Username is already taken';
          }

          if (oldUsername != null) {
            batch.delete(_firestore.collection('usernames').doc(oldUsername));
          }
          batch.set(_firestore.collection('usernames').doc(newUsername), {'uid': uid});
        }
      }

      batch.update(userRef, data);
      await batch.commit();
      await getUserProfile(uid); // Refresh local profile state
    } catch (e) {
      rethrow;
    }
  }

  /// Check if a username is already taken
  Future<bool> isUsernameTaken(String username) async {
    try {
      final doc = await _firestore.collection('usernames').doc(username.toLowerCase()).get();
      if (!doc.exists) return false;
      
      // If it exists, check if it belongs to the current user
      final data = doc.data();
      final ownerUid = data?['uid'] as String?;
      if (ownerUid == currentUser?.uid) {
        return false; // It's "available" because the current user owns it
      }
      
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Search users by username prefix, filtering out users who have blocked the current user
  /// This stream automatically refreshes when blocking status changes
  Stream<List<Map<String, dynamic>>> searchUsers(String query) {
    if (query.isEmpty) {
      return Stream.value([]);
    }

    final currentUserUid = currentUser?.uid;
    if (currentUserUid == null) return Stream.value([]);

    final lowercaseQuery = query.toLowerCase();
    
    final usersStream = _firestore
        .collection('users')
        .where('username', isGreaterThanOrEqualTo: lowercaseQuery)
        .where('username', isLessThanOrEqualTo: '$lowercaseQuery\uf8ff')
        .limit(20)
        .snapshots();

    final blockedByMeStream = _firestore
        .collection('users')
        .doc(currentUserUid)
        .collection('blockedUsers')
        .snapshots();

    final blockedByOthersStream = _firestore
        .collection('users')
        .doc(currentUserUid)
        .collection('blockedBy')
        .snapshots();

    final controller = StreamController<List<Map<String, dynamic>>>();
    
    QuerySnapshot? lastUsers;
    QuerySnapshot? lastBlockedByMe;
    QuerySnapshot? lastBlockedByOthers;

    void emitMerged() async {
      if (lastUsers == null || lastBlockedByMe == null || lastBlockedByOthers == null) return;

      final blockedByMeIds = lastBlockedByMe!.docs.map((doc) => doc.id).toSet();
      final blockedByOthersIds = lastBlockedByOthers!.docs.map((doc) => doc.id).toSet();

      final List<Map<String, dynamic>> results = [];
      for (var doc in lastUsers!.docs) {
        final data = doc.data() as Map<String, dynamic>?;
        if (data == null) continue;
        
        final uid = data['uid'] ?? '';
        
        if (uid != currentUserUid && !blockedByOthersIds.contains(uid)) {
          results.add({
            ...data,
            'isBlocked': blockedByMeIds.contains(uid),
          });
        }
      }
      if (!controller.isClosed) {
        controller.add(results);
      }
    }

    final sub1 = usersStream.listen((s) { lastUsers = s; emitMerged(); });
    final sub2 = blockedByMeStream.listen((s) { lastBlockedByMe = s; emitMerged(); });
    final sub3 = blockedByOthersStream.listen((s) { lastBlockedByOthers = s; emitMerged(); });

    controller.onCancel = () {
      sub1.cancel();
      sub2.cancel();
      sub3.cancel();
    };

    return controller.stream;
  }

  /// Legacy method kept for compatibility or updated to use getUserProfile
  Future<bool> hasProfile(String uid) async {
    final profile = await getUserProfile(uid);
    return profile != null;
  }

  Future<void> signOut() async {
    await updatePresence(false);
    PresenceService.instance.dispose();
    _profile = null;
    await setProfileComplete(false);
    await _auth.signOut();
  }

  /// Update user presence status in RTDB (and Firestore as fallback)
  Future<void> updatePresence(bool isOnline) async {
    final user = currentUser;
    if (user == null) return;

    await PresenceService.instance.setPresence(user.uid, isOnline);

    try {
      await _firestore.collection('users').doc(user.uid).update({
        'isOnline': isOnline,
        'lastSeen': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      // Ignored if Firestore rules fail or offline
    }
  }

  /// Add a contact for the current user
  Future<void> addContact(String contactUid) async {
    final user = currentUser;
    if (user == null) throw 'User not authenticated';
    if (user.uid == contactUid) throw 'You cannot add yourself as a contact';

    try {
      // Check if we are blocked by the user
      final blockedByDoc = await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('blockedBy')
          .doc(contactUid)
          .get();
      
      if (blockedByDoc.exists) {
        throw 'Cannot add this user to contacts';
      }

      await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('contacts')
          .doc(contactUid)
          .set({
        'addedAt': FieldValue.serverTimestamp(),
        'uid': contactUid,
      });
    } catch (e) {
      rethrow;
    }
  }

  /// Block a user
  Future<void> blockUser(String targetUid) async {
    final user = currentUser;
    if (user == null) throw 'User not authenticated';
    
    final batch = _firestore.batch();
    
    // Add to current user's blockedUsers
    batch.set(_firestore.collection('users').doc(user.uid).collection('blockedUsers').doc(targetUid), {
      'blockedAt': FieldValue.serverTimestamp(),
    });
    
    // Add to target user's blockedBy
    batch.set(_firestore.collection('users').doc(targetUid).collection('blockedBy').doc(user.uid), {
      'blockedAt': FieldValue.serverTimestamp(),
    });
    
    await batch.commit();
  }

  /// Unblock a user
  Future<void> unblockUser(String targetUid) async {
    final user = currentUser;
    if (user == null) throw 'User not authenticated';
    
    final batch = _firestore.batch();
    
    // Remove from current user's blockedUsers
    batch.delete(_firestore.collection('users').doc(user.uid).collection('blockedUsers').doc(targetUid));
    
    // Remove from target user's blockedBy
    batch.delete(_firestore.collection('users').doc(targetUid).collection('blockedBy').doc(user.uid));
    
    await batch.commit();
  }

  /// Check if a user is blocked by the current user
  Stream<bool> isUserBlocked(String targetUid) {
    final user = currentUser;
    if (user == null) return Stream.value(false);
    
    return _firestore
        .collection('users')
        .doc(user.uid)
        .collection('blockedUsers')
        .doc(targetUid)
        .snapshots()
        .map((snapshot) => snapshot.exists);
  }

  /// Get contacts for the current user, filtering out those who blocked us
  /// This stream automatically refreshes when blocking status changes
  Stream<List<Map<String, dynamic>>> getContacts() {
    final user = currentUser;
    if (user == null) return Stream.value([]);

    final contactsStream = _firestore
        .collection('users')
        .doc(user.uid)
        .collection('contacts')
        .snapshots();

    final blockedByMeStream = _firestore
        .collection('users')
        .doc(user.uid)
        .collection('blockedUsers')
        .snapshots();

    final blockedByOthersStream = _firestore
        .collection('users')
        .doc(user.uid)
        .collection('blockedBy')
        .snapshots();

    final controller = StreamController<List<Map<String, dynamic>>>();
    
    QuerySnapshot? lastContacts;
    QuerySnapshot? lastBlockedByMe;
    QuerySnapshot? lastBlockedByOthers;

    void emitMerged() async {
      if (lastContacts == null || lastBlockedByMe == null || lastBlockedByOthers == null) return;

      final blockedByMeIds = lastBlockedByMe!.docs.map((doc) => doc.id).toSet();
      final blockedByOthersIds = lastBlockedByOthers!.docs.map((doc) => doc.id).toSet();

      final List<Map<String, dynamic>> contacts = [];
      for (var doc in lastContacts!.docs) {
        final contactUid = doc.id;
        
        if (blockedByOthersIds.contains(contactUid)) continue;

        final profileDoc = await _firestore.collection('users').doc(contactUid).get();
        if (profileDoc.exists) {
          final data = profileDoc.data();
          if (data != null) {
            contacts.add({
              ...data,
              'isBlocked': blockedByMeIds.contains(contactUid),
            });
          }
        }
      }
      
      contacts.sort((a, b) {
        final nameA = (a['displayName'] ?? '').toString().toLowerCase();
        final nameB = (b['displayName'] ?? '').toString().toLowerCase();
        return nameA.compareTo(nameB);
      });

      if (!controller.isClosed) {
        controller.add(contacts);
      }
    }

    final sub1 = contactsStream.listen((s) { lastContacts = s; emitMerged(); });
    final sub2 = blockedByMeStream.listen((s) { lastBlockedByMe = s; emitMerged(); });
    final sub3 = blockedByOthersStream.listen((s) { lastBlockedByOthers = s; emitMerged(); });

    controller.onCancel = () {
      sub1.cancel();
      sub2.cancel();
      sub3.cancel();
    };

    return controller.stream;
  }

  /// Send password reset email
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } catch (e) {
      rethrow;
    }
  }
}
