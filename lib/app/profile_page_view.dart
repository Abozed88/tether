import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fire_course/auth/auth_service.dart';
import 'package:fire_course/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:skeletonizer/skeletonizer.dart';

class ProfilePageView extends StatefulWidget {
  const ProfilePageView({super.key});

  @override
  State<ProfilePageView> createState() => _ProfilePageViewState();
}

class _ProfilePageViewState extends State<ProfilePageView> {
  Map<String, dynamic>? _profile;
  bool _isLoading = true;
  String? _editingField;
  final TextEditingController _editController = TextEditingController();
  bool _isUpdating = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _editController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final user = AuthService.instance.currentUser;
    if (user != null) {
      final profile = await AuthService.instance.getUserProfile(user.uid);
      if (mounted) {
        setState(() {
          _profile = profile;
          _isLoading = false;
        });
      }
    }
  }

  void _startEditing(String field, String initialValue) {
    setState(() {
      _editingField = field;
      _editController.text = initialValue;
    });
  }

  Future<void> _saveEdit(String field) async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;

    setState(() => _isUpdating = true);
    try {
      final newValue = _editController.text.trim();
      if (newValue.isEmpty && field != 'photoUrl') throw 'Field cannot be empty';
      
      await AuthService.instance.updateUserProfile(user.uid, {field: newValue});
      setState(() {
        _editingField = null;
        _isUpdating = false;
      });
      _loadProfile();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
      setState(() => _isUpdating = false);
    }
  }

  Future<void> _selectDate() async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;

    final initialDate = _profile?['birthday'] != null 
        ? (_profile?['birthday'] as Timestamp).toDate() 
        : DateTime.now().subtract(const Duration(days: 365 * 18));

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: ColorTheme.primaryDark,
              onPrimary: Colors.white,
              onSurface: ColorTheme.primaryDark,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() => _isUpdating = true);
      try {
        await AuthService.instance.updateUserProfile(user.uid, {
          'birthday': Timestamp.fromDate(picked),
        });
        _loadProfile();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      } finally {
        setState(() => _isUpdating = false);
      }
    }
  }

  void _showAvatarDialog() {
    final List<String> avatars = [
      'avatar(38).jfif', 'avatar(39).jfif', 'avatar(40).jfif', 'avatar(41).jfif',
      'avatar(42).jfif', 'avatar(43).jfif', 'avatar(44).jfif', 'avatar(45).jfif',
      'avatar(46).jfif', 'avatar(47).jfif', 'avatar(48).jfif', 'avatar(49).jfif',
      'avatar(50).jfif', 'avatar(51).jfif', 'avatar(52).jfif', 'avatar(53).jfif',
      'avatar(54).jfif', 'avatar(55).jfif', 'avatar(56).jfif', 'avatar(57).jfif',
      'avatar(58).jfif', 'avatar(59).jfif', 'avatar(60).jfif', 'avatar(61).jfif',
      'avatar(62).jfif', 'avatar(63).jfif', 'avatar(64).jfif', 'avatar(65).jfif',
      'avatar(66).jfif', 'avatar(67).jfif', 'avatar(68).jfif', 'avatar(69).jfif',
      'avatar(70).jfif', 'avatar(71).jfif', 'avatar(72).jfif', 'avatar(73).jfif',
      'avatar(74).jfif', 'avatar(75).jfif', 'avatar(76).jfif', 'avatar(77).jfif',
      'avatar(78).jfif', 'avatar(79).jfif', 'avatar(80).jfif', 'avatar(81).jfif',
      'avatar(82).jfif', 'avatar(83).jfif', 'avatar(84).jfif',
      'avatar(38).jpg', 'avatar(39).jpg', 'avatar(40).jpg', 'avatar(41).jpg',
      'avatar(42).jpg', 'avatar(43).jpg', 'avatar(44).jpg', 'avatar(45).jpg',
      'avatar(46).jpg', 'avatar(47).jpg', 'avatar(38).png',
    ];

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: ColorTheme.backgroundColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Choose your avatar', style: TextStyle(color: ColorTheme.primaryDark, fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: double.maxFinite,
            child: GridView.builder(
              shrinkWrap: true,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3, crossAxisSpacing: 12, mainAxisSpacing: 12,
              ),
              itemCount: avatars.length,
              itemBuilder: (context, index) {
                final avatarPath = 'assets/profileAvatars/${avatars[index]}';
                return GestureDetector(
                  onTap: () async {
                    Navigator.pop(context);
                    final user = AuthService.instance.currentUser;
                    if (user != null) {
                      setState(() => _isUpdating = true);
                      await AuthService.instance.updateUserProfile(user.uid, {'photoUrl': avatarPath});
                      _loadProfile();
                    }
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _profile?['photoUrl'] == avatarPath ? ColorTheme.primaryDark : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset(avatarPath, fit: BoxFit.cover),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayName = _profile?['displayName'] ?? 'Tether User';
    final username = _profile?['username'] ?? '';
    final email = _profile?['email'] ?? '';
    final photoUrl = _profile?['photoUrl'] as String?;
    
    String birthdayStr = 'Not set';
    if (_profile?['birthday'] != null) {
      final DateTime date = (_profile?['birthday'] as Timestamp).toDate();
      birthdayStr = DateFormat('MMMM dd, yyyy').format(date);
    }

    return Skeletonizer(
      enabled: _isLoading,
      child: Container(
        color: ColorTheme.backgroundColor,
        width: double.infinity,
        child: SingleChildScrollView(
          child: Column(
            children: [
              const SizedBox(height: 48),
              _buildProfileImage(photoUrl),
              const SizedBox(height: 24),
              Text(
                displayName,
                style: const TextStyle(color: ColorTheme.primaryDark, fontSize: 28, fontWeight: FontWeight.bold),
              ),
              Text(
                '@$username',
                style: TextStyle(color: ColorTheme.textSecondary.withValues(alpha: 0.7), fontSize: 18),
              ),
              const SizedBox(height: 40),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  children: [
                    _buildDetailRow(
                      label: 'Full Name',
                      value: displayName,
                      field: 'displayName',
                    ),
                    const SizedBox(height: 16),
                    _buildDetailRow(
                      label: 'Username',
                      value: username,
                      field: 'username',
                    ),
                    const SizedBox(height: 16),
                    _buildDetailRow(
                      label: 'Email',
                      value: email,
                      field: 'email',
                    ),
                    const SizedBox(height: 16),
                    _buildDetailRow(
                      label: 'Birthday',
                      value: birthdayStr,
                      field: 'birthday',
                      isDate: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileImage(String? photoUrl) {
    return Stack(
      children: [
        Container(
          width: 160,
          height: 160,
          decoration: BoxDecoration(
            color: ColorTheme.cardColor.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(40),
            border: Border.all(color: ColorTheme.inputBorder, width: 2),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(38),
            child: photoUrl != null && photoUrl.isNotEmpty
                ? (photoUrl.startsWith('assets/')
                    ? Image.asset(photoUrl, fit: BoxFit.cover)
                    : Image.network(photoUrl, fit: BoxFit.cover))
                : const Icon(Icons.person, size: 80, color: ColorTheme.primaryDark),
          ),
        ),
        Positioned(
          bottom: 0,
          right: 0,
          child: GestureDetector(
            onTap: _showAvatarDialog,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(color: ColorTheme.primaryDark, shape: BoxShape.circle),
              child: const Icon(Icons.edit, size: 20, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDetailRow({
    required String label,
    required String value,
    required String field,
    bool isDate = false,
  }) {
    final bool isEditing = _editingField == field;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ColorTheme.inputBorder.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          if (isEditing)
            IconButton(
              icon: _isUpdating 
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: ColorTheme.primaryDark))
                : const Icon(Icons.check, color: Colors.green, size: 20),
              onPressed: _isUpdating ? null : () => _saveEdit(field),
              constraints: const BoxConstraints(),
              padding: EdgeInsets.zero,
            )
          else
            IconButton(
              icon: const Icon(Icons.edit_outlined, color: ColorTheme.primaryDark, size: 20),
              onPressed: () {
                if (isDate) {
                  _selectDate();
                } else {
                  _startEditing(field, value);
                }
              },
              constraints: const BoxConstraints(),
              padding: EdgeInsets.zero,
            ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: TextStyle(
                    color: ColorTheme.textSecondary.withValues(alpha: 0.6),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                if (isEditing)
                  TextField(
                    controller: _editController,
                    autofocus: true,
                    style: const TextStyle(color: ColorTheme.primaryDark, fontSize: 16, fontWeight: FontWeight.w600),
                    decoration: const InputDecoration(border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.zero),
                  )
                else
                  Text(
                    value,
                    style: const TextStyle(color: ColorTheme.primaryDark, fontSize: 16, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
