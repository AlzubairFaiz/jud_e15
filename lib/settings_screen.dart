import 'package:flutter/material.dart';
import 'package:jud_e15/courts_screen.dart';
import 'package:jud_e15/fee_items_screen.dart';
import 'package:jud_e15/court_summary_screen.dart';
import 'package:jud_e15/reports_67_screen.dart';
import 'package:jud_e15/printer_setup_screen.dart';
import 'package:jud_e15/approval_settings_screen.dart';

class SettingsScreen extends StatelessWidget {
  final VoidCallback? onDataChanged; // callback لتحديث الشاشة الرئيسية
  
  const SettingsScreen({super.key, this.onDataChanged});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFF8B4513), // Brown/Orange from logo
              const Color(0xFF8B4513).withOpacity(0.8),
              Colors.grey.shade50,
            ],
            stops: const [0.0, 0.3, 0.3],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Custom App Bar
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Row(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: 16),
                    const Text(
                      'الإعدادات',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ),
              ),
              // Content
              Expanded(
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(30),
                      topRight: Radius.circular(30),
                    ),
                  ),
                  child: ListView(
                    padding: const EdgeInsets.all(20.0),
                    children: [
                      // إدارة المحاكم والبنود
                      _buildSettingsCard(
                        title: 'إدارة البيانات الأساسية',
                        icon: Icons.admin_panel_settings,
                        iconColor: const Color(0xFF8B4513),
                        children: [
                          _buildSettingsItem(
                            icon: Icons.account_balance,
                            iconColor: Colors.blue,
                            title: 'إدارة المحاكم',
                            subtitle: 'إضافة وتعديل وحذف المحاكم',
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => const CourtsScreen(),
                                ),
                              );
                            },
                          ),
                          _buildSettingsItem(
                            icon: Icons.list_alt,
                            iconColor: Colors.green,
                            title: 'إدارة بنود الرسوم',
                            subtitle: 'إضافة وتعديل وحذف بنود الرسوم',
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => const FeeItemsScreen(),
                                ),
                              );
                            },
                          ),
                          _buildSettingsItem(
                            icon: Icons.summarize,
                            iconColor: Colors.orange,
                            title: 'التقرير الكلي',
                            subtitle: 'إدارة التقارير الكلية للمحاكم',
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => const CourtSummaryScreen(),
                                ),
                              );
                            },
                          ),
                          _buildSettingsItem(
                            icon: Icons.approval,
                            iconColor: Colors.purple,
                            title: 'إعدادات الاعتماد',
                            subtitle: 'إعداد أسماء المعتمد والمتحصل',
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => const ApprovalSettingsScreen(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      
                      const SizedBox(height: 20),
                      
                  // التقارير الرسمية
                  _buildSettingsCard(
                    title: 'التقارير الرسمية',
                    icon: Icons.description,
                    iconColor: const Color(0xFF8B4513),
                    children: [
                      _buildSettingsItem(
                        icon: Icons.check_circle,
                        iconColor: Colors.green,
                        title: 'تقارير 67',
                        subtitle: 'اعتماد الإيصالات وتحويلها إلى تقرير رسمي',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => Reports67Screen(
                                onDataChanged: onDataChanged,
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  
                  // إعدادات الطباعة
                  _buildSettingsCard(
                    title: 'إعدادات الطباعة',
                    icon: Icons.print,
                    iconColor: const Color(0xFF8B4513),
                    children: [
                      _buildSettingsItem(
                        icon: Icons.print_outlined,
                        iconColor: const Color(0xFF8B4513),
                        title: 'تعريف الطابعة',
                        subtitle: 'إعداد الطابعة للطباعة عبر USB OTG',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => const PrinterSetupScreen(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                      
                      const SizedBox(height: 20),
                      
                      // النسخ الاحتياطي
                      _buildSettingsCard(
                        title: 'النسخ الاحتياطي',
                        icon: Icons.backup,
                        iconColor: Colors.orange,
                        children: [
                          _buildSettingsItem(
                            icon: Icons.cloud_upload,
                            iconColor: Colors.blue,
                            title: 'نسخ احتياطي للبيانات',
                            subtitle: 'حفظ نسخة من بياناتك على Google Drive',
                            onTap: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('سيتم إضافة هذه الميزة قريباً'),
                                  backgroundColor: Color(0xFF8B4513),
                                ),
                              );
                            },
                          ),
                          _buildSettingsItem(
                            icon: Icons.cloud_download,
                            iconColor: Colors.green,
                            title: 'استعادة البيانات',
                            subtitle: 'استعادة بياناتك من نسخة احتياطية',
                            onTap: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('سيتم إضافة هذه الميزة قريباً'),
                                  backgroundColor: Color(0xFF8B4513),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsCard({
    required String title,
    required IconData icon,
    required Color iconColor,
    required List<Widget> children,
  }) {
    return Card(
      elevation: 6,
      shadowColor: Colors.black.withOpacity(0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white,
              Colors.grey.shade50,
            ],
          ),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: iconColor.withOpacity(0.1),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Row(
                children: [
                  Icon(icon, color: iconColor, size: 24),
                  const SizedBox(width: 12),
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: iconColor,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ],
              ),
            ),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsItem({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: Colors.white.withOpacity(0.5),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: iconColor, size: 20),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                          fontFamily: 'Cairo',
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade600,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios,
                  size: 16,
                  color: Colors.grey.shade400,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
