# Implementation Plan - UI Enhancements (AI Button, Password Toggle, Contact Search)

This plan covers three UI improvements: adding a "Tether AI" button on the home screen, adding a password visibility toggle on the login page, and adding a search bar to the contacts list.

## Proposed Changes

### [Auth] Login Page Enhancements

#### [MODIFY] [login.dart](file:///C:/Users/Grandiose/Documents/flutter_projs/tether/lib/auth/login.dart)
- Add `bool _obscurePassword = true;` to `_AuthViewState`.
- Update `_buildTextField` to support a suffix icon for toggling visibility.
- Pass the toggle logic when building the password field.

### [App] Home Screen AI Access

#### [MODIFY] [home.dart](file:///C:/Users/Grandiose/Documents/flutter_projs/tether/lib/app/home.dart)
- Add a `FloatingActionButton` to the `Scaffold`.
- Style it as a circular button with the primary theme color.
- Configure `onPressed` to navigate to `ChatView` with a specialized "Tether AI" profile map.

### [App] Contacts Search

#### [MODIFY] [contacts_page_view.dart](file:///C:/Users/Grandiose/Documents/flutter_projs/tether/lib/app/contacts_page_view.dart)
- Add `TextEditingController _searchController` and `String _searchQuery` to state.
- Implement a search bar UI at the top of the contacts list (matching the style in `FindChatView`).
- Filter the stream data (contacts list) locally based on the `_searchQuery`.

## Verification Plan

### Manual Verification
1.  **Login Page**: Verify that clicking the "eye" icon toggles password visibility.
2.  **Home Screen**: Verify that the bottom circular button opens a chat window titled "Tether AI".
3.  **Contacts Page**: Verify that typing in the search bar filters the contact list by display name or username.
