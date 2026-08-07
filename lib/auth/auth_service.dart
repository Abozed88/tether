import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fire_course/notifications/notification_service.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  Future<User?> authenticateWithEmail(String email, String password) async {
    try {
      UserCredential cred = await _auth.signInWithEmailAndPassword(email: email, password: password);
      if (cred.user != null) {
        await getUserProfile(cred.user!.uid);
        await syncFCMToken();
      }
      return cred.user;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found' || e.code == 'invalid-credential') {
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
        }
      }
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

  /// Search users by username prefix
  Stream<List<Map<String, dynamic>>> searchUsers(String query) {
    if (query.isEmpty) {
      return Stream.value([]);
    }

    final lowercaseQuery = query.toLowerCase();
    return _firestore
        .collection('users')
        .where('username', isGreaterThanOrEqualTo: lowercaseQuery)
        .where('username', isLessThanOrEqualTo: '$lowercaseQuery\uf8ff')
        .limit(10)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => doc.data()).toList();
    });
  }

  /// Legacy method kept for compatibility or updated to use getUserProfile
  Future<bool> hasProfile(String uid) async {
    final profile = await getUserProfile(uid);
    return profile != null;
  }

  Future<void> signOut() async {
    await updatePresence(false);
    _profile = null;
    await setProfileComplete(false);
    await _auth.signOut();
  }

  /// Update user presence status in Firestore
  Future<void> updatePresence(bool isOnline) async {
    final user = currentUser;
    if (user == null) return;

    try {
      await _firestore.collection('users').doc(user.uid).update({
        'isOnline': isOnline,
        'lastSeen': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print("Error updating presence: $e");
    }
  }

  /// Add a contact for the current user
  Future<void> addContact(String contactUid) async {
    final user = currentUser;
    if (user == null) throw 'User not authenticated';
    if (user.uid == contactUid) throw 'You cannot add yourself as a contact';

    try {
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

  /// Check if a user is already a contact
  Future<bool> isContact(String contactUid) async {
    final user = currentUser;
    if (user == null) return false;

    try {
      final doc = await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('contacts')
          .doc(contactUid)
          .get();
      return doc.exists;
    } catch (e) {
      return false;
    }
  }

  /// Get contacts for the current user
  Stream<List<Map<String, dynamic>>> getContacts() {
    final user = currentUser;
    if (user == null) return Stream.value([]);

    return _firestore
        .collection('users')
        .doc(user.uid)
        .collection('contacts')
        .snapshots()
        .asyncMap((snapshot) async {
      final List<Map<String, dynamic>> contacts = [];
      for (var doc in snapshot.docs) {
        final contactUid = doc.id;
        final profileDoc = await _firestore.collection('users').doc(contactUid).get();
        if (profileDoc.exists) {
          final data = profileDoc.data();
          if (data != null) {
            contacts.add(data);
          }
        }
      }
      // Sort contacts alphabetically by displayName
      contacts.sort((a, b) {
        final nameA = (a['displayName'] ?? '').toString().toLowerCase();
        final nameB = (b['displayName'] ?? '').toString().toLowerCase();
        return nameA.compareTo(nameB);
      });
      return contacts;
    });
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
