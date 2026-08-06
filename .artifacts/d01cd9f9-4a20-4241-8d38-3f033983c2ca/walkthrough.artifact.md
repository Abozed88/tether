# Walkthrough - Dynamic User Status (Online, Offline, Typing)

I have implemented real-time status indicators in the `ChatView` app bar. This allows users to see if their contact is currently online, offline, or typing a message.

## Changes Made

### Presence Management
- **AuthService**: Added `updatePresence(bool isOnline)` to update the user's status in Firestore.
- **HomePage**: Implemented `WidgetsBindingObserver` to automatically set the user as "Online" when the app is in the foreground and "Offline" when it's minimized or closed.

### Typing & Metadata
- **ChatService**:
    - Added `setTypingStatus` to track who is currently typing in a chat.
    - Added `getChatMetadata` and `getUserPresence` streams to listen for real-time updates.

### Dynamic UI in ChatView
- **Real-time Listeners**: The `ChatView` now subscribes to the other user's presence and the chat's metadata.
- **Typing Debouncer**: Added logic to detect when the user is typing and sync that state to Firestore, with a 2-second timeout to clear the "Typing" state after inactivity.
- **Responsive App Bar**: The status indicator in the app bar now updates dynamically:
    - **TYPING...** (Blue indicator)
    - **ONLINE** (Green indicator)
    - **OFFLINE** (Grey indicator)

## Verification Results

### Logic
- Presence is correctly updated on app start, life cycle changes (background/foreground), and sign-out.
- Typing status is debounced locally before being sent to Firestore to avoid excessive writes.

### UI
- The status container in `ChatView` changes its background color and text based on the incoming stream data.

> [!TIP]
> To test this locally, you can run two instances of the app (e.g., one on a simulator and one on a physical device) and observe the status changes in real-time.
