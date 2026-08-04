import 'package:fire_course/theme/theme.dart';
import 'package:flutter/material.dart';

class ContactsPageView extends StatefulWidget {
  const ContactsPageView({super.key});

  @override
  State<ContactsPageView> createState() => _ContactsPageViewState();
}

class _ContactsPageViewState extends State<ContactsPageView> {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: ColorTheme.backgroundColor,
      child: const Center(
        child: Text(
          'Contacts',
          style: TextStyle(
            color: ColorTheme.primaryDark,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
