# Implementation Plan: Real-time Chat Translation with Gemini

Implement an integrated translation system that automatically translates chat messages into the user's native language using Google's Gemini AI.

## User Review Required

> [!NOTE]
> **Performance & Cost**: Translations are performed on-demand and cached in the app's local state. Switching the toggle will trigger translations for all visible messages. Incoming messages will be translated automatically when the feature is active.

## Proposed Changes

### [Component] Chat UI (Translation Logic)

#### [MODIFY] [chat_view.dart](file:///C:/Users/Grandiose/Documents/flutter_projs/tether/lib/chat/chat_view.dart)
*   **State Management**:
    *   Add `GeminiService _geminiService = GeminiService()`.
    *   Add `Map<String, String> _translations = {}` to cache results (Key: Message Timestamp + Text).
    *   Add `String _userLanguage = 'English'`.
*   **Translation Engine**:
    *   `_handleTranslation(ChatMessage message)`: Asynchronous function that fetches translation if not already in cache.
    *   `_translateBatch(List<ChatMessage> messages)`: Triggers translation for multiple messages (e.g., when the feature is first turned on).
*   **UI Updates**:
    *   **Translate Button**: Update the `IconButton` in the input bar to toggle `_enableTranslate`. When turned on, it will immediately process all messages in the current snapshot.
    *   **Message Builder**: Modify `messageTextBuilder` to check if translation is enabled and if a translation exists in the cache. If so, render a secondary "translation bubble" inside or directly under the message text.
    *   **Auto-Translate**: In the `StreamBuilder` logic, detect new messages and trigger translation automatically if the toggle is active.

## Verification Plan

### Manual Verification
1.  **Enable Translation**:
    *   Tap the "Translate" button.
    *   Verify that all existing messages show a translation in your native language (e.g., Arabic or Spanish) after a brief loading period.
2.  **Real-time Incoming**:
    *   With translation ON, receive a message from another user.
    *   Verify the translation appears automatically under the original text.
3.  **Scroll Up**:
    *   Scroll to older messages.
    *   Verify that as they load into the list, they are also translated.
4.  **Disable Toggle**:
    *   Tap the button again.
    *   Verify the translation bubbles disappear instantly.
5.  **Language Check**:
    *   Change your native language in the Drawer/Drawer and verify the chat translates to the new target language.
