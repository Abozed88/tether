# Implementation Plan: Link Notifications with Chat Service

This plan outlines how to integrate Firebase Cloud Messaging (FCM) into the chat workflow, ensuring users are notified of new messages.

## Proposed Changes

### [Component] Notification Service

#### [MODIFY] [notification_service.dart](file:///C:/Users/Grandiose/Documents/flutter_projs/tether/lib/notifications/notification_service.dart)
*   **`updateTokenInFirestore()`**:
    *   Retrieve the current FCM device token.
    *   Save it to the `users` document in Firestore for the current authenticated user.
*   **`setupTokenListeners()`**:
    *   Listen for token refreshes and update Firestore accordingly.
*   **`sendChatNotification(String recipientUid, String title, String body)`**:
    *   Fetch the recipient's FCM token from their user document.
    *   (Option 1 - Backend Required): Document that this should trigger a Cloud Function.
    *   (Option 2 - Client Side): Implement a placeholder or a helper to prepare the notification payload.
    *   *Decision*: I will implement the token management and a helper that prepares the payload. Actual delivery usually requires a backend, but I'll ensure the app is ready for it.

### [Component] Authentication Service

#### [MODIFY] [auth_service.dart](file:///C:/Users/Grandiose/Documents/flutter_projs/tether/lib/auth/auth_service.dart)
*   Trigger `NotificationService.updateTokenInFirestore()` after a successful sign-in and profile verification.

### [Component] Chat Service

#### [MODIFY] [chat_service.dart](file:///C:/Users/Grandiose/Documents/flutter_projs/tether/lib/chat/chat_service.dart)
*   Update `sendMessage` to include notification logic.
*   It should fetch the recipient's information and pass it to the notification service.

### [Component] Main Entry Point

#### [MODIFY] [main.dart](file:///C:/Users/Grandiose/Documents/flutter_projs/tether/lib/main.dart)
*   Refine `_setupNotificationListeners` to handle app navigation when a notification is clicked.
*   Ensure the user's token is updated upon app startup if they are already logged in.

## Verification Plan

### Automated Tests
- N/A (Mostly cloud integration)

### Manual Verification
1.  **Token Persistence**:
    *   Log in and verify that an `fcmToken` field appears in the user's Firestore document.
2.  **Foreground Notifications**:
    *   Use the Firebase Console to send a test message to the device token while the app is open.
    *   Verify the local notification appears.
3.  **Background Notifications**:
    *   Send a test message while the app is in the background and verify it appears.
