import 'package:fire_course/auth/auth_service.dart';
import 'package:fire_course/chat/chat_service.dart';
import 'package:fire_course/chat/chat_view.dart';
import 'package:fire_course/group_chat/group_chat_view.dart';
import 'package:fire_course/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skeletonizer/skeletonizer.dart';

class RecentsPageView extends StatelessWidget {
  const RecentsPageView({super.key});

  @override
  Widget build(BuildContext context) {
    final currentUser = AuthService.instance.currentUser;

    return Container(
      color: ColorTheme.backgroundColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 60, 24, 16),
            child: Text(
              'Recent Conversations',
              style: TextStyle(
                color: ColorTheme.primaryDark,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Expanded(
            child: currentUser == null
                ? const Center(child: Text('Please log in to see conversations'))
                : StreamBuilder<List<Map<String, dynamic>>>(
                    stream: ChatService.instance.getAllRecentConversations(currentUser.uid),
                    builder: (context, snapshot) {
                      late Widget widget;
                      final bool isWaiting = snapshot.connectionState == ConnectionState.waiting;
                      final bool hasData = snapshot.hasData;
                      
                      final bool isLoading = isWaiting || (!hasData && !snapshot.hasError);

                      if (snapshot.hasError) {
                        widget = Center(child: Text('Error: ${snapshot.error}'));
                      }

                      var recentChats = snapshot.data ?? [];

                      if (isLoading) {
                        recentChats = List.generate(5, (index) => {
                          'isGroup': false,
                          'otherUser': {'displayName': 'Loading User Name'},
                          'lastMessage': 'This is a loading message preview text...',
                          'lastMessageAt': Timestamp.now(),
                        });
                      }

                      if (!isLoading && recentChats.isEmpty) {
                        widget = Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.chat_bubble_outline, size: 64, color: ColorTheme.inputBorder),
                              const SizedBox(height: 16),
                              const Text(
                                'No conversations yet.',
                                style: TextStyle(color: ColorTheme.textSecondary, fontSize: 16),
                              ),
                              const Text(
                                'Start chatting with your contacts!',
                                style: TextStyle(color: ColorTheme.textSecondary, fontSize: 14),
                              ),
                            ],
                          ),
                        );
                      }
                      else if (!snapshot.hasError || isLoading) {
                        widget = ListView.separated(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 24, vertical: 8),
                          itemCount: recentChats.length,
                          separatorBuilder: (context, index) =>
                          const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final chat = recentChats[index];
                            return _buildRecentChatTile(context, chat);
                          },
                        );
                      }
                      return Skeletonizer(
                        enabled: isLoading,
                        child: widget
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentChatTile(BuildContext context, Map<String, dynamic> chat) {
    final isGroup = chat['isGroup'] == true;
    final otherUser = chat['otherUser'] as Map<String, dynamic>? ?? {};
    final lastMessage = chat['lastMessage'] ?? '';
    final lastMessageAt = chat['lastMessageAt'] as dynamic;
    final isBlocked = chat['isBlocked'] ?? false;
    
    final String photoUrl = isGroup ? '' : (otherUser['photoUrl'] as String? ?? '');
    final String displayName = isGroup 
        ? (chat['name'] ?? 'Group') 
        : (otherUser['displayName'] ?? 'Tether User');

    String timeStr = '';
    if (lastMessageAt != null) {
      final dateTime = lastMessageAt is DateTime ? lastMessageAt : (lastMessageAt as Timestamp).toDate();
      timeStr = DateFormat.jm().format(dateTime);
    }

    return GestureDetector(
      onTap: () {
        if (isBlocked) {
          _showUnblockDialog(context, otherUser);
          return;
        }
        if (isGroup) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => GroupChatView(
                groupId: chat['groupId'],
                groupName: displayName,
              ),
            ),
          );
        } else {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ChatView(currentChat: otherUser),
            ),
          );
        }
      },
      child: Opacity(
        opacity: isBlocked ? 0.6 : 1.0,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: ColorTheme.inputBorder.withValues(alpha: 0.5)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: ColorTheme.cardColor,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: isGroup
                    ? const Icon(Icons.group, color: ColorTheme.primaryDark, size: 32)
                    : (photoUrl.isNotEmpty
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: photoUrl.startsWith('assets/')
                                ? Image.asset(photoUrl, fit: BoxFit.cover)
                                : Image.network(photoUrl, fit: BoxFit.cover),
                          )
                        : const Icon(Icons.person, color: ColorTheme.primaryDark, size: 32)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  displayName,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: ColorTheme.primaryDark,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              if (isBlocked) ...[
                                const SizedBox(width: 8),
                                const Text(
                                  'Blocked',
                                  style: TextStyle(
                                    color: Colors.red,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Text(
                          timeStr,
                          style: TextStyle(
                            color: ColorTheme.textSecondary.withValues(alpha: 0.6),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      lastMessage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: ColorTheme.textSecondary.withValues(alpha: 0.8),
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showUnblockDialog(BuildContext context, Map<String, dynamic> user) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Unblock Contact?'),
        content: Text('Are you sure you want to unblock ${user['displayName']}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CANCEL', style: TextStyle(color: ColorTheme.textSecondary)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                await AuthService.instance.unblockUser(user['uid']);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('${user['displayName']} unblocked'),
                      backgroundColor: ColorTheme.primaryDark,
                    ),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e')),
                  );
                }
              }
            },
            child: const Text('UNBLOCK', style: TextStyle(color: ColorTheme.primaryDark, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
