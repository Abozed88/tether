import 'package:fire_course/chat/chat_service.dart';
import 'package:fire_course/group_chat/group_chat_view.dart';
import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import '../theme/theme.dart';

class CreateGroup extends StatefulWidget {
  const CreateGroup({super.key});

  @override
  State<CreateGroup> createState() => _CreateGroupState();
}

class _CreateGroupState extends State<CreateGroup> {
  String _searchQuery = "";
  final TextEditingController _groupNameController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _selectedContactUids = {};
  bool _isCreating = false;
  late Stream<List<Map<String, dynamic>>> _contactsStream;

  @override
  void initState() {
    super.initState();
    _contactsStream = AuthService.instance.getContacts();
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.trim().toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _groupNameController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _handleCreateGroup() async {
    final name = _groupNameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a group name')),
      );
      return;
    }

    if (_selectedContactUids.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select at least one member')),
      );
      return;
    }

    setState(() => _isCreating = true);
    try {
      final groupId = await ChatService.instance.createGroup(
        name,
        _selectedContactUids.toList(),
      );

      if (mounted) {
        Navigator.pop(context); // Close dialog
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => GroupChatView(
              groupId: groupId,
              groupName: name,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to create group: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.group_add, color: ColorTheme.primaryDark),
      title: const Text(
        'New Group',
        style: TextStyle(
          color: ColorTheme.primaryDark,
          fontWeight: FontWeight.bold,
        ),
      ),
      onTap: () {
        showDialog(
          context: context,
          builder: (context) => StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                backgroundColor: ColorTheme.backgroundColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                title: const Text(
                  'Create New Group',
                  style: TextStyle(color: ColorTheme.primaryDark),
                ),
                content: SizedBox(
                  width: double.maxFinite,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildTextField(
                        controller: _groupNameController,
                        hint: 'Group Name',
                        icon: Icons.group_work_outlined,
                      ),
                      const SizedBox(height: 16),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Select Members',
                          style: TextStyle(
                            color: ColorTheme.primaryDark,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildSearchField(setDialogState),
                      const SizedBox(height: 8),
                      Expanded(
                        child: StreamBuilder<List<Map<String, dynamic>>>(
                          stream: _contactsStream,
                          builder: (context, snapshot) {
                            if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                              return const Center(child: CircularProgressIndicator(color: ColorTheme.primaryDark));
                            }
                            var contacts = snapshot.data ?? [];
                            final query = _searchController.text.trim().toLowerCase();
                            if (query.isNotEmpty) {
                              contacts = contacts.where((c) {
                                final name = (c['displayName'] ?? '').toString().toLowerCase();
                                final username = (c['username'] ?? '').toString().toLowerCase();
                                return name.contains(query) || username.contains(query);
                              }).toList();
                            }

                            if (contacts.isEmpty) {
                              return const Center(child: Text('No contacts found'));
                            }

                            return ListView.builder(
                              shrinkWrap: true,
                              itemCount: contacts.length,
                              itemBuilder: (context, index) {
                                final contact = contacts[index];
                                final uid = contact['uid'] as String;
                                final isSelected = _selectedContactUids.contains(uid);

                                return _buildContactTile(contact, isSelected, () {
                                  setDialogState(() {
                                    if (isSelected) {
                                      _selectedContactUids.remove(uid);
                                    } else {
                                      _selectedContactUids.add(uid);
                                    }
                                  });
                                });
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel', style: TextStyle(color: ColorTheme.textSecondary)),
                  ),
                  ElevatedButton(
                    onPressed: _isCreating ? null : _handleCreateGroup,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ColorTheme.primaryDark,
                      foregroundColor: Colors.white,
                    ),
                    child: _isCreating
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Text('Create'),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColorTheme.inputBorder.withValues(alpha: 0.5)),
      ),
      child: TextField(
        controller: controller,
        cursorColor: ColorTheme.primaryDark,
        style: const TextStyle(color: ColorTheme.primaryDark),
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: Icon(icon, color: ColorTheme.primaryDark.withValues(alpha: 0.7)),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
    );
  }

  Widget _buildSearchField(StateSetter setDialogState) {
    return Container(
      decoration: BoxDecoration(
        color: ColorTheme.inputBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColorTheme.inputBorder),
      ),
      child: TextField(
        controller: _searchController,
        cursorColor: ColorTheme.primaryDark,
        onChanged: (val) => setDialogState(() {}),
        decoration: const InputDecoration(
          hintText: 'Search...',
          prefixIcon: Icon(Icons.search, color: ColorTheme.textSecondary),
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(vertical: 10),
        ),
      ),
    );
  }

  Widget _buildContactTile(Map<String, dynamic> contact, bool isSelected, VoidCallback onTap) {
    final photoUrl = contact['photoUrl'] as String?;
    return ListTile(
      leading: CircleAvatar(
        backgroundImage: photoUrl != null ? (photoUrl.startsWith('assets/') ? AssetImage(photoUrl) as ImageProvider : NetworkImage(photoUrl)) : null,
        child: photoUrl == null ? const Icon(Icons.person) : null,
      ),
      title: Text(contact['displayName'] ?? 'User', style: const TextStyle(color: ColorTheme.primaryDark)),
      subtitle: Text('@${contact['username'] ?? ''}', style: const TextStyle(color: ColorTheme.textSecondary, fontSize: 12)),
      trailing: Icon(
        isSelected ? Icons.check_circle : Icons.circle_outlined,
        color: isSelected ? ColorTheme.primaryDark : ColorTheme.inputBorder,
      ),
      onTap: onTap,
    );
  }
}
