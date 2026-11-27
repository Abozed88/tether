import 'dart:async';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

class PresenceService {
  PresenceService._internal();
  static final PresenceService instance = PresenceService._internal();

  final FirebaseDatabase _database = FirebaseDatabase.instance;
  StreamSubscription<DatabaseEvent>? _connectedSub;

  /// Configure automatic presence detection for current user using .info/connected
  void configurePresence(String uid) {
    _connectedSub?.cancel();

    final statusRef = _database.ref('status/$uid');
    final connectedRef = _database.ref('.info/connected');

    _connectedSub = connectedRef.onValue.listen((event) async {
      final isConnected = event.snapshot.value as bool? ?? false;
      if (isConnected) {
        // Automatically set offline when connection drops or app is closed
        await statusRef.onDisconnect().set({
          'isOnline': false,
          'lastSeen': ServerValue.timestamp,
        });

        // Set status to online now
        await statusRef.set({
          'isOnline': true,
          'lastSeen': ServerValue.timestamp,
        });
      }
    });
  }

  /// Manually update online status (e.g. app lifecycle pause/resume, or sign out)
  Future<void> setPresence(String uid, bool isOnline) async {
    try {
      final statusRef = _database.ref('status/$uid');
      await statusRef.set({
        'isOnline': isOnline,
        'lastSeen': ServerValue.timestamp,
      });
    } catch (e) {
      debugPrint("Error setting presence in RTDB: $e");
    }
  }

  /// Listen to another user's online status
  Stream<Map<String, dynamic>> getUserPresence(String uid) {
    return _database.ref('status/$uid').onValue.map((event) {
      final val = event.snapshot.value;
      if (val is Map) {
        return Map<String, dynamic>.from(val);
      }
      return {'isOnline': false};
    });
  }

  /// Update typing status for a chat
  Future<void> setTypingStatus(String chatId, String uid, bool isTyping) async {
    try {
      final typingRef = _database.ref('typing/$chatId/$uid');
      if (isTyping) {
        await typingRef.onDisconnect().set(false);
        await typingRef.set(true);
      } else {
        await typingRef.set(false);
      }
    } catch (e) {
      debugPrint("Error setting typing status in RTDB: $e");
    }
  }

  /// Listen to typing status in a chat
  Stream<Map<String, dynamic>> getChatMetadata(String chatId) {
    return _database.ref('typing/$chatId').onValue.map((event) {
      final val = event.snapshot.value;
      if (val is Map) {
        return {'typing': Map<String, dynamic>.from(val)};
      }
      return {'typing': <String, dynamic>{}};
    });
  }

  void dispose() {
    _connectedSub?.cancel();
  }
}
