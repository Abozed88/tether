import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fire_course/auth/auth_service.dart';
import 'package:fire_course/chat/chat_service.dart';
import 'package:fire_course/chat/chat_view.dart';
import 'package:fire_course/group_chat/group_chat_view.dart';
import 'package:fire_course/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class RecentsPageView extends StatefulWidget {
  const RecentsPageView({super.key});

  @override
  State<RecentsPageView> createState() => _RecentsPageViewState();
}

class _RecentsPageViewState extends State<RecentsPageView> {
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
                fontSize: 32,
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
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator(color: ColorTheme.primaryDark));
                      }

                      if (snapshot.hasError) {
                        return Center(child: Text('Error: ${snapshot.error}'));
                      }

                      final recentChats = snapshot.data ?? [];

                      if (recentChats.isEmpty) {
                        return Center(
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

                      return ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                        itemCount: recentChats.length,
                        separatorBuilder: (context, index) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final chat = recentChats[index];
                          return _buildRecentChatTile(chat);
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentChatTile(Map<String, dynamic> chat) {
    final isGroup = chat['isGroup'] == true;
    final otherUser = chat['otherUser'] as Map<String, dynamic>? ?? {};
    final lastMessage = chat['lastMessage'] ?? '';
    final lastMessageAt = chat['lastMessageAt'] as dynamic;
    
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
                      Text(
                        displayName,
                        style: const TextStyle(
                          color: ColorTheme.primaryDark,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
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
    );
  }
}
