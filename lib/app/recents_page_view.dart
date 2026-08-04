import 'package:fire_course/theme/theme.dart';
import 'package:flutter/material.dart';

class RecentsPageView extends StatefulWidget {
  const RecentsPageView({super.key});

  @override
  State<RecentsPageView> createState() => _RecentsPageViewState();
}

class _RecentsPageViewState extends State<RecentsPageView> {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: ColorTheme.backgroundColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Recent Conversations',
                  style: TextStyle(
                    color: ColorTheme.primaryDark,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const Expanded(
            child: Center(
              child: Text(
                'No recent conversations yet.',
                style: TextStyle(color: ColorTheme.textSecondary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
