import 'dart:async';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:fire_course/auth/auth_service.dart';
import 'package:fire_course/chat/chat_service.dart';
import 'package:fire_course/group_chat/group_details_view.dart';
import 'package:fire_course/gemini/gemini_service.dart';
import 'package:fire_course/utils/reaction_picker.dart';
import 'package:flutter/material.dart';
import 'package:dash_chat_3/dash_chat_3.dart';
import 'package:intl/intl.dart' as intl;

import '../app/home.dart';
import '../theme/theme.dart';

class GroupChatView extends StatefulWidget {
  final String groupId;
  final String groupName;

  const GroupChatView({
    super.key,
    required this.groupId,
    required this.groupName,
  });

  @override
  State<GroupChatView> createState() => _GroupChatViewState();
}

class _GroupChatViewState extends State<GroupChatView> {
  late ChatUser _currentUser;
  ChatMessage? _replyMessage;
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _showEmojiPicker = false;
  bool _enableTranslate = false;

  final GeminiService _geminiService = GeminiService();
  final Map<String, String> _translations = {};
  final Set<String> _translatingIds = {};
  String? _currentlyTranslatingId;
  String _userLanguage = 'English';
  int _lastMessageCount = 0;
  bool _isProcessingBatch = false;

  void _toggleEmojiPicker() {
    if (_showEmojiPicker) {
      _focusNode.requestFocus();
      setState(() => _showEmojiPicker = false);
    } else {
      _focusNode.unfocus();
      setState(() => _showEmojiPicker = true);
    }
  }

