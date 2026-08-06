import 'dart:async';
import 'dart:convert' as convert;
import 'package:http/http.dart' as http;

class GeminiService {
  Future<String> Translate(String text, {String language = 'english'}) async {
    print("GeminiService: Starting translation for: ${text.substring(0, text.length > 20 ? 20 : text.length)}...");
    try {
      return await _executeWithRetry(text, language);
    } catch (e) {
      print("GeminiService: Final error: $e");
      return "Error: ${e.toString()}";
    }
  }

  Future<String> _executeWithRetry(String text, String language, {int attempts = 0}) async {
    if (attempts > 3) {
      print("GeminiService: Max retries reached for: $text");
      return "Failed after multiple retries";
    }

    try {
      final response = await http.post(
        Uri.parse("https://generativelanguage.googleapis.com/v1beta/interactions"),
        headers: {
          'Content-Type': 'application/json',
          "x-goog-api-key": "AQ.Ab8RN6LB_EFU4E9bEQhcVjej4du6EUg4cnLQqf7lysUjNdpv6w",
        },
        body: convert.jsonEncode({
          "model": "gemini-3.6-flash",
          "system_instruction": """Core requirement: accept any input text and output only its translation into the $language language; no extra commentary, metadata, formatting notes, or explanations.
Language detection: auto-detect source language when not provided.
Preserve original formatting: maintain punctuation, line breaks, markup (HTML/XML) and code blocks while translating visible text only.
Style/register: preserve tone, formality, and contextual intent.
Unknown terms: if a term cannot be translated, keep it the same.
Error handling: never add diagnostic text; return only translation or the standardized token.""",
          "input": text
        }),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final jsonData = convert.jsonDecode(response.body);
        final steps = jsonData['steps'];
        if (steps != null && steps.isNotEmpty) {
          final result = steps[1]['content'][0]['text'];
          print("GeminiService: Success!");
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

        print("GeminiService: Rate limited (429). Retrying in ${waitSeconds}s (Attempt ${attempts + 1})...");
        await Future.delayed(Duration(milliseconds: (waitSeconds * 1000).toInt()));
        return _executeWithRetry(text, language, attempts: attempts + 1);
      } else {
        print("GeminiService: HTTP ${response.statusCode} - ${response.reasonPhrase}");
        return "Error ${response.statusCode}: ${response.reasonPhrase}";
      }
    } on TimeoutException {
      print("GeminiService: Request timed out. Retrying...");
      return _executeWithRetry(text, language, attempts: attempts + 1);
    } catch (e) {
      print("GeminiService: Exception during request: $e");
      rethrow;
    }
  }
}
