import 'package:fire_course/app/home.dart';
import 'package:fire_course/auth/auth_service.dart';
import 'package:fire_course/auth/login.dart';
import 'package:fire_course/auth/profile_setup.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:fire_course/auth/firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // Initialize Google Sign-In with Web Client ID
    // Note: serverClientId is for Android/iOS backend, clientId is for Web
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

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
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
          return const AuthView();
        } else if (!isProfileComplete) {
          return const ProfileSetup();
        } else {
          return const HomePage();
        }
      },
    );
  }
}
