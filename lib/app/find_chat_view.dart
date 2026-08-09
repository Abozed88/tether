import 'package:fire_course/auth/auth_service.dart';
import 'package:fire_course/chat/chat_view.dart';
import 'package:fire_course/theme/theme.dart';
import 'package:flutter/material.dart';

class FindChatView extends StatefulWidget {
  const FindChatView({super.key});

  @override
  State<FindChatView> createState() => _FindChatViewState();
}

class _FindChatViewState extends State<FindChatView> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.trim();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorTheme.backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: ColorTheme.primaryDark),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Find Someone',
          style: TextStyle(
            color: ColorTheme.primaryDark,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16),
            child: Container(
              decoration: BoxDecoration(
                color: ColorTheme.inputBackground,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: ColorTheme.inputBorder),
              ),
              child: TextField(
                controller: _searchController,
                autofocus: true,
                cursorColor: ColorTheme.primaryDark,
                style: const TextStyle(color: ColorTheme.primaryDark, fontSize: 18),
                decoration: InputDecoration(
                  hintText: 'Search by username...',
                  hintStyle: TextStyle(color: ColorTheme.textSecondary.withValues(alpha: 0.5)),
                  prefixIcon: const Icon(Icons.search, color: ColorTheme.textSecondary),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, color: ColorTheme.textSecondary),
                          onPressed: () => _searchController.clear(),
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: AuthService.instance.searchUsers(_searchQuery),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: ColorTheme.primaryDark));
                }

                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }

                final users = snapshot.data ?? [];

                if (users.isEmpty && _searchQuery.isNotEmpty) {
                  return const Center(
                    child: Text(
                      'No users found.',
                      style: TextStyle(color: ColorTheme.textSecondary, fontSize: 16),
                    ),
                  );
                }

                if (users.isEmpty) {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.person_search, size: 64, color: ColorTheme.inputBorder),
                        SizedBox(height: 16),
                        Text(
                          'Search for friends by their username',
                          style: TextStyle(color: ColorTheme.textSecondary),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  itemCount: users.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final user = users[index];
                    return _buildUserCard(user);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserCard(Map<String, dynamic> user) {
    final displayName = user['displayName'] ?? 'Tether User';
    final username = user['username'] ?? '';
    final photoUrl = user['photoUrl'] as String?;
    final isBlocked = user['isBlocked'] ?? false;

    return Opacity(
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
              child: photoUrl != null && photoUrl.isNotEmpty
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: photoUrl.startsWith('assets/') 
                          ? Image.asset(photoUrl, fit: BoxFit.cover)
                          : Image.network(photoUrl, fit: BoxFit.cover),
                    )
                  : const Icon(Icons.person, color: ColorTheme.primaryDark, size: 32),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        displayName,
                        style: const TextStyle(
                          color: ColorTheme.primaryDark,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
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
                  Text(
                    '@$username',
                    style: TextStyle(
                      color: ColorTheme.textSecondary.withValues(alpha: 0.7),
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: isBlocked ? Colors.grey : ColorTheme.primaryDark,
                borderRadius: BorderRadius.circular(12),
              ),
              child: IconButton(
                icon: const Icon(Icons.chat_bubble_outline, color: Colors.white, size: 20),
                onPressed: isBlocked
                    ? null
                    : () {
                        Navigator.of(context).push(MaterialPageRoute(builder: (context) => ChatView(currentChat: user)));
                      },
              ),
            ),
            if (user['uid'] != AuthService.instance.currentUser?.uid && !isBlocked) ...[
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(
                  color: ColorTheme.primaryDark,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: IconButton(
                  icon: const Icon(Icons.add_outlined, color: Colors.white, size: 20),
                  onPressed: () async {
                    try {
                      await AuthService.instance.addContact(user['uid']);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('${user['displayName'] ?? 'User'} added to contacts'),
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
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
