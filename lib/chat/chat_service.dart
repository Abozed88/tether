import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dash_chat_3/dash_chat_3.dart';
import 'package:fire_course/auth/auth_service.dart';
import 'package:fire_course/utils/encryption_service.dart';

class ChatService {
  ChatService._internal();
  static final ChatService instance = ChatService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get a consistent chat ID for two users
  String getChatId(String uid1, String uid2) {
    List<String> ids = [uid1, uid2];
    ids.sort();
    return ids.join('_');
  }

  /// Send a message to Firestore
  Future<void> sendMessage(String chatId, ChatMessage message) async {
    final chatRef = _firestore.collection('chats').doc(chatId);
    final messagesRef = chatRef.collection('messages');

    // Encrypt message text
    final encryptedText = EncryptionService.instance.encrypt(message.text);
    final messageData = message.toJson();
    messageData['text'] = encryptedText;

    // Add message to subcollection
    await messagesRef.add(messageData);

    // Update chat metadata
    await chatRef.set({
      'lastMessage': encryptedText,
      'lastMessageAt': FieldValue.serverTimestamp(),
      'participants': chatId.split('_'),
    }, SetOptions(merge: true));

    // Trigger notification logic (Spark Plan workaround: write metadata to Firestore)
    _writeNotificationMetadata(chatId, message);
  }

  /// Update typing status in a chat
  Future<void> setTypingStatus(String chatId, String uid, bool isTyping) async {
    try {
      await _firestore.collection('chats').doc(chatId).set({
        'typing': {
          uid: isTyping,
        }
      }, SetOptions(merge: true));
    } catch (e) {
      print("Error setting typing status: $e");
    }
  }

  /// Listen for chat metadata (like typing status)
  Stream<Map<String, dynamic>> getChatMetadata(String chatId) {
    return _firestore
        .collection('chats')
        .doc(chatId)
        .snapshots()
        .map((snapshot) => snapshot.data() ?? {});
  }

  /// Listen for user presence status
  Stream<Map<String, dynamic>> getUserPresence(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .snapshots()
        .map((snapshot) => snapshot.data() ?? {});
  }

