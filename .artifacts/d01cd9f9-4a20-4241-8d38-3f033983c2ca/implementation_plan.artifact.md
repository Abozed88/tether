# Implementation Plan - Dynamic User Status (Online, Offline, Typing)

This plan outlines the steps to implement real-time status indicators in the `ChatView` app bar, reflecting whether the contact is online, offline, or currently typing.

## User Review Required

> [!IMPORTANT]
> The "Typing" status will be managed per chat. When a user types, it updates a field in the chat document. The "Online/Offline" status will be managed globally per user in their profile document.

## Proposed Changes

### [Auth] Presence Management

#### [MODIFY] [auth_service.dart](file:///C:/Users/Grandiose/Documents/flutter_projs/tether/lib/auth/auth_service.dart)
- Add `updatePresence(bool isOnline)` to update `isOnline` and `lastSeen` in the user's Firestore document.

#### [MODIFY] [home.dart](file:///C:/Users/Grandiose/Documents/flutter_projs/tether/lib/app/home.dart)
- Implement `WidgetsBindingObserver` to detect when the app goes to background or foreground and call `updatePresence` accordingly.
- Call `updatePresence(true)` in `initState` and `updatePresence(false)` when signing out.

### [Chat] Status & Metadata

#### [MODIFY] [chat_service.dart](file:///C:/Users/Grandiose/Documents/flutter_projs/tether/lib/chat/chat_service.dart)
- Add `setTypingStatus(String chatId, bool isTyping)` to update a `typing` map in the chat document: `typing: { uid: true/false }`.
- Add `getChatMetadata(String chatId)` stream to listen for changes in the chat document (for typing status).
- Add `getUserPresence(String uid)` stream to listen for changes in a specific user's document (for online/offline status).

### [Chat] UI Integration

#### [MODIFY] [chat_view.dart](file:///C:/Users/Grandiose/Documents/flutter_projs/tether/lib/chat/chat_view.dart)
- Add listeners to the other user's presence and the chat's typing status.
- Add a listener to `_controller` to call `setTypingStatus` when the current user types.
- Implement debouncing for the typing status (e.g., set to `false` after 2 seconds of inactivity).
- Update the App Bar to display the current state:
    - **Typing...** (highest priority)
    - **ONLINE**
    - **OFFLINE** (or "Last seen X")

## Verification Plan

### Manual Verification
1.  **Presence**: Open the app on one device/simulator and see if the other device reflects "ONLINE". Minimize the app and see if it changes to "OFFLINE".
2.  **Typing**: Start typing on one device and verify the "Typing..." indicator appears on the other device's app bar. Stop typing and verify it disappears after a short delay.
