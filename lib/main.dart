import 'package:fire_course/app/home.dart';
import 'package:fire_course/auth/auth_service.dart';
import 'package:fire_course/auth/login.dart';
import 'package:fire_course/auth/profile_setup.dart';
import 'package:fire_course/notifications/notification_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:fire_course/auth/firebase_options.dart';

import 'chat/chat_view.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    
    await NotificationService.initialize((payload) {
      if (payload != null) {
        _handleManualNavigation(payload);
      }
    });
    
    _setupNotificationListeners();

    // Initialize Google Sign-In with Web Client ID
    const webClientId = '914968376513-08g86h3adeurg8a5gcjhg59rfhik2in1.apps.googleusercontent.com';

    await GoogleSignIn.instance.initialize(
      serverClientId: kIsWeb ? null : webClientId,
      clientId: kIsWeb ? webClientId : null,
    );
  } catch (e) {
    debugPrint("Initialization Error: $e");
    // We continue so the app doesn't stay on a white screen
  }

  runApp(const MyApp());
}

void _setupNotificationListeners() {
  // Foreground messages
  FirebaseMessaging.onMessage.listen((RemoteMessage message) {
    debugPrint("Foreground message received: ${message.notification?.title}");
    NotificationService.showForegroundNotification(message);
  });

  // When app is opened from a notification
  FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
    debugPrint("Notification clicked: ${message.data}");
    _handleNotificationClick(message);
  });

  // Handle initial message if app was terminated
  FirebaseMessaging.instance.getInitialMessage().then((RemoteMessage? message) {
    if (message != null) {
      debugPrint("Initial message received: ${message.data}");
      _handleNotificationClick(message);
    }
  });
}

Future<void> _handleNotificationClick(RemoteMessage message) async {
  final senderId = message.data['senderId'];
  if (senderId != null) {
    _handleManualNavigation(senderId);
  }
}

Future<void> _handleManualNavigation(String senderId) async {
  // Wait for auth to be ready if needed, but usually we just check if logged in
  final currentUser = AuthService.instance.currentUser;
  if (currentUser != null) {
    final profile = await AuthService.instance.getUserProfile(senderId);
    if (profile != null) {
      navigatorKey.currentState?.push(
        MaterialPageRoute(
          builder: (context) => ChatView(currentChat: profile),
        ),
      );
    }
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'Tether',
      home: const InitialWrapper(),
    );
  }
}

class InitialWrapper extends StatefulWidget {
  const InitialWrapper({super.key});

  @override
  State<InitialWrapper> createState() => _InitialWrapperState();
}

class _InitialWrapperState extends State<InitialWrapper> {
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: AuthService.instance.isProfileComplete(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return  Scaffold(
            body:  Container(
              decoration: const BoxDecoration(
                color: const Color(0xFFADADAD),
              ),
              child: Center(
                child: Image.asset("assets/backgrounded_logo.png")
              ),
            )
          );
        }

        final user = AuthService.instance.currentUser;
        final isProfileComplete = snapshot.data ?? false;

        if (user == null) {
          NotificationService.stopListener();
          return const AuthView();
        } else if (!isProfileComplete) {
          NotificationService.stopListener();
          return const ProfileSetup();
        } else {
          NotificationService.startForegroundListener();
          return const HomePage();
        }
      },
    );
  }
}
