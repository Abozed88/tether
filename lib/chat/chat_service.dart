import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dash_chat_3/dash_chat_3.dart';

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

    // Add message to subcollection
    await messagesRef.add(message.toJson());

    // Update chat metadata
    await chatRef.set({
      'lastMessage': message.text,
      'lastMessageAt': FieldValue.serverTimestamp(),
      'participants': chatId.split('_'),
    }, SetOptions(merge: true));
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
      return snapshot.docs.map((doc) => ChatMessage.fromJson(doc.data())).toList();
    });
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
            recentChats.add({
              ...data,
              'chatId': doc.id,
              'otherUser': userData,
            });
          }
        }
      }
      return recentChats;
    });
  }
}
