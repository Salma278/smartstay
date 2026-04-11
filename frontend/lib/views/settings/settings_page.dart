import 'package:flutter/material.dart';
import 'package:smartstay/core/constants/app_color.dart';
import 'package:smartstay/views/auth/login_screen.dart';
import 'package:smartstay/views/settings/change_password_page.dart';
import 'package:smartstay/views/settings/country_page.dart';
import 'package:smartstay/views/settings/language_page.dart';
import 'package:smartstay/widgets/cards/section_card.dart';
import 'package:smartstay/widgets/section_title.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  static const Color _bgColor = Color(0xFFF6F6F6);
  static const Color _textDark = Color(0xFF202020);
  static const Color _textGrey = Color(0xFF7B7B7B);

  bool notificationsEnabled = false;
  bool appNotificationsEnabled = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            _buildTopBar(context),
            const SizedBox(height: 20),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: SectionTitle(
                title: "Manage settings",
                subtitle: "Update your account preferences and notifications.",
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                child: Column(
                  children: [
                    _buildSectionTitle("Account", Icons.person_outline),
                    const SizedBox(height: 12),
                    SectionCard(
                      child: Column(
                        children: [
                          _buildArrowTile(
                            title: "Change password",
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      const ChangePasswordPage(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    _buildSectionTitle(
                      "Notifications",
                      Icons.notifications_none,
                    ),
                    const SizedBox(height: 12),
                    SectionCard(
                      child: Column(
                        children: [
                          SwitchListTile(
                            value: notificationsEnabled,
                            activeColor: AppColors.primary,
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              "Notifications",
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: _textDark,
                              ),
                            ),
                            subtitle: const Text(
                              "General notifications",
                              style: TextStyle(color: _textGrey),
                            ),
                            onChanged: (value) {
                              setState(() {
                                notificationsEnabled = value;
                              });
                            },
                          ),
                          const Divider(height: 1),
                          SwitchListTile(
                            value: appNotificationsEnabled,
                            activeColor: AppColors.primary,
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              "App notification",
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: _textDark,
                              ),
                            ),
                            subtitle: const Text(
                              "Receive app alerts",
                              style: TextStyle(color: _textGrey),
                            ),
                            onChanged: (value) {
                              setState(() {
                                appNotificationsEnabled = value;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    _buildSectionTitle("More", Icons.more_horiz),
                    const SizedBox(height: 12),
                    SectionCard(
                      child: Column(
                        children: [
                          _buildArrowTile(
                            title: "Language",
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const LanguagePage(),
                                ),
                              );
                            },
                          ),
                          const Divider(height: 1),
                          _buildArrowTile(
                            title: "Country",
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const CountryPage(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                    SizedBox(
                      width: 180,
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pushAndRemoveUntil(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const LoginScreen(),
                            ),
                            (route) => false,
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(26),
                          ),
                        ),
                        icon: const Icon(
                          Icons.logout,
                          color: AppColors.primary,
                        ),
                        label: const Text(
                          "Logout",
                          style: TextStyle(
                            color: _textDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          _iconBox(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => Navigator.pop(context),
              child: const Center(
                child: Icon(
                  Icons.arrow_back_ios_new,
                  color: _textDark,
                  size: 20,
                ),
              ),
            ),
          ),
          const Spacer(),
          const Text(
            "Settings",
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: _textDark,
            ),
          ),
          const Spacer(),
          _iconBox(
            child: const Icon(Icons.settings_outlined, color: _textDark),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: _textDark,
          ),
        ),
      ],
    );
  }

  Widget _buildArrowTile({required String title, required VoidCallback onTap}) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w700, color: _textDark),
      ),
      trailing: const Icon(
        Icons.arrow_forward_ios_rounded,
        size: 16,
        color: _textGrey,
      ),
      onTap: onTap,
    );
  }

  Widget _iconBox({required Widget child}) {
    return Container(
      height: 48,
      width: 48,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Center(child: child),
    );
  }
}
