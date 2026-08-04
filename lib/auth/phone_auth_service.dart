import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class PhoneAuthService {
  PhoneAuthService._internal();
  static final PhoneAuthService instance = PhoneAuthService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String? _verificationId;

  Future<void> sendOtp({
    required String phoneNumber,
    required Function(String verificationId) onCodeSent,
    required Function(String message) onError,
  }) async {
    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        verificationCompleted: (PhoneAuthCredential credential) async {
          await _signInWithCredential(credential, (bool isOld, User user) {}, onError);
        },
        verificationFailed: (FirebaseAuthException e) {
          onError(e.message ?? 'Verification Failed.');
        },
        codeSent: (String verificationId, int? resendToken) {
          _verificationId = verificationId;
          onCodeSent(verificationId);
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          _verificationId = verificationId;
        },
        timeout: const Duration(seconds: 60),
      );
    } catch (e) {
      onError('Failed to send OTP: $e');
    }
  }

  Future<void> verifyOtp({
    required String otpCode,
    required Function(bool isOldAccount, User user) onSuccess,
    required Function(String message) onError,
  }) async {
    if (_verificationId == null) {
      onError('Verification ID is missing. Please request a new code.');
      return;
    }
    try {
      PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: otpCode,
      );
      await _signInWithCredential(credential, onSuccess, onError);
    } on FirebaseAuthException catch (e) {
      onError(e.message ?? 'Invalid OTP code.');
    } catch (e) {
      onError('An error occurred during authentication.');
    }
  }

  Future<void> _signInWithCredential(
    PhoneAuthCredential credential,
    Function(bool isOldAccount, User user) onSuccess,
    Function(String message) onError,
  ) async {
    try {
      UserCredential userCredential = await _auth.signInWithCredential(credential);
      User? user = userCredential.user;

      if (user != null) {
        bool isNewUser = userCredential.additionalUserInfo?.isNewUser ?? false;
        bool existInFirestore = await _checkIfUserExistInFirestore(user.uid);

        bool isOldAccount = !isNewUser && existInFirestore;

        if (!isOldAccount) {
          await _createNewUser(user);
        }
        onSuccess(isOldAccount, user);
      }
    } catch (e) {
      onError('Sign in failed: $e');
    }
  }

  Future<bool> _checkIfUserExistInFirestore(String uid) async {
    DocumentSnapshot doc = await _firestore.collection('users').doc(uid).get();
    return doc.exists;
  }

  Future<void> _createNewUser(User user) async {
    await _firestore.collection('users').doc(user.uid).set({
      'uid': user.uid,
      'phoneNumber': user.phoneNumber,
      'createdAt': FieldValue.serverTimestamp(),
      'displayName': '',
      'photoUrl': '',
    });
  }
}
