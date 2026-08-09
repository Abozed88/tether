import 'package:fire_course/app/home.dart';
import 'package:fire_course/auth/auth_service.dart';
import 'package:fire_course/chat/chat_service.dart';
import 'package:fire_course/theme/theme.dart';
import 'package:flutter/material.dart';

class GroupDetailsView extends StatefulWidget {
  final String groupId;

  const GroupDetailsView({super.key, required this.groupId});

  @override
  State<GroupDetailsView> createState() => _GroupDetailsViewState();
}

class _GroupDetailsViewState extends State<GroupDetailsView> {
  bool _isExiting = false;
  bool _isAdding = false;
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _selectedNewMemberUids = {};
  late Stream<List<Map<String, dynamic>>> _contactsStream;

  @override
  void initState() {
    super.initState();
    _contactsStream = AuthService.instance.getContacts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _fetchMembers(List<dynamic> memberUids) async {
    final List<Map<String, dynamic>> members = [];
    for (String uid in memberUids) {
      final profile = await AuthService.instance.getUserProfile(uid);
      if (profile != null) {
        members.add(profile);
      }
    }
    // Sort members alphabetically
    members.sort((a, b) => (a['displayName'] ?? '').toString().toLowerCase()
        .compareTo((b['displayName'] ?? '').toString().toLowerCase()));
    return members;
  }

  void _handleExitGroup() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: ColorTheme.backgroundColor,
        title: const Text('Exit Group', style: TextStyle(color: ColorTheme.primaryDark)),
        content: const Text('Are you sure you want to leave this group?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: ColorTheme.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Exit'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      setState(() => _isExiting = true);
      try {
        await ChatService.instance.exitGroup(widget.groupId);
        if (mounted) {
          // Navigate back to home screen and clear stack
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => const HomePage()),
            (route) => false,
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to exit group: $e')),
          );
        }
      } finally {
        if (mounted) setState(() => _isExiting = false);
      }
    }
  }

  void _handleAddMember(List<dynamic> currentMemberUids) {
    _selectedNewMemberUids.clear();
    _searchController.clear();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: ColorTheme.backgroundColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Text('Add Members', style: TextStyle(color: ColorTheme.primaryDark)),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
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
                        hintText: 'Search contacts...',
                        prefixIcon: Icon(Icons.search, color: ColorTheme.textSecondary),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: StreamBuilder<List<Map<String, dynamic>>>(
                      stream: _contactsStream,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        var contacts = snapshot.data ?? [];
                        
                        // Filter out contacts already in the group
                        contacts = contacts.where((c) => !currentMemberUids.contains(c['uid'])).toList();

                        final query = _searchController.text.trim().toLowerCase();
                        if (query.isNotEmpty) {
                          contacts = contacts.where((c) {
                            final name = (c['displayName'] ?? '').toString().toLowerCase();
                            final username = (c['username'] ?? '').toString().toLowerCase();
                            return name.contains(query) || username.contains(query);
                          }).toList();
                        }

                        if (contacts.isEmpty) {
                          return const Center(child: Text('No new contacts to add'));
                        }

                        return ListView.builder(
                          shrinkWrap: true,
                          itemCount: contacts.length,
                          itemBuilder: (context, index) {
                            final contact = contacts[index];
                            final uid = contact['uid'] as String;
                            final isSelected = _selectedNewMemberUids.contains(uid);

                            return ListTile(
                              leading: CircleAvatar(
                                backgroundImage: contact['photoUrl'] != null && contact['photoUrl'].isNotEmpty
                                    ? (contact['photoUrl'].startsWith('assets/')
                                        ? AssetImage(contact['photoUrl'])
                                        : NetworkImage(contact['photoUrl']) as ImageProvider)
                                    : null,
                                child: contact['photoUrl'] == null ? const Icon(Icons.person) : null,
                              ),
                              title: Text(contact['displayName'] ?? 'User', style: const TextStyle(color: ColorTheme.primaryDark)),
                              trailing: Icon(
                                isSelected ? Icons.check_circle : Icons.circle_outlined,
                                color: isSelected ? ColorTheme.primaryDark : ColorTheme.inputBorder,
                              ),
                              onTap: () {
                                setDialogState(() {
                                  if (isSelected) {
                                    _selectedNewMemberUids.remove(uid);
                                  } else {
                                    _selectedNewMemberUids.add(uid);
                                  }
                                });
                              },
                            );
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
                onPressed: _isAdding || _selectedNewMemberUids.isEmpty ? null : () async {
                  setDialogState(() => _isAdding = true);
                  try {
                    await ChatService.instance.addMembersToGroup(
                      widget.groupId,
                      _selectedNewMemberUids.toList(),
                    );
                    if (mounted) Navigator.pop(context);
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Error adding members: $e')),
                      );
                    }
                  } finally {
                    setDialogState(() => _isAdding = false);
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: ColorTheme.primaryDark, foregroundColor: Colors.white),
                child: _isAdding 
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('Add'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorTheme.backgroundColor,
      appBar: AppBar(
        backgroundColor: ColorTheme.backgroundColor,
        elevation: 0,
        title: const Text(
          'Group Details',
          style: TextStyle(color: ColorTheme.primaryDark, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: ColorTheme.primaryDark),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          StreamBuilder<Map<String, dynamic>>(
            stream: ChatService.instance.getGroup(widget.groupId),
            builder: (context, snapshot) {
              final memberUids = snapshot.data?['members'] as List<dynamic>? ?? [];
              return IconButton(
                icon: const Icon(Icons.person_add_outlined, color: ColorTheme.primaryDark),
                onPressed: () => _handleAddMember(memberUids),
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<Map<String, dynamic>>(
        stream: ChatService.instance.getGroup(widget.groupId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final groupData = snapshot.data ?? {};
          final memberUids = groupData['members'] as List<dynamic>? ?? [];

          return Column(
            children: [
              const SizedBox(height: 24),
              // Group Avatar & Name
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        color: ColorTheme.cardColor,
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: const Icon(Icons.group, size: 50, color: ColorTheme.primaryDark),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      groupData['name'] ?? 'Group',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: ColorTheme.primaryDark,
                      ),
                    ),
                    Text(
                      '${memberUids.length} members',
                      style: const TextStyle(color: ColorTheme.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Members',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: ColorTheme.primaryDark,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: _fetchMembers(memberUids),
                  builder: (context, memberSnapshot) {
                    if (memberSnapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator(color: ColorTheme.primaryDark,));
                    }
                    final members = memberSnapshot.data ?? [];
                    return ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      itemCount: members.length,
                      separatorBuilder: (context, index) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final member = members[index];
                        final photoUrl = member['photoUrl'] as String?;
                        final isMe = member['uid'] == AuthService.instance.currentUser?.uid;

                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: ColorTheme.inputBorder.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: ColorTheme.cardColor,
                                backgroundImage: photoUrl != null && photoUrl.isNotEmpty
                                    ? (photoUrl.startsWith('assets/')
                                        ? AssetImage(photoUrl)
                                        : NetworkImage(photoUrl) as ImageProvider)
                                    : null,
                                child: photoUrl == null || photoUrl.isEmpty
                                    ? const Icon(Icons.person, color: ColorTheme.primaryDark)
                                    : null,
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${member['displayName'] ?? 'User'}${isMe ? ' (You)' : ''}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: ColorTheme.primaryDark,
                                      ),
                                    ),
                                    Text(
                                      '@${member['username'] ?? ''}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: ColorTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _isExiting ? null : _handleExitGroup,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.withValues(alpha: 0.1),
                      foregroundColor: Colors.red,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: const BorderSide(color: Colors.red, width: 1),
                      ),
                    ),
                    child: _isExiting
                        ? const CircularProgressIndicator(color: Colors.red)
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.exit_to_app),
                              SizedBox(width: 8),
                              Text('Exit Group', style: TextStyle(fontWeight: FontWeight.bold)),
                            ],
                          ),
                  ),
                ),
              ),
              SizedBox(height: 40,)
            ],
          );
        },
      ),
    );
  }
}
