import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  debugPrint("Handling a background message: ${message.messageId}");
}

class NotificationService {
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  
  static StreamSubscription<QuerySnapshot>? _notificationSubscription;

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
      'chat_messages', 'Chat Messages',
      description: 'Notifications for incoming chat messages.',
      importance: Importance.max);

  static Future<void> initialize(Function(String?) onNotificationClick) async {
    FirebaseMessaging messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    
    final InitializationSettings settings = InitializationSettings(
      android: androidSettings,
    );

    await _localNotifications.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: (details) {
        onNotificationClick(details.payload);
      },
    );

    // Create channel
    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);

    // Listen for token refreshes
    messaging.onTokenRefresh.listen((newToken) {
      updateTokenInFirestore(newToken);
    });

    // Initial token sync if user is logged in
    final token = await messaging.getToken();
    if (token != null) {
      updateTokenInFirestore(token);
    }
  }

  /// Starts listening for notification metadata in Firestore (Spark Plan workaround)
  static void startForegroundListener() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // Cancel existing subscription if any
    _notificationSubscription?.cancel();

    _notificationSubscription = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('notifications')
        .snapshots()
        .listen((snapshot) {
      for (var change in snapshot.docChanges) {
        if (change.type == DocumentChangeType.added) {
          final data = change.doc.data();
          if (data != null) {
            final senderId = data['senderId'] as String?;
            final chatId = data['chatId'] as String?;

            if (senderId != null && chatId != null) {
              _showGenericNotification(senderId, chatId);
            }

            // Immediately delete the document to prevent duplicates
            change.doc.reference.delete();
          }
        }
      }
    });
  }

  static void stopListener() {
    _notificationSubscription?.cancel();
    _notificationSubscription = null;
  }

  /// Triggers a local notification without sensitive details
  static void _showGenericNotification(String senderId, String chatId) {
    _localNotifications.show(
      id: senderId.hashCode,
      title: "New Message",
      body: "You have a new message on Tether.",
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
      payload: senderId, // We use senderId as payload for navigation
    );
  }

  /// Update the current user's FCM token in Firestore
  static Future<void> updateTokenInFirestore(String token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .set({
          'fcmToken': token,
          'lastTokenUpdate': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        debugPrint("FCM Token updated for user: ${user.uid}");
      } catch (e) {
        debugPrint("Error updating FCM token: $e");
      }
    }
  }

  static void showForegroundNotification(RemoteMessage message) {
    RemoteNotification? notification = message.notification;
    AndroidNotification? android = message.notification?.android;
    
    if(notification != null && android!=null){
      _localNotifications.show(
        id: notification.hashCode,
        title: notification.title,
        body: notification.body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channel.id,
            _channel.name,
            channelDescription: _channel.description,
            icon: android.smallIcon,
            importance: Importance.max,
            priority: Priority.high
          )
        )
      );
    }
  }
}