import 'package:fire_course/auth/auth_service.dart';
import 'package:fire_course/auth/login.dart';
import 'package:fire_course/app/contacts_page_view.dart';
import 'package:fire_course/app/find_chat_view.dart';
import 'package:fire_course/app/profile_page_view.dart';
import 'package:fire_course/app/recents_page_view.dart';
import 'package:fire_course/chat/chat_view.dart';
import 'package:fire_course/chat/presence_service.dart';
import 'package:fire_course/theme/theme.dart';
import 'package:flutter/material.dart';

import '../group_chat/create_group.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  Map<String, dynamic>? _profile;
  bool _isLoading = false;
  int _currentIndex = 1;
  final PageController _pageController = PageController(initialPage: 1);
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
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
  String _selectedLanguage = 'English';

  Future<void> _loadLang() async {
    final user = AuthService.instance.currentUser;
    if (user != null) {
      final profile = await AuthService.instance.getUserProfile(user.uid);
      if (mounted) {
        setState(() {
          _profile = profile;
          _selectedLanguage = _profile?['native_language'] ?? 'English';
        });
      }
      // Configure presence with RTDB automatic disconnect handler
      PresenceService.instance.configurePresence(user.uid);
      // Set online status when app starts
      AuthService.instance.updatePresence(true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AuthService.instance.updatePresence(true);
    } else {
      AuthService.instance.updatePresence(false);
    }
  }

  Future<void> _saveLang() async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;

    setState(() => _isLoading = true);
    try {
      await AuthService.instance.updateUserProfile(user.uid, {
        'native_language': _selectedLanguage,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Language updated successfully'),
            backgroundColor: ColorTheme.primaryDark,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e is Exception
                ? e.toString().replaceFirst('Exception: ', '')
                : 'Failed to update language'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }


  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadLang();
  }

  final List<Widget> _pages = [
    const ContactsPageView(),
    const RecentsPageView(),
    const ProfilePageView(),
  ];

  void _onPageChanged(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  void _onItemTapped(int index) {
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: ColorTheme.backgroundColor,
      drawer: Drawer(
        backgroundColor: ColorTheme.backgroundColor,
        child: Column(
          children: [
            DrawerHeader(
              decoration: const BoxDecoration(
                color: ColorTheme.primaryDark,
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset("assets/tether_icon_container.png", height: 60),
                    const SizedBox(height: 12),
                    const Text(
                      'Tether',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            const Divider(),
            CreateGroup(),
            _buildLanguageDropdown(),
            ListTile(
              leading: const Icon(Icons.logout, color: ColorTheme.primaryDark),
              title: const Text(
                'Sign Out',
                style: TextStyle(
                  color: ColorTheme.primaryDark,
                  fontWeight: FontWeight.bold,
                ),
              ),
              onTap: () async {
                final bool? confirm = await showDialog<bool>(
                  context: context,
                  builder: (context) =>
                      AlertDialog(
                        backgroundColor: ColorTheme.backgroundColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        title: const Text(
                          'Sign Out',
                          style: TextStyle(color: ColorTheme.primaryDark),
                        ),
                        content: const Text(
                          'Are you sure you want to sign out?',
                          style: TextStyle(color: ColorTheme.textSecondary),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text(
                              'Cancel',
                              style: TextStyle(color: ColorTheme.textSecondary),
                            ),
                          ),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(context, true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: ColorTheme.primaryDark,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: const Text('Sign Out'),
                          ),
                        ],
                      ),
                );

                if (confirm == true) {
                  await AuthService.instance.signOut();
                  if (mounted) {
                    Navigator
                        .of(context, rootNavigator: true)
                        .pushAndRemoveUntil(
                      MaterialPageRoute(builder: (context) => const AuthView()),
                          (route) => false,
                    );
                  }
                }
              },
            ),
            Container(
              height: 80,
              color: ColorTheme.primaryDark,
            ),
          ],
        ),
      ),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.menu, color: ColorTheme.primaryDark),
          onPressed: () {
            _scaffoldKey.currentState?.openDrawer();
          },
        ),
        title: const Text(
          'Tether',
          style: TextStyle(
            color: ColorTheme.primaryDark,
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(
                Icons.add_circle_outline, color: ColorTheme.primaryDark,
                size: 28),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const FindChatView()),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) =>
              const ChatView(
                currentChat: {
                  'uid': 'tether_ai',
                  'displayName': 'Tether AI',
                  'username': 'tether_ai',
                  'photoUrl': 'assets/tether_icon_container.png',
                },
              ),
            ),
          );
        },
        backgroundColor: ColorTheme.primaryDark,
        shape: const CircleBorder(),
        child: const Icon(Icons.auto_awesome, color: Colors.white, size: 28),
      ),
      body: PageView(
        controller: _pageController,
        onPageChanged: _onPageChanged,
        physics: const BouncingScrollPhysics(),
        children: _pages,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: _onItemTapped,
          backgroundColor: Colors.white,
          selectedItemColor: ColorTheme.primaryDark,
          unselectedItemColor: ColorTheme.textSecondary.withValues(alpha: 0.6),
          selectedFontSize: 12,
          unselectedFontSize: 12,
          type: BottomNavigationBarType.fixed,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.contacts_outlined),
              activeIcon: Icon(Icons.contacts),
              label: 'Contacts',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.history_outlined),
              activeIcon: Icon(Icons.history),
              label: 'Recents',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_outline),
              activeIcon: Icon(Icons.person),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageDropdown() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: ColorTheme.inputBorder.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedLanguage,
                isExpanded: true,
                icon: const Icon(
                    Icons.language_outlined, color: ColorTheme.primaryDark),
                dropdownColor: Colors.white,
                style: const TextStyle(
                    fontSize: 16, color: ColorTheme.primaryDark),
                onChanged: _isLoading ? null : (String? newValue) {
                  if (newValue != null) {
                    setState(() => _selectedLanguage = newValue);
                    _saveLang();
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
          ),
          if (_isLoading)
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: ColorTheme.primaryDark,
              ),
            ),
        ],
      ),
    );
  }
}
