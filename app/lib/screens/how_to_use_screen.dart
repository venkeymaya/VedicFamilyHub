import 'package:flutter/material.dart';

import '../core/theme.dart';

class HowToUseScreen extends StatelessWidget {
  final bool isFirstTime;
  const HowToUseScreen({super.key, this.isFirstTime = false});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('How to Use Vedic Family Hub'),
        automaticallyImplyLeading: !isFirstTime,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: AppColors.sacredGradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Vanakkam! 🙏',
                  style: t.titleLarge!.copyWith(
                      color: Colors.white, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  'Never miss a family member\'s Janma Nakshatra (star) birthday again. Here is a quick 1-minute guide.',
                  style: t.bodyMedium!.copyWith(color: Colors.white),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const _StepCard(
            step: '1',
            icon: Icons.groups_outlined,
            title: 'Create or Join a Family',
            body:
                'Start a family group and pick your home city (Tamil Nadu quick-select included) so sunrise & Nakshatras match your location.\n\nShare the 6-digit invite code (found in Settings) with relatives so everyone joins the same group. You can also belong to multiple families and switch from the top bar.',
          ),
          const _StepCard(
            step: '2',
            icon: Icons.person_add_alt_1,
            title: 'Add Family Members (2 Ways)',
            body:
                '• I know the star: Pick their Tamil or Lunar birth month and Nakshatra directly.\n'
                '• Calculate from birth: Enter DOB, exact time, and birth city to auto-calculate Janma Nakshatra, birth month, Pada & Rashi.\n\n'
                'Star birthdays are celebrated once a year when both the birth month and Nakshatra match (e.g. Karthigai · Poorattathi). Set "Child of" and "Spouse of" to grow your Family Tree.',
          ),
          const _StepCard(
            step: '3',
            icon: Icons.calendar_month,
            title: '45-Day Stars & 30-Day Birthdays',
            body:
                'Your Home screen highlights today\'s prevailing Nakshatra and lists all family star birthdays coming up in the next 30 days.\n\nTap "Next 45 Days" on the top card anytime to view the full 45-day Nakshatra & Tamil month calendar.',
          ),
          const _StepCard(
            step: '4',
            icon: Icons.notifications_active_outlined,
            title: 'Group Wish Alerts',
            body:
                'Everyone who joined your family gets push alerts for upcoming star birthdays.\n\nOpen Settings (sliders icon at top-right) to choose when alerts fire: On the day, 1 day before, 1 week before, or 1 month before.',
          ),
          const _StepCard(
            step: '5',
            icon: Icons.account_tree_outlined,
            title: 'Family Tree & Wish Board',
            body:
                '• Family Tree: Pinch to zoom and pan your visual multi-generation tree. Tap any card to edit details.\n'
                '• Wish Board: Send blessings (or tap a one-tap Tamil/English wish). Everyone in the family gets notified!',
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              icon: const Icon(Icons.check),
              label: Text(isFirstTime ? 'Get Started' : 'Got It'),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  final String step, title, body;
  final IconData icon;
  const _StepCard({
    required this.step,
    required this.icon,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.saffron.withValues(alpha: 0.2),
              child: Icon(icon, color: AppColors.saffron, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$step. $title',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: AppColors.gold),
                  ),
                  const SizedBox(height: 6),
                  Text(body,
                      style: const TextStyle(
                          height: 1.4, color: AppColors.text, fontSize: 13.5)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
