import 'package:fire_course/auth/auth_service.dart';
import 'package:fire_course/chat/chat_service.dart';
import 'package:flutter/material.dart';
import 'package:dash_chat_3/dash_chat_3.dart';
import 'package:intl/intl.dart' as intl;

import '../theme/theme.dart';

class ChatView extends StatefulWidget {
  const ChatView({super.key, required this.currentChat});
  final Map<String, dynamic> currentChat;

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  late ChatUser _currentUser;
  late ChatUser _otherUser;
  late String _chatId;

  @override
  void initState() {
    super.initState();
    final authUser = AuthService.instance.currentUser;
    _currentUser = ChatUser(
      id: authUser?.uid ?? 'me',
      firstName: authUser?.displayName ?? 'Me',
      profileImage: authUser?.photoURL,
    );
    _otherUser = ChatUser(
      id: widget.currentChat['uid'] ?? 'other',
      firstName: widget.currentChat['displayName'] ?? 'User',
      profileImage: widget.currentChat['photoUrl'],
    );
    _chatId = ChatService.instance.getChatId(_currentUser.id, _otherUser.id);
  }

  @override
  Widget build(BuildContext context) {
    final String displayName = widget.currentChat['displayName'] ?? 'Tether User';
    final photoUrl = widget.currentChat['photoUrl'] as String?;

    return Scaffold(
      backgroundColor: ColorTheme.backgroundColor,
      appBar: AppBar(
        backgroundColor: ColorTheme.backgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: ColorTheme.primaryDark),
          onPressed: () => Navigator.pop(context),
        ),
        centerTitle: true,
        title: Column(
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: ColorTheme.cardColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: photoUrl != null && photoUrl.isNotEmpty
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: photoUrl.startsWith('assets/')
                              ? Image.asset(photoUrl, fit: BoxFit.cover)
                              : Image.network(photoUrl, fit: BoxFit.cover),
                        )
                      : const Icon(Icons.person, color: ColorTheme.primaryDark, size: 24),
                ),
                const SizedBox(width: 12),
                Text(
                  displayName,
                  style: const TextStyle(
                    color: ColorTheme.primaryDark,
                    fontSize: 20,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F0E5),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: Color(0xFF4C7B4F),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    "ONLINE",
                    style: TextStyle(
                      color: Color(0xFF4C7B4F),
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.more_vert, color: ColorTheme.primaryDark),
            onPressed: () {},
          ),
        ],
        toolbarHeight: 90,
      ),
      body: StreamBuilder<List<ChatMessage>>(
        stream: ChatService.instance.getMessages(_chatId),
        builder: (context, snapshot) {
          final messages = snapshot.data ?? [];

          return DashChat3(
            currentUser: _currentUser,
            onSend: (ChatMessage m) {
              ChatService.instance.sendMessage(_chatId, m);
            },
            messages: messages,
            messageOptions: MessageOptions(
              showOtherUsersAvatar: false,
              showCurrentUserAvatar: false,
              messageDecorationBuilder: (message, previousMessage, nextMessage) {
                final isMe = message.user.id == _currentUser.id;
                return BoxDecoration(
                  color: isMe ? ColorTheme.primaryDark : const Color(0xFFC4B6A6),
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(12),
                    topRight: const Radius.circular(12),
                    bottomLeft: Radius.circular(isMe ? 12 : 0),
                    bottomRight: Radius.circular(isMe ? 0 : 12),
                  ),
                );
              },
              messageTextBuilder: (message, previousMessage, nextMessage) {
                final isMe = message.user.id == _currentUser.id;
                return Text(
                  message.text,
                  style: TextStyle(
                    color: isMe ? Colors.white : Colors.black87,
                    fontSize: 16,
                    height: 1.4,
                  ),
                );
              },
              messagePadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              showTime: true,
              timeFormat: intl.DateFormat.jm(),
            ),
            messageListOptions: MessageListOptions(
              dateSeparatorBuilder: (date) {
                return Center(
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 20),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      intl.DateFormat.yMMMMd().format(date) == intl.DateFormat.yMMMMd().format(DateTime.now())
                          ? "Today"
                          : intl.DateFormat.yMMMMd().format(date),
                      style: const TextStyle(
                        color: ColorTheme.textSecondary,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                );
              },
            ),
            inputOptions: InputOptions(
              alwaysShowSend: true,
              inputMaxLines: 1,
              cursorStyle: CursorStyle(color: ColorTheme.primaryDark),
              inputDecoration: InputDecoration(
                hintText: "Type a message...",
                hintStyle: TextStyle(color: Colors.grey[500]),
                fillColor: Colors.white,
                filled: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE5D8CF)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE5D8CF)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: ColorTheme.primaryDark),
                ),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.attach_file, color: Colors.grey, size: 22),
                      onPressed: () {},
                    ),
                    IconButton(
                      icon: const Icon(Icons.sentiment_satisfied_alt, color: Colors.grey, size: 22),
                      onPressed: () {},
                    ),
                  ],
                ),
              ),
              inputToolbarPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              leading: [
                Container(
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5EEE6),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE5D8CF)),
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.translate, color: ColorTheme.primaryDark, size: 24),
                    onPressed: () {},
                  ),
                ),
              ],
              sendButtonBuilder: (send) => Container(
                margin: const EdgeInsets.only(left: 8),
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: ColorTheme.primaryDark,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: IconButton(
                  icon: const Icon(Icons.send, color: Colors.white, size: 24),
                  onPressed: send,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
