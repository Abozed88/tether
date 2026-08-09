import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fire_course/auth/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../theme/theme.dart';

class ContactProfileView extends StatelessWidget {
   ContactProfileView({super.key, required this._contactUser});
   final Map<String, dynamic> _contactUser;

  @override
  Widget build(BuildContext context) {

    String birthdayStr = 'Not set';
    if (_contactUser['birthday'] != null) {
      final DateTime date = (_contactUser['birthday'] as Timestamp).toDate();
      birthdayStr = DateFormat('MMMM dd, yyyy').format(date);
    }

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: ColorTheme.primaryDark),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Container(
        color: ColorTheme.backgroundColor,
        width: double.infinity,
        child: SingleChildScrollView(
          child: Column(
            children: [
              const SizedBox(height: 48),
              _buildProfileImage(_contactUser['photoUrl']),
              const SizedBox(height: 24),
              Text(
                _contactUser['displayName'] ?? 'Tether User',
                style: const TextStyle(color: ColorTheme.primaryDark, fontSize: 28, fontWeight: FontWeight.bold),
              ),
              Text(
                '@${_contactUser['username'] ?? ''}',
                style: TextStyle(color: ColorTheme.textSecondary.withValues(alpha: 0.7), fontSize: 18),
              ),
              const SizedBox(height: 40),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  children: [
                    _buildDetailRow(
                      label: 'Full Name',
                      value: _contactUser['displayName'] ?? 'Tether User',
                    ),
                    const SizedBox(height: 16),
                    _buildDetailRow(
                      label: 'Username',
                      value: _contactUser['username'] ?? '',
                    ),
                    const SizedBox(height: 16),
                    _buildDetailRow(
                      label: 'Email',
                      value: _contactUser['email'] ?? '',
                    ),
                    const SizedBox(height: 16),
                    _buildDetailRow(
                      label: 'Birthday',
                      value: birthdayStr,
                    ),
                    const SizedBox(height: 32),
                    StreamBuilder<bool>(
                      stream: AuthService.instance.isUserBlocked(_contactUser['uid']),
                      builder: (context, snapshot) {
                        final isBlocked = snapshot.data ?? false;
                        return SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () => _showBlockConfirmation(context, isBlocked),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isBlocked ? Colors.white : Colors.red.withValues(alpha: 0.1),
                              foregroundColor: Colors.red,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: BorderSide(color: Colors.red.withValues(alpha: 0.5)),
                              ),
                            ),
                            child: Text(
                              isBlocked ? 'UNBLOCK CONTACT' : 'BLOCK CONTACT',
                              style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2),
                            ),
                          ),
                        );
                      }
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

  void _showBlockConfirmation(BuildContext context, bool isBlocked) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isBlocked ? 'Unblock Contact?' : 'Block Contact?'),
        content: Text(
          isBlocked
              ? 'Are you sure you want to unblock ${_contactUser['displayName']}?'
              : 'Blocked contacts will no longer be able to message you. You will still see them in your contacts list as blocked.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CANCEL', style: TextStyle(color: ColorTheme.textSecondary)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                if (isBlocked) {
                  await AuthService.instance.unblockUser(_contactUser['uid']);
                } else {
                  await AuthService.instance.blockUser(_contactUser['uid']);
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e')),
                  );
                }
              }
            },
            child: Text(
              isBlocked ? 'UNBLOCK' : 'BLOCK',
              style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
            ),
          ),
        ],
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
      ],
    );
  }

   Widget _buildDetailRow({
     required String label,
     required String value,
   }) {
     return Container(
       padding: const EdgeInsets.all(16),
       decoration: BoxDecoration(
         color: Colors.white,
         borderRadius: BorderRadius.circular(16),
         border: Border.all(color: ColorTheme.inputBorder.withValues(alpha: 0.3)),
       ),
       child: Row(
         crossAxisAlignment: CrossAxisAlignment.center,
         mainAxisAlignment: MainAxisAlignment.spaceBetween,
         children: [
           Text(
             label.toUpperCase(),
             style: TextStyle(
               color: ColorTheme.textSecondary.withValues(alpha: 0.6),
               fontSize: 14,
               fontWeight: FontWeight.bold,
               letterSpacing: 1.2,
             ),
           ),
           const SizedBox(height: 10),
           Text(
             value,
             style: const TextStyle(color: ColorTheme.primaryDark, fontSize: 16, fontWeight: FontWeight.w600),
           ),
         ],
       ),
     );
   }
}

