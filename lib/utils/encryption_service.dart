import 'package:encrypt/encrypt.dart';

class EncryptionService {
  EncryptionService._internal();
  static final EncryptionService instance = EncryptionService._internal();

  // 32-character key for AES-256
  static final _key = Key.fromUtf8('my32characterultrasecretkey12345');
  static final _iv = IV.fromUtf8('tetherfixediv123'); // Fixed 16-character IV
  static final _encrypter = Encrypter(AES(_key));

  /// Encrypts plain text
  String encrypt(String text) {
    if (text.isEmpty) return text;
    final encrypted = _encrypter.encrypt(text, iv: _iv);
    return encrypted.base64;
  }

  /// Decrypts encrypted text
  String decrypt(String encryptedText) {
    if (encryptedText.isEmpty) return encryptedText;
    try {
      final decrypted = _encrypter.decrypt64(encryptedText, iv: _iv);
      return decrypted;
    } catch (e) {
      // If decryption fails (e.g., message was not encrypted), return original text
      return encryptedText;
    }
  }
}
