# Plan: Implement Profile Editing Functionality

Implement inline editing for user profile details and allow changing the profile avatar on the `ProfilePageView`.

## User Review Required

> [!NOTE]
> For the "Username" edit, I will include a check for uniqueness, similar to the `ProfileSetup` screen.
> For the "Email" edit, I'll update the Firestore document, but changing the `FirebaseAuth` email would require additional verification steps which might be out of scope for a simple profile update. I will focus on updating the Firestore `email` field for now.

## Proposed Changes

### [Component] Authentication Service

#### [MODIFY] [auth_service.dart](file:///C:/Users/Grandiose/Documents/flutter_projs/tether/lib/auth/auth_service.dart)
*   Add `updateUserProfile(String uid, Map<String, dynamic> data)` to update user information in the `users` collection.
*   If the `username` is changed, ensure the `usernames` collection is also updated atomically using a batch.

### [Component] Profile Page

#### [MODIFY] [profile_page_view.dart](file:///C:/Users/Grandiose/Documents/flutter_projs/tether/lib/app/profile_page_view.dart)
*   **State Management**:
    *   Add `String? _editingField` to track which detail row is in edit mode.
    *   Add `TextEditingController _editController`.
*   **Inline Editing**:
    *   Update `_buildDetailRow` to show a `TextField` and a "check" (done) icon when in edit mode.
    *   When "done" is pressed, call `AuthService.instance.updateUserProfile` and refresh the local profile state.
*   **Avatar Selection**:
    *   Add an "edit" (pen) button over the profile image.
    *   On press, open a dialog to select a new avatar (reuse logic or avatars list from `ProfileSetup`).
    *   Save the new `photoUrl` to Firestore immediately.

## Verification Plan

### Manual Verification
1.  Navigate to the Profile tab.
2.  **Edit Details**:
    *   Press the edit icon on "Full Name".
    *   Type a new name and press the "done" icon.
    *   Verify the UI updates and the data is saved in Firestore.
    *   Repeat for other fields (Username, Birthday).
3.  **Edit Avatar**:
    *   Press the edit icon on the profile image.
    *   Select a new avatar from the dialog.
    *   Verify the profile image updates and is saved in Firestore.