  @override
  void initState() {
    super.initState();
    final authUser = AuthService.instance.currentUser;
    final profile = AuthService.instance.currentUserProfile;
    
    // Correctly initialize currentUser with profile displayName to avoid "Me" for others
    _currentUser = ChatUser(
      id: authUser?.uid ?? 'me',
      firstName: profile?['displayName'] ?? authUser?.displayName ?? 'User',
      profileImage: profile?['photoUrl'] ?? authUser?.photoURL,
    );

    _userLanguage = profile?['native_language'] ?? 'English';

    _focusNode.addListener(() {
      if (_focusNode.hasFocus && _showEmojiPicker) {
        setState(() => _showEmojiPicker = false);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Widget _buildReactionButton(String? messageId, Map<dynamic, dynamic> reactions) {
    if (messageId == null) return const SizedBox.shrink();
    
    return Builder(
      builder: (buttonContext) => IconButton(
        icon: Icon(Icons.add_reaction_outlined, size: 18, color: ColorTheme.textSecondary.withValues(alpha: 0.5)),
        onPressed: () {
          final RenderBox button = buttonContext.findRenderObject() as RenderBox;
          final RenderBox overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
          final RelativeRect position = RelativeRect.fromRect(
            Rect.fromPoints(
              button.localToGlobal(Offset.zero, ancestor: overlay),
              button.localToGlobal(button.size.bottomRight(Offset.zero), ancestor: overlay),
            ),
            Offset.zero & overlay.size,
          );

          showDialog(
            context: context,
            barrierColor: Colors.transparent,
            builder: (context) => Stack(
              children: [
                Positioned(
                  top: position.top - 50,
                  left: position.left - 50,
                  child: ReactionPicker(
                    onEmojiSelected: (emoji) {
                      ChatService.instance.toggleReaction(widget.groupId, messageId, emoji, true);
                      Navigator.pop(context);
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildReplyInBubble(ChatMessage replyTo, bool isMe) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            replyTo.user.firstName ?? 'User',
            style: TextStyle(
              color: isMe ? Colors.white70 : Colors.black54,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
          Text(
            replyTo.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isMe ? Colors.white60 : Colors.black45,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTranslationInBubble(String translation, bool isMe) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isMe ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: isMe ? Colors.white.withValues(alpha: 0.2) : Colors.black.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.translate, size: 12, color: isMe ? Colors.white70 : ColorTheme.primaryDark),
              const SizedBox(width: 6),
              Text(
                _userLanguage.toUpperCase(),
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: isMe ? Colors.white70 : ColorTheme.primaryDark, letterSpacing: 0.5),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            translation,
            style: TextStyle(color: isMe ? Colors.white.withValues(alpha: 0.9) : Colors.black87, fontSize: 15, fontStyle: FontStyle.italic),
          ),
        ],
      ),
    );
  }

  Widget _buildReactionBadge(Map<String, int> reactionCounts, bool isMe) {
    return Positioned(
      bottom: -10,
      right: isMe ? null : -5,
      left: isMe ? -5 : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 4)],
          border: Border.all(color: ColorTheme.inputBorder.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: reactionCounts.entries.map((e) {
            return Text("${e.key} ${e.value > 1 ? e.value : ''}", style: const TextStyle(fontSize: 10));
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildAvatar(ChatUser user) {
    final photoUrl = user.profileImage;
    return CircleAvatar(
      radius: 16,
      backgroundColor: ColorTheme.cardColor,
      backgroundImage: photoUrl != null && photoUrl.isNotEmpty
          ? (photoUrl.startsWith('assets/') ? AssetImage(photoUrl) : NetworkImage(photoUrl) as ImageProvider)
          : null,
      child: photoUrl == null || photoUrl.isEmpty ? const Icon(Icons.person, size: 20, color: ColorTheme.primaryDark) : null,
    );
  }

  Future<void> _translateMessage(ChatMessage message) async {
    final messageId = message.createdAt.toIso8601String() + message.text;
    if (_translations.containsKey(messageId) || _translatingIds.contains(messageId)) return;

    setState(() {
      _translatingIds.add(messageId);
      _currentlyTranslatingId = messageId;
    });

    try {
      final translation = await _geminiService.Translate(message.text, language: _userLanguage);
      if (mounted) {
        setState(() {
          _translations[messageId] = translation;
          _translatingIds.remove(messageId);
          if (_currentlyTranslatingId == messageId) {
            _currentlyTranslatingId = null;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _translatingIds.remove(messageId);
          if (_currentlyTranslatingId == messageId) {
            _currentlyTranslatingId = null;
          }
        });
      }
    }
  }

  Future<void> _translateBatch(List<ChatMessage> messages) async {
    if (_isProcessingBatch) return;
    _isProcessingBatch = true;
    
    final messageList = List<ChatMessage>.from(messages);
    
    for (var message in messageList) {
      final messageId = message.createdAt.toIso8601String() + message.text;
      if (!_translations.containsKey(messageId) && !_translatingIds.contains(messageId)) {
        await _translateMessage(message);
        await Future.delayed(const Duration(milliseconds: 500));
      }
    }
    
    _isProcessingBatch = false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorTheme.backgroundColor,
      appBar: AppBar(
        backgroundColor: ColorTheme.backgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: ColorTheme.primaryDark),
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => HomePage())),
        ),
        centerTitle: true,
        title: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => GroupDetailsView(groupId: widget.groupId),
              ),
            );
          },
          child: Column(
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
                    child: const Icon(
                      Icons.group,
                      color: ColorTheme.primaryDark,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    widget.groupName,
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F0E5),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  "GROUP CHAT",
                  style: TextStyle(
                    color: Color(0xFF4C7B4F),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
        ),
        toolbarHeight: 90,
      ),
      body: StreamBuilder<List<ChatMessage>>(
        stream: ChatService.instance.getGroupMessages(widget.groupId),
        builder: (context, snapshot) {
          final messages = snapshot.data ?? [];
          
          if (_enableTranslate && messages.isNotEmpty) {
            if (messages.length != _lastMessageCount) {
              _lastMessageCount = messages.length;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _translateBatch(messages);
              });
            }
          } else if (!_enableTranslate) {
            _lastMessageCount = 0;
          }

          return Column(
            children: [
              Expanded(
                child: DashChat3(
                  currentUser: _currentUser,
                  onSend: (ChatMessage m) async {
                    if (_replyMessage != null) {
                      m.replyTo = _replyMessage;
                      setState(() {
                        _replyMessage = null;
                      });
                    }
                    await ChatService.instance.sendGroupMessage(widget.groupId, m);
                  },
                  messages: messages,
                  messageOptions: MessageOptions(
                    showOtherUsersAvatar: true,
                    showCurrentUserAvatar: false,
                    messageRowBuilder: (message, previousMessage, nextMessage, isAfterDateSeparator, isBeforeDateSeparator) {
                      final isMe = message.user.id == _currentUser.id;
                      final messageId = message.customProperties?['messageId'];
                      final reactions = message.customProperties?['reactions'] as Map<dynamic, dynamic>? ?? {};
                      final isDeleted = message.customProperties?['isDeleted'] == true;
                      
                      final reactionCounts = <String, int>{};
                      reactions.values.forEach((emoji) {
                        reactionCounts[emoji as String] = (reactionCounts[emoji] ?? 0) + 1;
                      });

                      final decoration = BoxDecoration(
                        color: isDeleted 
                            ? (isMe ? ColorTheme.primaryDark.withValues(alpha: 0.5) : const Color(0xFFC4B6A6).withValues(alpha: 0.5))
                            : (isMe ? ColorTheme.primaryDark : const Color(0xFFC4B6A6)),
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(12),
                          topRight: const Radius.circular(12),
                          bottomLeft: Radius.circular(isMe ? 12 : 0),
                          bottomRight: Radius.circular(isMe ? 0 : 12),
                        ),
                      );

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                        child: Row(
                          mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (!isMe)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 2, right: 8),
                                child: _buildAvatar(message.user),
                              ),
                            GestureDetector(
                              onLongPress: () => _showActionMenu(context, message),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.7),
                                    decoration: decoration,
                                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                    child: Column(
                                      crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                                      children: [
                                        if (!isMe && !isDeleted)
                                          Padding(
                                            padding: const EdgeInsets.only(bottom: 4),
                                            child: Text(
                                              message.user.firstName ?? 'User',
                                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: ColorTheme.primaryDark),
                                            ),
                                          ),
                                        if (message.replyTo != null && !isDeleted) _buildReplyInBubble(message.replyTo!, isMe),
                                        Text(
                                          message.text,
                                          style: TextStyle(
                                            color: isMe ? Colors.white : Colors.black87, 
                                            fontSize: 16, 
                                            height: 1.4,
                                            fontStyle: isDeleted ? FontStyle.italic : FontStyle.normal,
                                          ),
                                        ),
                                        if (!isDeleted) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            intl.DateFormat.jm().format(message.createdAt),
                                            style: TextStyle(
                                              color: isMe ? Colors.white70 : Colors.black54,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ],
                                        if (_enableTranslate && !isDeleted) () {
                                          final mId = message.createdAt.toIso8601String() + message.text;
                                          final translation = _translations[mId];
                                          if (translation != null) {
                                            return _buildTranslationInBubble(translation, isMe);
                                          }
                                          return const SizedBox.shrink();
                                        }(),
                                      ],
                                    ),
                                  ),
                                  if (reactionCounts.isNotEmpty && !isDeleted) _buildReactionBadge(reactionCounts, isMe),
                                ],
                              ),
                            ),
                            if (!isMe && !isDeleted) _buildReactionButton(messageId, reactions),
                          ],
                        ),
                      );
                    },
                    avatarBuilder: (ChatUser user, Function? onPressAvatar, Function? onLongPressAvatar) {
                      return GestureDetector(
                        onTap: onPressAvatar as void Function()?,
                        onLongPress: onLongPressAvatar as void Function()?,
                        child: _buildAvatar(user),
                      );
                    },
                    onLongPressMessage: (message) {
                      _showActionMenu(context, message);
                    },
                  ),
                  messageListOptions: MessageListOptions(
                    chatFooterBuilder: _replyMessage != null ? _buildReplyPreview() : null,
                    dateSeparatorBuilder: (date) {
                      return Center(
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 20),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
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
                            intl.DateFormat.yMMMMd().format(date) ==
                                    intl.DateFormat.yMMMMd().format(DateTime.now())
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
                    textController: _controller,
                    focusNode: _focusNode,
                    alwaysShowSend: true,
                    inputMaxLines: 1,
                    cursorStyle: const CursorStyle(color: ColorTheme.primaryDark),
                    sendOnEnter: true,
                    inputDecoration: InputDecoration(
                      hintText: "Message group...",
                      hintStyle: TextStyle(color: Colors.grey[500]),
                      fillColor: Colors.white,
                      filled: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('not available right now coming soon'),
                                  duration: Duration(seconds: 2),
                                ),
                              );
                            },
                          ),
                          IconButton(
                            icon: Icon(
                              _showEmojiPicker ? Icons.keyboard : Icons.sentiment_satisfied_alt,
                              color: ColorTheme.primaryDark,
                              size: 22,
                            ),
                            onPressed: _toggleEmojiPicker,
                          ),
                        ],
                      ),
                    ),
                    inputToolbarPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    leading: [
                      Container(
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          color: _enableTranslate ? ColorTheme.primaryDark : const Color(0xFFF5EEE6),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFE5D8CF)),
                        ),
                        child: IconButton(
                          icon: Icon(
                            Icons.translate,
                            color: _enableTranslate ? Colors.white : ColorTheme.primaryDark,
                            size: 24,
                          ),
                          onPressed: () {
                            setState(() {
                              _enableTranslate = !_enableTranslate;
                            });
                          },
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
                ),
              ),
              if (_showEmojiPicker)
                SizedBox(
                  height: 250,
                  child: EmojiPicker(
                    textEditingController: _controller,
                    onEmojiSelected: (category, emoji) {
                      _controller.selection = TextSelection.fromPosition(
                        TextPosition(offset: _controller.text.length),
                      );
                    },
                    config: Config(
                      height: 250,
                      emojiViewConfig: EmojiViewConfig(
                        backgroundColor: ColorTheme.backgroundColor,
                        columns: 8,
                        emojiSizeMax: 28,
                      ),
                      categoryViewConfig: const CategoryViewConfig(
                        backgroundColor: ColorTheme.backgroundColor,
                        indicatorColor: ColorTheme.primaryDark,
                        iconColor: ColorTheme.textSecondary,
                        iconColorSelected: ColorTheme.primaryDark,
                        backspaceColor: ColorTheme.primaryDark,
                        dividerColor: Colors.transparent,
                      ),
                      bottomActionBarConfig: const BottomActionBarConfig(
                        backgroundColor: ColorTheme.inputBackground,
                        buttonColor: ColorTheme.inputBackground,
                        buttonIconColor: ColorTheme.primaryDark,
                      ),
                      searchViewConfig: const SearchViewConfig(
                        backgroundColor: ColorTheme.inputBackground,
                        buttonIconColor: ColorTheme.primaryDark,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildReplyPreview() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColorTheme.inputBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _replyMessage!.user.firstName ?? 'User',
                  style: const TextStyle(
                    color: ColorTheme.primaryDark,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                Text(
                  _replyMessage!.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ColorTheme.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 16),
            onPressed: () {
              setState(() {
                _replyMessage = null;
              });
            },
          ),
        ],
      ),
    );
  }

  void _showActionMenu(BuildContext context, ChatMessage message) {
    final isMe = message.user.id == _currentUser.id;
    final isDeleted = message.customProperties?['isDeleted'] == true;
    
    if (isDeleted) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: ColorTheme.backgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.reply, color: ColorTheme.primaryDark),
              title: const Text('Reply'),
              onTap: () {
                Navigator.pop(context);
                setState(() => _replyMessage = message);
              },
            ),
            if (isMe)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text('Delete', style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  _showDeleteConfirmation(message);
                },
              ),
            const SizedBox(height: 18),
          ],
        ),
      ),
    );
  }

  void _showDeleteConfirmation(ChatMessage message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: ColorTheme.backgroundColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete Message?', style: TextStyle(color: ColorTheme.primaryDark, fontWeight: FontWeight.bold)),
        content: const Text('This will delete the message for everyone in this chat.', style: TextStyle(color: ColorTheme.textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CANCEL', style: TextStyle(color: ColorTheme.textSecondary)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final messageId = message.customProperties?['messageId'];
              if (messageId != null) {
                try {
                  await ChatService.instance.deleteGroupMessage(widget.groupId, messageId);
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Failed to delete: $e')),
                    );
                  }
                }
              }
            },
            child: const Text('DELETE', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
