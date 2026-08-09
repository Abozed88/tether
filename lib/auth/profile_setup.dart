import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fire_course/app/home.dart';
import 'package:fire_course/auth/auth_service.dart';
import 'package:fire_course/auth/login.dart';
import 'package:fire_course/theme/theme.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ProfileSetup extends StatefulWidget {
  const ProfileSetup({super.key});

  @override
  State<ProfileSetup> createState() => _ProfileSetupState();
}

class _ProfileSetupState extends State<ProfileSetup> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _usernameController = TextEditingController();
  final _birthdayController = TextEditingController();
  DateTime? _selectedDate;
  bool _isLoading = false;
  String? _selectedAvatar;
  String _selectedLanguage = 'English';

  final List<String> _languages = [
    'English',
    'Chinese',
    'Hindi',
    'Spanish',
    'Arabic',
    'French',
    'Portuguese',
    'German',
    'Japanese',
    'Turkish'
  ];

  Timer? _debounceTimer;
  bool _isUsernameChecking = false;
  bool _isUsernameAvailable = true;
  String? _usernameError;

  @override
  void initState() {
    super.initState();
    final user = AuthService.instance.currentUser;
    _emailController.text = user?.email ?? '';
    _usernameController.addListener(_onUsernameChanged);

    if (user != null) {
      _loadExistingProfile(user.uid);
    }
  }

  Future<void> _loadExistingProfile(String uid) async {
    setState(() => _isLoading = true);
    final profile = await AuthService.instance.getUserProfile(uid);
    if (profile != null && mounted) {
      setState(() {
        _nameController.text = profile['displayName'] ?? '';
        _usernameController.text = profile['username'] ?? '';
        _selectedAvatar = profile['photoUrl'] as String?;
        _selectedLanguage = profile['native_language'] ?? 'English';
        _isUsernameAvailable = true; // They already own this username
        if (profile['birthday'] != null) {
          _selectedDate = (profile['birthday'] as Timestamp).toDate();
          _birthdayController.text = DateFormat('MM/dd/yyyy').format(_selectedDate!);
        }
        _isLoading = false;
      });
    } else if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _usernameController.removeListener(_onUsernameChanged);
    _nameController.dispose();
    _emailController.dispose();
    _usernameController.dispose();
    _birthdayController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _onUsernameChanged() {
    final value = _usernameController.text.trim().toLowerCase();

    if (value.length < 3) {
      setState(() {
        _isUsernameChecking = false;
        _isUsernameAvailable = true;
        _usernameError = null;
      });
      return;
    }

    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      _checkUsernameAvailability(value);
    });
  }

  Future<void> _checkUsernameAvailability(String username) async {
    if (username.isEmpty) return;

    setState(() {
      _isUsernameChecking = true;
      _usernameError = null;
    });

    try {
      final isTaken = await AuthService.instance.isUsernameTaken(username);
      setState(() {
        _isUsernameAvailable = !isTaken;
        _isUsernameChecking = false;
        if (isTaken) {
          _usernameError = 'Username is already taken';
        }
      });
    } catch (e) {
      setState(() => _isUsernameChecking = false);
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().subtract(const Duration(days: 365 * 18)),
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
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
        _birthdayController.text = DateFormat('MM/dd/yyyy').format(picked);
      });
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_isUsernameAvailable) return;

    setState(() => _isLoading = true);
    try {
      final user = AuthService.instance.currentUser;
      if (user == null) throw Exception('No user found');

      final username = _usernameController.text.trim().toLowerCase();
      
      // Final uniqueness check before saving
      final isTaken = await AuthService.instance.isUsernameTaken(username);
      if (isTaken) {
        throw Exception('Username is already taken');
      }

      final batch = FirebaseFirestore.instance.batch();
      final userRef = FirebaseFirestore.instance.collection('users').doc(user.uid);
      final usernameRef = FirebaseFirestore.instance.collection('usernames').doc(username);

      batch.set(userRef, {
        'uid': user.uid,
        'displayName': _nameController.text.trim(),
        'username': username,
        'email': _emailController.text.trim(),
        'birthday': _selectedDate != null ? Timestamp.fromDate(_selectedDate!) : null,
        'native_language': _selectedLanguage,
        'photoUrl': _selectedAvatar ?? '',
        'createdAt': FieldValue.serverTimestamp(),
      });

      batch.set(usernameRef, {
        'uid': user.uid,
      });

      await batch.commit();
      await AuthService.instance.setProfileComplete(true);

      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const HomePage()),
          (route) => false,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e is Exception ? e.toString().replaceFirst('Exception: ', '') : 'Failed to save profile')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ColorTheme.backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Tether',
          style: TextStyle(
            color: ColorTheme.primaryDark,
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: ColorTheme.primaryDark),
          onPressed: () async {
            final scaffoldMessenger = ScaffoldMessenger.of(context);
            try {
              await AuthService.instance.deleteCurrentUser();
              if (mounted) {
                Navigator.push(context, MaterialPageRoute(builder: (context) => AuthView()));
              }
            } catch (e) {
              if (mounted) {
                scaffoldMessenger.showSnackBar(
                  SnackBar(content: Text('Failed to cancel setup: $e')),
                );
              }
            }
          },
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: CircleAvatar(
              backgroundColor: ColorTheme.inputBorder.withValues(alpha: 0.3),
              radius: 20,
              child: const Icon(Icons.person_outline, color: ColorTheme.primaryDark),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(height: 24),
                const Text(
                  'Complete your profile',
                  style: TextStyle(
                    color: ColorTheme.primaryDark,
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Tell us a bit about yourself to start building deep,\nreliable connections with your inner circle.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: ColorTheme.textSecondary,
                    fontSize: 16,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 40),
                _buildPhotoUpload(),
                const SizedBox(height: 40),
                _buildFieldLabel('FULL NAME'),
                _buildTextField(
                  controller: _nameController,
                  hint: 'e.g. Julian Vane',
                  icon: Icons.badge_outlined,
                  validator: (value) => value!.isEmpty ? 'Please enter your name' : null,
                ),
                const SizedBox(height: 24),
                _buildFieldLabel('USERNAME'),
                _buildTextField(
                  controller: _usernameController,
                  hint: 'e.g. julianvane',
                  icon: Icons.alternate_email,
                  errorText: _usernameError,
                  suffixIcon: _isUsernameChecking 
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : (_usernameController.text.length >= 3 && _isUsernameAvailable)
                          ? const Icon(Icons.check_circle, color: Colors.green)
                          : null,
                  validator: (value) {
                    if (value == null || value.isEmpty) return 'Please enter a username';
                    if (value.length < 3) return 'Username must be at least 3 characters';
                    if (!RegExp(r'^[a-zA-Z0-9._]+$').hasMatch(value)) return 'Use only letters, numbers, dots or underscores';
                    if (!_isUsernameAvailable) return 'This username is already taken';
                    return null;
                  },
                ),
                const SizedBox(height: 24),
                _buildFieldLabel('EMAIL ADDRESS'),
                _buildTextField(
                  controller: _emailController,
                  hint: 'julian@tether.app',
                  icon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                  enabled: false,
                ),
                const SizedBox(height: 24),
                _buildFieldLabel('BIRTHDAY'),
                GestureDetector(
                  onTap: () => _selectDate(context),
                  child: AbsorbPointer(
                    child: _buildTextField(
                      controller: _birthdayController,
                      hint: 'mm/dd/yyyy',
                      icon: Icons.calendar_today_outlined,
                      suffixIcon: const Icon(Icons.calendar_month_outlined, color: ColorTheme.primaryDark),
                      validator: (value) => value!.isEmpty ? 'Please select your birthday' : null,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    _buildFieldLabel('NATIVE LANGUAGE'),
                    Text("(will be used for translation)", style: TextStyle(
                      color: ColorTheme.textSecondary.withValues(alpha: 0.6),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),)
                  ],
                ),
                _buildLanguageDropdown(),
                const SizedBox(height: 48),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.verified_user_outlined, size: 20, color: Color(0xFF4A614A)),
                    const SizedBox(width: 8),
                    Text(
                      'Your data is encrypted and grounded.',
                      style: TextStyle(
                        color: ColorTheme.textSecondary.withValues(alpha: 0.8),
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 64,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _saveProfile,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ColorTheme.primaryDark,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 0,
                    ),
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Start Tethering',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              SizedBox(width: 12),
                              Icon(Icons.arrow_forward, size: 24),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAvatarDialog() {
    // List of available avatars in assets/profileAvatars/
    final List<String> avatars = [
      'avatar(38).jfif',
      'avatar(39).jfif',
      'avatar(40).jfif',
      'avatar(41).jfif',
      'avatar(42).jfif',
      'avatar(43).jfif',
      'avatar(44).jfif',
      'avatar(45).jfif',
      'avatar(46).jfif',
      'avatar(47).jfif',
      'avatar(48).jfif',
      'avatar(49).jfif',
      'avatar(50).jfif',
      'avatar(51).jfif',
      'avatar(52).jfif',
      'avatar(53).jfif',
      'avatar(54).jfif',
      'avatar(55).jfif',
      'avatar(56).jfif',
      'avatar(57).jfif',
      'avatar(58).jfif',
      'avatar(59).jfif',
      'avatar(60).jfif',
      'avatar(61).jfif',
      'avatar(62).jfif',
      'avatar(63).jfif',
      'avatar(64).jfif',
      'avatar(65).jfif',
      'avatar(66).jfif',
      'avatar(67).jfif',
      'avatar(68).jfif',
      'avatar(69).jfif',
      'avatar(70).jfif',
      'avatar(71).jfif',
      'avatar(72).jfif',
      'avatar(73).jfif',
      'avatar(74).jfif',
      'avatar(75).jfif',
      'avatar(76).jfif',
      'avatar(77).jfif',
      'avatar(78).jfif',
      'avatar(79).jfif',
      'avatar(80).jfif',
      'avatar(81).jfif',
      'avatar(82).jfif',
      'avatar(83).jfif',
      'avatar(84).jfif',
      'avatar(38).jpg',
      'avatar(39).jpg',
      'avatar(40).jpg',
      'avatar(41).jpg',
      'avatar(42).jpg',
      'avatar(43).jpg',
      'avatar(44).jpg',
      'avatar(45).jpg',
      'avatar(46).jpg',
      'avatar(47).jpg'
      'avatar(38).png',
    ];

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: ColorTheme.backgroundColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            'Choose your avatar',
            style: TextStyle(color: ColorTheme.primaryDark, fontWeight: FontWeight.bold),
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: GridView.builder(
              shrinkWrap: true,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: avatars.length,
              itemBuilder: (context, index) {
                final avatarPath = 'assets/profileAvatars/${avatars[index]}';
                return GestureDetector(
                  onTap: () {
                    setState(() => _selectedAvatar = avatarPath);
                    Navigator.pop(context);
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _selectedAvatar == avatarPath 
                            ? ColorTheme.primaryDark 
                            : Colors.transparent,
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

  Widget _buildPhotoUpload() {
    return Column(
      children: [
        GestureDetector(
          onTap: _showAvatarDialog,
          child: Container(
            width: 160,
            height: 160,
            decoration: BoxDecoration(
              color: const Color(0xFFFDECDD).withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: ColorTheme.inputBorder,
                width: 1.5,
                style: BorderStyle.solid,
              ),
            ),
            child: Stack(
              children: [
                Center(
                  child: _selectedAvatar != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(19),
                          child: Image.asset(_selectedAvatar!, fit: BoxFit.cover, width: 160, height: 160),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_a_photo_outlined, size: 40, color: ColorTheme.primaryDark.withValues(alpha: 0.7)),
                            const SizedBox(height: 12),
                            Text(
                              'CHOOSE AVATAR',
                              style: TextStyle(
                                color: ColorTheme.primaryDark.withValues(alpha: 0.7),
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ],
                        ),
                ),
                Positioned(
                  bottom: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: const BoxDecoration(
                      color: ColorTheme.primaryDark,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.edit, size: 16, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'SELECT A 3D AVATAR FOR YOUR PROFILE',
          style: TextStyle(
            color: ColorTheme.textSecondary.withValues(alpha: 0.6),
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }

  Widget _buildLanguageDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColorTheme.inputBorder.withValues(alpha: 0.5)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedLanguage,
          isExpanded: true,
          icon: const Icon(Icons.language_outlined, color: ColorTheme.primaryDark),
          dropdownColor: Colors.white,
          style: const TextStyle(fontSize: 16, color: ColorTheme.primaryDark),
          onChanged: (String? newValue) {
            if (newValue != null) {
              setState(() => _selectedLanguage = newValue);
            }
          },
          items: _languages.map<DropdownMenuItem<String>>((String value) {
            return DropdownMenuItem<String>(
              value: value,
              child: Text(value),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String label) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8.0, left: 4),
        child: Text(
          label,
          style: const TextStyle(
            color: ColorTheme.primaryDark,
            fontSize: 12,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
    bool enabled = true,
    TextInputType? keyboardType,
    String? errorText,
    String? Function(String?)? validator,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ColorTheme.inputBorder.withValues(alpha: 0.5)),
      ),
      child: TextFormField(
        controller: controller,
        enabled: enabled,
        keyboardType: keyboardType,
        validator: validator,
        cursorColor: ColorTheme.primaryDark,
        style: const TextStyle(fontSize: 16, color: ColorTheme.primaryDark),
        decoration: InputDecoration(
          hintText: hint,
          errorText: errorText,
          hintStyle: TextStyle(color: ColorTheme.textSecondary.withValues(alpha: 0.4)),
          prefixIcon: Icon(icon, color: ColorTheme.primaryDark.withValues(alpha: 0.7)),
          suffixIcon: Padding(
            padding: const EdgeInsets.all(12.0),
            child: suffixIcon,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
      ),
    );
  }
}