  /// Writes notification metadata to the recipient's personal collection
  Future<void> _writeNotificationMetadata(String chatId, ChatMessage message) async {
    final participants = chatId.split('_');
    final recipientUid = participants.firstWhere((id) => id != message.user.id, orElse: () => '');
    
    if (recipientUid.isEmpty || recipientUid == 'tether_ai') return;
    
    try {
      await _firestore
          .collection('users')
          .doc(recipientUid)
          .collection('notifications')
          .add({
        'senderId': message.user.id,
        'chatId': chatId,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print("Error writing notification metadata: $e");
    }
  }

  /// Listen for messages in a chat
  Stream<List<ChatMessage>> getMessages(String chatId) {
    return _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data();
        _decryptMessageData(data);
        return ChatMessage.fromJson(data);
      }).toList();
    });
  }

  /// Recursively decrypt message data including replyTo
  void _decryptMessageData(Map<String, dynamic> data) {
    if (data.containsKey('text')) {
      data['text'] = EncryptionService.instance.decrypt(data['text']);
    }
    if (data.containsKey('replyTo') && data['replyTo'] != null) {
      _decryptMessageData(data['replyTo'] as Map<String, dynamic>);
    }
  }

  /// Get recent chats for a user
  Stream<List<Map<String, dynamic>>> getRecentChats(String uid) {
    return _firestore
        .collection('chats')
        .where('participants', arrayContains: uid)
        .orderBy('lastMessageAt', descending: true)
        .snapshots()
        .asyncMap((snapshot) async {
      final List<Map<String, dynamic>> recentChats = [];
      for (var doc in snapshot.docs) {
        final data = doc.data();
        final participants = List<String>.from(data['participants'] ?? []);
        final otherUid = participants.firstWhere((id) => id != uid, orElse: () => '');

        if (otherUid.isNotEmpty) {
          final userDoc = await _firestore.collection('users').doc(otherUid).get();
          if (userDoc.exists) {
            final userData = userDoc.data();
            // Decrypt last message
            String decryptedLastMessage = data['lastMessage'] ?? '';
            if (decryptedLastMessage.isNotEmpty) {
              decryptedLastMessage = EncryptionService.instance.decrypt(decryptedLastMessage);
            }

            recentChats.add({
              ...data,
              'lastMessage': decryptedLastMessage,
              'chatId': doc.id,
              'otherUser': userData,
            });
          }
        }
      }
      return recentChats;
    });
  }

  /// Create a new group
  Future<String> createGroup(String name, List<String> memberUids) async {
    final groupRef = _firestore.collection('groups').doc();
    final currentUid = AuthService.instance.currentUser?.uid;
    
    final allMembers = Set<String>.from(memberUids);
    if (currentUid != null) allMembers.add(currentUid);

    await groupRef.set({
      'name': name,
      'members': allMembers.toList(),
      'createdBy': currentUid,
      'createdAt': FieldValue.serverTimestamp(),
      'lastMessage': 'Group created',
      'lastMessageAt': FieldValue.serverTimestamp(),
      'isGroup': true,
    });

    return groupRef.id;
  }

  /// Send a message to a group
  Future<void> sendGroupMessage(String groupId, ChatMessage message) async {
    final groupRef = _firestore.collection('groups').doc(groupId);
    final messagesRef = groupRef.collection('messages');

    // Encrypt message text
    final encryptedText = EncryptionService.instance.encrypt(message.text);
    final messageData = message.toJson();
    messageData['text'] = encryptedText;

    // Add message to subcollection
    await messagesRef.add(messageData);

    // Update group metadata
    await groupRef.update({
      'lastMessage': encryptedText,
      'lastMessageAt': FieldValue.serverTimestamp(),
    });
  }

  /// Listen for messages in a group
  Stream<List<ChatMessage>> getGroupMessages(String groupId) {
    return _firestore
        .collection('groups')
        .doc(groupId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data();
        _decryptMessageData(data);
        return ChatMessage.fromJson(data);
      }).toList();
    });
  }

  /// Get recent groups for a user
  Stream<List<Map<String, dynamic>>> getRecentGroups(String uid) {
    return _firestore
        .collection('groups')
        .where('members', arrayContains: uid)
        .orderBy('lastMessageAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data();
        // Decrypt last message
        String decryptedLastMessage = data['lastMessage'] ?? '';
        if (decryptedLastMessage.isNotEmpty && decryptedLastMessage != 'Group created') {
          decryptedLastMessage = EncryptionService.instance.decrypt(decryptedLastMessage);
        }
        return {
          ...data,
          'groupId': doc.id,
          'lastMessage': decryptedLastMessage,
        };
      }).toList();
    });
  }

  /// Get all recent conversations (1v1 and groups)
  Stream<List<Map<String, dynamic>>> getAllRecentConversations(String uid) {
    final chatsStream = getRecentChats(uid);
    final groupsStream = getRecentGroups(uid);

    return _mergeRecentStreams(chatsStream, groupsStream);
  }

  Stream<List<Map<String, dynamic>>> _mergeRecentStreams(
    Stream<List<Map<String, dynamic>>> chats,
    Stream<List<Map<String, dynamic>>> groups,
  ) {
    final controller = StreamController<List<Map<String, dynamic>>>();
    List<Map<String, dynamic>> lastChats = [];
    List<Map<String, dynamic>> lastGroups = [];

    void emitMerged() {
      final merged = [...lastChats, ...lastGroups];
      merged.sort((a, b) {
        final dateA = a['lastMessageAt'] as dynamic;
        final dateB = b['lastMessageAt'] as dynamic;
        if (dateA == null || dateB == null) return 0;
        
        final timeA = dateA is DateTime ? dateA : (dateA as Timestamp).toDate();
        final timeB = dateB is DateTime ? dateB : (dateB as Timestamp).toDate();
        return timeB.compareTo(timeA);
      });
      if (!controller.isClosed) {
        controller.add(merged);
      }
    }

    final chatSub = chats.listen((c) {
      lastChats = c;
      emitMerged();
    });

    final groupSub = groups.listen((g) {
      lastGroups = g;
      emitMerged();
    });

    controller.onCancel = () {
      chatSub.cancel();
      groupSub.cancel();
    };

    return controller.stream;
  }
}
