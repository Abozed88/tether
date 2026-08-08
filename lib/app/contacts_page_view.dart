import 'package:fire_course/auth/auth_service.dart';
import 'package:fire_course/chat/chat_view.dart';
import 'package:fire_course/theme/theme.dart';
import 'package:flutter/material.dart';

class ContactsPageView extends StatefulWidget {
  const ContactsPageView({super.key});

  @override
  State<ContactsPageView> createState() => _ContactsPageViewState();
}

class _ContactsPageViewState extends State<ContactsPageView> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";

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
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: ColorTheme.primaryDark));
                }

                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }

                var contacts = snapshot.data ?? [];

                if (_searchQuery.isNotEmpty) {
                  contacts = contacts.where((contact) {
                    final displayName = (contact['displayName'] ?? '').toString().toLowerCase();
                    final username = (contact['username'] ?? '').toString().toLowerCase();
                    return displayName.contains(_searchQuery) || username.contains(_searchQuery);
                  }).toList();
                }

                if (contacts.isEmpty) {
                  return Center(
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

                return ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  itemCount: contacts.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final contact = contacts[index];
                    return _buildContactCard(contact);
                  },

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

    return Container(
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
                Text(
                  displayName,
                  style: const TextStyle(
                    color: ColorTheme.primaryDark,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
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
              color: ColorTheme.primaryDark,
              borderRadius: BorderRadius.circular(12),
            ),
            child: IconButton(
              icon: const Icon(Icons.chat_bubble_outline, color: Colors.white, size: 20),
              onPressed: () {
                Navigator.of(context).push(MaterialPageRoute(builder: (context) => ChatView(currentChat: user)));
              },
            ),
          ),
        ],
      ),
    );
  }
}
