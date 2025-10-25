import 'package:flutter/material.dart';
import 'package:jud_e15/courts_screen.dart';
import 'package:jud_e15/fee_items_screen.dart';
import 'package:jud_e15/settings_screen.dart';

class ManagementScreen extends StatefulWidget {
  const ManagementScreen({super.key});

  @override
  State<ManagementScreen> createState() => _ManagementScreenState();
}

class _ManagementScreenState extends State<ManagementScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('الإدارة'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          _buildManagementCard(
            context: context,
            icon: Icons.account_balance,
            title: 'إدارة المحاكم',
            subtitle: 'إضافة وتعديل وحذف المحاكم',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (context) => const CourtsScreen()),
              );
            },
          ),
          const SizedBox(height: 16),
          _buildManagementCard(
            context: context,
            icon: Icons.attach_money,
            title: 'إدارة بنود الرسوم',
            subtitle: 'تحديد بنود الرسوم لكل محكمة',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (context) => const FeeItemsScreen()),
              );
            },
          ),
          const SizedBox(height: 16),
           _buildManagementCard(
            context: context,
            icon: Icons.settings,
            title: 'الإعدادات',
            subtitle: 'إعدادات التطبيق والنسخ الاحتياطي',
            onTap: () {
               Navigator.of(context).push(
                MaterialPageRoute(builder: (context) => const SettingsScreen()),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildManagementCard({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 4,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
        leading: Icon(icon, size: 40, color: Theme.of(context).colorScheme.primary),
        title: Text(title, style: Theme.of(context).textTheme.titleLarge),
        subtitle: Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
        trailing: const Icon(Icons.arrow_forward_ios),
        onTap: onTap,
      ),
    );
  }
}
