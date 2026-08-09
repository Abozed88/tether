import 'package:fire_course/auth/auth_service.dart';
import 'package:fire_course/chat/chat_view.dart';
import 'package:fire_course/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

class ContactsPageView extends StatefulWidget {
  const ContactsPageView({super.key});

  @override
  State<ContactsPageView> createState() => _ContactsPageViewState();
}

class _ContactsPageViewState extends State<ContactsPageView> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.trim().toLowerCase();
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
    return Container(
      color: ColorTheme.backgroundColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 60, 24, 0),
            child: Text(
              'Contacts',
              style: TextStyle(
                color: ColorTheme.primaryDark,
                fontSize: 32,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16),
            child: Container(
              decoration: BoxDecoration(
                color: ColorTheme.inputBackground,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: ColorTheme.inputBorder),
              ),
              child: TextField(
                controller: _searchController,
                cursorColor: ColorTheme.primaryDark,
                style: const TextStyle(color: ColorTheme.primaryDark, fontSize: 18),
                decoration: InputDecoration(
                  hintText: 'Search contacts...',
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
              stream: AuthService.instance.getContacts(),
              builder: (context, snapshot) {
                late Widget widget;
                final bool isWaiting = snapshot.connectionState == ConnectionState.waiting;
                final bool hasData = snapshot.hasData;
                
                isLoading = isWaiting || (!hasData && !snapshot.hasError);

                var contacts = snapshot.data ?? [];

                if (isLoading) {
                  contacts = List.generate(6, (index) => {
                    'displayName': 'Loading Contact Name',
                    'username': 'username',
                    'photoUrl': null,
                  });
                }

                if (!isLoading && _searchQuery.isNotEmpty) {
                  contacts = contacts.where((contact) {
                    final displayName = (contact['displayName'] ?? '').toString().toLowerCase();
                    final username = (contact['username'] ?? '').toString().toLowerCase();
                    return displayName.contains(_searchQuery) || username.contains(_searchQuery);
                  }).toList();
                }

                if (!isLoading && contacts.isEmpty) {
                  widget = Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _searchQuery.isEmpty ? Icons.people_outline : Icons.search_off,
                          size: 64,
                          color: ColorTheme.inputBorder,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _searchQuery.isEmpty ? 'No contacts yet.' : 'No results found.',
                          style: const TextStyle(color: ColorTheme.textSecondary, fontSize: 16),
                        ),
                        if (_searchQuery.isEmpty)
                          const Text(
                            'Add friends to start chatting!',
                            style: TextStyle(color: ColorTheme.textSecondary, fontSize: 14),
                          ),
                      ],
                    ),
                  );
                }
                else {
                  widget = ListView.separated(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 8),
                    itemCount: contacts.length,
                    separatorBuilder: (context, index) =>
                    const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final contact = contacts[index];
                      return _buildContactCard(contact);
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

  Widget _buildContactCard(Map<String, dynamic> user) {
    final displayName = user['displayName'] ?? 'Tether User';
    final username = user['username'] ?? '';
    final photoUrl = user['photoUrl'] as String?;
    final isBlocked = user['isBlocked'] ?? false;

    return GestureDetector(
      onTap: isBlocked ? () => _showUnblockDialog(context, user) : null,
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
