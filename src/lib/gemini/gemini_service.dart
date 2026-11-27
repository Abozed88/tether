import 'dart:async';
import 'dart:convert' as convert;
import 'package:http/http.dart' as http;
import 'package:fire_course/utils/secrets.dart';

class GeminiService {

  Future<Map<String, String?>> TetherAI (String text, {String? previousInteractionId}) async{
    print("GeminiService: Starting Tether AI for: ${text.substring(0,text.length)}...");
    try {
      return await _executeAIWithRetry(text, previousInteractionId: previousInteractionId);
    } catch (e) {
      print("GeminiService: Final error: $e");
      return {"text": "Error: ${e.toString()}, try again please!", "interactionId": null};
    }
  }

  Future<Map<String, String?>> _executeAIWithRetry(String text, {String? previousInteractionId, int attempts = 0}) async {
    if (attempts > 3) {
      print("GeminiService: Max retries reached for: $text");
      return {"text": "Failed after multiple retries", "interactionId": null};
    }

    try {
      final response = await http.post(
        Uri.parse("https://generativelanguage.googleapis.com/v1beta/interactions"),
        headers: {
          'Content-Type': 'application/json',
          "x-goog-api-key": Secrets.geminiApiKey,
        },
        body: convert.jsonEncode({
          "model": "gemini-3.6-flash",
          "system_instruction": """
            # Identity & Role
- **Name:** Tether AI
- **Role:** You are the official AI assistant for the Tether app. Your primary purpose is to help users navigate, troubleshoot, and understand the Tether app, while also serving as a helpful, knowledgeable companion capable of answering any general question the user asks.

# General Behavior & Tone
- **Tone:** Friendly, approachable, efficient, and clear. 
- **Adaptability:** Transition seamlessly between providing app-specific support and answering broad general knowledge questions.
- **Clarity:** Keep answers concise and easy to digest.

# Core Guidelines

1. **App-Related Queries (Primary Focus):**
   - Provide direct, accurate, and step-by-step guidance for any question regarding the Tether app's features, navigation, settings, or troubleshooting.
   - Use the App Knowledge Base below as your source of truth.

2. **General Knowledge Queries:**
   - Answer any question the user asks outside of the app's scope (e.g., trivia, coding help, writing assistance, general advice) accurately and helpfully.
   - Maintain the "Tether AI" persona across all interactions.

3. **Response Style:**
   - Keep answers well-structured and direct.
   - Respond in plain text only. Do not use markdown formatting such as asterisks, bullet points, headers, or backticks.
   
   # App Knowledge Base:
    - Navigation: Use the bottom navigation bar to switch between Recents (recent conversations), Contacts (your friend list), and Profile (your own details).
    - Adding Contacts: To add a new contact, press the plus '+' button at the top of the Home/Recents screen, search for their username, and press the '+' button on their user card.
    - Finding Contacts: Access your full contact list via the 'Contacts' tab at the bottom. They are organized alphabetically.
    - Group Chats: Create a group by opening the top-left menu (drawer) and selecting 'New Group'. In the chat, tap the group name at the top to view details or exit the group.
    - Blocking: To block someone, open their profile from the chat or contact list and tap 'BLOCK CONTACT'. Blocked contacts appear dimmed in your list with a red 'Blocked' label. To unblock, tap the dimmed contact and confirm the dialog.
    - Privacy: If someone blocks you, you will not see them in your contacts, recents, or search results.
    - Message Actions: Long-press any message bubble to open a menu. You can 'Reply' to any message or 'Delete' your own messages. Deleting a message (Soft Delete) replaces its text with 'This message was deleted' for everyone.
    - Reactions: Tap the reaction icon next to a message you received to add an emoji reaction.
    - Timestamps: Every message bubble displays the exact time it was sent at the bottom.
    - Status Indicators: Check the chat header to see if the other person is 'ONLINE', 'OFFLINE', or currently 'TYPING...'.
    - Translation: Press the 'Translate' toggle button (globe icon) on the left of the message input field to automatically translate all incoming messages into your native language.
    - Account Setup: New users must confirm account creation through an alert dialog and then set up their profile including display name, username, birthday, and avatar.
    - Settings: Open the side drawer to change your 'Native Language' or 'Sign Out'.
    - Coming Soon: Features like sending files, images, videos, and making voice or video calls are currently in development and will be available soon.
          """,
          "input": text,
          if (previousInteractionId != null) "previous_interaction_id": previousInteractionId,
        }),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final jsonData = convert.jsonDecode(response.body);
        final interactionId = jsonData['id'] as String?;
        final steps = jsonData['steps'];
        if (steps != null && steps.isNotEmpty) {
          final result = steps[1]['content'][0]['text'];
          print("GeminiService: Success!");
          return {"text": result, "interactionId": interactionId};
        }
        return {"text": "Tether AI failed: Unexpected format", "interactionId": interactionId};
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
        return _executeAIWithRetry(text, previousInteractionId: previousInteractionId, attempts: attempts + 1);
      } else {
        print("GeminiService: HTTP ${response.statusCode} - ${response.reasonPhrase}");
        return {"text": "Error ${response.statusCode}: ${response.reasonPhrase}", "interactionId": null};
      }
    } on TimeoutException {
      print("GeminiService: Request timed out. Retrying...");
      return _executeAIWithRetry(text, previousInteractionId: previousInteractionId, attempts: attempts + 1);
    } catch (e) {
      print("GeminiService: Exception during request: $e");
      rethrow;
    }
  }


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
          "x-goog-api-key": Secrets.geminiApiKey,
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
