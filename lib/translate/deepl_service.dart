import 'dart:async';
import 'dart:convert' as convert;
import 'package:http/http.dart' as http;

class DeeplService {
  final String _apiKey = 'b8e07ce9-441d-47d9-bb7e-5c1593d6a2be:fx';
  final String _baseUrl = 'https://:deepl.com/translate';

  Future<String> Translate(String text, {String language = 'english'}) async {
    print("DeepLService: Starting translation for: ${text.substring(0, text.length > 20 ? 20 : text.length)}...");
    try {
      return await _executeWithRetry(text, language);
    } catch (e) {
      print("DeepLService: Final error: $e");
      return "Error: ${e.toString()}";
    }
  }

  Future<String> _executeWithRetry(String text, String targetLang,{int attempts = 0}) async{
    if (attempts > 3) {
      print("DeepLService: Max retries reached for: $text");
      return "Failed after multiple retries";
    }

    try{
      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: {
          'Authorization' : 'Deep-Auth-Key $_apiKey',
          'Content-Type' : 'application/json',
        },
        body: {
          'text' : [text],
          'target_lang' : targetLang.toUpperCase(),
        }
      ).timeout(const Duration(seconds: 15));

      print(response.body);
      if (response.statusCode == 200) {
        final jsonData = convert.jsonDecode(response.body);
        final translations = jsonData['translations'];
        if (translations != null && translations.isNotEmpty) {
          final result = translations[0]['text'];
          print("DeepLService: Success!");
          return result;
        }
        return "Translation failed: Unexpected format";
      } else if (response.statusCode == 429) {
        double waitSeconds = 2.0 * (attempts + 1);
        try {
          final errorData = convert.jsonDecode(response.body);
          final message = errorData['error']['message'] as String;
          final regExp = RegExp(r"retry in ([\d.]+)s");
          final match = regExp.firstMatch(message);
          if (match != null) {
            waitSeconds = double.parse(match.group(1)!) + 1.0;
          }
        } catch (_) {}

        print("DeepLService: Rate limited (429). Retrying in ${waitSeconds}s (Attempt ${attempts + 1})...");
        await Future.delayed(Duration(milliseconds: (waitSeconds * 1000).toInt()));
        return _executeWithRetry(text, targetLang, attempts: attempts + 1);
      } else {
        print("DeepLService: HTTP ${response.statusCode} - ${response.reasonPhrase}");
        return "Error ${response.statusCode}: ${response.reasonPhrase}";
      }
    } on TimeoutException {
      print("DeepLService: Request timed out. Retrying...");
      return _executeWithRetry(text, targetLang, attempts: attempts + 1);
    } catch (e) {
      print("DeepLService: Exception during request: $e");
      rethrow;
    }
  }
}