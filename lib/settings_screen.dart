import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart'; // SystemUiOverlayStyle uchun shart
import 'package:shared_preferences/shared_preferences.dart';

import 'main.dart';
import 'auth_screen.dart';

import 'dart:convert';
import 'package:http/http.dart' as http;

// ============================================================================
// PREMIUM TOAST / NOTIFICATION TIZIMI
// ============================================================================
enum ToastType { success, error, warning, info }

class PremiumToast {
  static void show(BuildContext context, String title, String message, ToastType type) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Color color;
    IconData icon;

    switch (type) {
      case ToastType.success: color = const Color(0xFF10B981); icon = CupertinoIcons.checkmark_seal_fill; break;
      case ToastType.error: color = const Color(0xFFEF4444); icon = CupertinoIcons.exclamationmark_triangle_fill; break;
      case ToastType.warning: color = const Color(0xFFF59E0B); icon = CupertinoIcons.exclamationmark_circle_fill; break;
      case ToastType.info: color = const Color(0xFF3B82F6); icon = CupertinoIcons.info_circle_fill; break;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        margin: const EdgeInsets.only(bottom: 20, left: 16, right: 16),
        content: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B).withOpacity(0.85) : Colors.white.withOpacity(0.9),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: color.withOpacity(0.3), width: 1.5),
            boxShadow: [BoxShadow(color: color.withOpacity(0.25), blurRadius: 25, offset: const Offset(0, 10))],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: color.withOpacity(0.15), shape: BoxShape.circle), child: Icon(icon, color: color, size: 24)),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(title, style: TextStyle(fontWeight: FontWeight.w900, color: isDark ? Colors.white : Colors.black, fontSize: 15, letterSpacing: -0.3)),
                          const SizedBox(height: 2),
                          Text(message, style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey[600], fontSize: 13, fontWeight: FontWeight.w500)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }
}

// ============================================================================
// PREMIUM SOZLAMALAR EKRANI
// ============================================================================
class SettingsScreen extends StatefulWidget {
  final Map<dynamic, dynamic>? selectedChild;
  const SettingsScreen({super.key, this.selectedChild});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with SingleTickerProviderStateMixin {
  bool isNotificationsEnabled = true;
  late AnimationController _fadeController;

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _fadeController = AnimationController(vsync: this, duration: const Duration(milliseconds: 600))..forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      isNotificationsEnabled = prefs.getBool('notifications') ?? true;
    });
  }

  void _toggleDarkMode(bool isDark) async {
    setState(() {
      themeNotifier.value = isDark ? ThemeMode.dark : ThemeMode.light;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isDark', isDark);

    PremiumToast.show(context, 'Mavzu o\'zgartirildi', isDark ? 'Tungi rejim faollashtirildi' : 'Kunduzgi rejim faollashtirildi', ToastType.info);
  }

  void _showLogoutDialog() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Logout',
      barrierColor: Colors.black.withOpacity(0.5),
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, anim1, anim2) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Center(
            child: Material(
              color: Colors.transparent,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 30),
                padding: const EdgeInsets.all(30),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: Colors.white.withOpacity(0.05)),
                  boxShadow: [BoxShadow(color: const Color(0xFFEF4444).withOpacity(0.2), blurRadius: 40, offset: const Offset(0, 15))],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: const Color(0xFFEF4444).withOpacity(0.1), shape: BoxShape.circle), child: const Icon(CupertinoIcons.square_arrow_right, color: Color(0xFFEF4444), size: 40)),
                    const SizedBox(height: 24),
                    Text('Hisobdan chiqish', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: isDark ? Colors.white : Colors.black)),
                    const SizedBox(height: 12),
                    Text('Haqiqatan ham hisobdan chiqmoqchimisiz? Barcha seanslaringiz yopiladi.', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: isDark ? Colors.grey[400] : Colors.grey[600], height: 1.5, fontWeight: FontWeight.w500)),
                    const SizedBox(height: 32),
                    Row(
                      children: [
                        Expanded(child: CupertinoButton(padding: const EdgeInsets.symmetric(vertical: 16), color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(16), onPressed: () => Navigator.pop(context), child: Text('Bekor qilish', style: TextStyle(color: isDark ? Colors.white : Colors.black, fontWeight: FontWeight.bold, fontSize: 15)))),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFEF4444), Color(0xFFE11D48)]), borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: const Color(0xFFEF4444).withOpacity(0.4), blurRadius: 15, offset: const Offset(0, 5))]),
                            child: CupertinoButton(padding: const EdgeInsets.symmetric(vertical: 16), onPressed: _performLogout, child: const Text('Chiqish', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15))),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, anim1, anim2, child) {
        return Transform.scale(scale: 0.9 + (0.1 * anim1.value), child: FadeTransition(opacity: anim1, child: child));
      },
    );
  }

  Future<void> _performLogout() async {
    Navigator.pop(context);
    showDialog(context: context, barrierDismissible: false, builder: (context) => const Center(child: CupertinoActivityIndicator(radius: 20, color: Colors.white)));
    await Future.delayed(const Duration(milliseconds: 1500));
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(context, CupertinoPageRoute(builder: (context) => const LoginScreen()), (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgGradient = isDark
        ? const LinearGradient(colors: [Color(0xFF0B0F19), Color(0xFF111827)], begin: Alignment.topCenter, end: Alignment.bottomCenter)
        : const LinearGradient(colors: [Color(0xFFF8FAFC), Color(0xFFF1F5F9)], begin: Alignment.topCenter, end: Alignment.bottomCenter);

    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subtitleColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: PremiumBounce(onTap: () => Navigator.pop(context), child: Container(margin: const EdgeInsets.all(8), decoration: BoxDecoration(color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.05), shape: BoxShape.circle), child: Icon(CupertinoIcons.back, color: textColor))),
          title: Text('Sozlamalar', style: TextStyle(fontWeight: FontWeight.w900, color: textColor)),
          centerTitle: true,
        ),
        body: Container(
          decoration: BoxDecoration(gradient: bgGradient),
          child: SafeArea(
            child: FadeTransition(
              opacity: _fadeController,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                physics: const BouncingScrollPhysics(),
                children: [
                  Text('Hisob', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: subtitleColor, letterSpacing: 1.2)),
                  const SizedBox(height: 12),
                  _buildSettingsGroup(
                    isDark, cardColor,
                    children: [
                      _buildSettingItem('Shaxsiy ma\'lumotlar', 'Farzandingiz ma\'lumotlari', CupertinoIcons.person_alt_circle_fill, const [Color(0xFF3B82F6), Color(0xFF2563EB)], isDark, textColor, subtitleColor,
                          onTap: () => Navigator.push(context, CupertinoPageRoute(builder: (context) => PersonalInfoScreen(selectedChild: widget.selectedChild)))
                      ),
                      _buildDivider(isDark),
                      _buildSettingItem('Farzandlar ro\'yxati', 'Barcha farzandlar holati', CupertinoIcons.person_2_fill, const [Color(0xFF8B5CF6), Color(0xFF6D28D9)], isDark, textColor, subtitleColor, onTap: () => Navigator.push(context, CupertinoPageRoute(builder: (context) => const StudentInfoScreen()))),
                    ],
                  ),
                  const SizedBox(height: 24),

                  Text('Ilova sozlamalari', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: subtitleColor, letterSpacing: 1.2)),
                  const SizedBox(height: 12),
                  _buildSettingsGroup(
                    isDark, cardColor,
                    children: [
                      _buildToggleItem('Tungi rejim', 'Ko\'zni charchatmaydigan mavzu', CupertinoIcons.moon_stars_fill, const [Color(0xFF10B981), Color(0xFF059669)], themeNotifier.value == ThemeMode.dark, _toggleDarkMode, isDark, textColor, subtitleColor),
                      _buildDivider(isDark),
                      _buildToggleItem('Xabarnomalar', 'Kunlik hisobot va eslatmalar', CupertinoIcons.bell_fill, const [Color(0xFFF59E0B), Color(0xFFD97706)], isNotificationsEnabled, (val) async {
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setBool('notifications', val);
                        setState(() => isNotificationsEnabled = val);
                        PremiumToast.show(context, 'Bildirishnomalar', val ? 'Xabarnomalar yoqildi' : 'Xabarnomalar o\'chirildi', val ? ToastType.success : ToastType.warning);
                      }, isDark, textColor, subtitleColor),
                      _buildDivider(isDark),
                      _buildSettingItem('Ilova tili', 'O\'zbek tili', CupertinoIcons.globe, const [Color(0xFF0EA5E9), Color(0xFF0284C7)], isDark, textColor, subtitleColor, onTap: () => PremiumToast.show(context, 'Til sozlamalari', 'Boshqa tillar tez orada qo\'shiladi', ToastType.info)),
                    ],
                  ),
                  const SizedBox(height: 24),

                  Text('Qo\'shimcha', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: subtitleColor, letterSpacing: 1.2)),
                  const SizedBox(height: 12),
                  _buildSettingsGroup(
                    isDark, cardColor,
                    children: [
                      _buildSettingItem('Maxfiylik siyosati', 'Foydalanish shartlari', CupertinoIcons.doc_checkmark_fill, const [Color(0xFF64748B), Color(0xFF475569)], isDark, textColor, subtitleColor, onTap: () => Navigator.push(context, CupertinoPageRoute(builder: (context) => const PrivacyPolicyScreen()))),
                    ],
                  ),
                  const SizedBox(height: 36),

                  PremiumBounce(
                    onTap: _showLogoutDialog,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFFEF4444), Color(0xFFE11D48)]),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [BoxShadow(color: const Color(0xFFEF4444).withOpacity(0.3), blurRadius: 20, offset: const Offset(0, 8))],
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(CupertinoIcons.power, color: Colors.white, size: 22),
                          SizedBox(width: 10),
                          Text('Hisobdan chiqish', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 60),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsGroup(bool isDark, Color cardColor, {required List<Widget> children}) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.transparent),
        boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: Column(children: children),
    );
  }

  Widget _buildDivider(bool isDark) {
    return Padding(padding: const EdgeInsets.only(left: 65), child: Divider(height: 1, color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.withOpacity(0.1)));
  }

  Widget _buildSettingItem(String title, String subtitle, IconData icon, List<Color> gradient, bool isDark, Color textColor, Color subColor, {VoidCallback? onTap}) {
    return PremiumBounce(
      onTap: onTap ?? () {},
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            _buildPremiumIcon(icon, gradient),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: textColor)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(color: subColor, fontSize: 12, fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            Icon(CupertinoIcons.chevron_right, color: subColor.withOpacity(0.5), size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildToggleItem(String title, String subtitle, IconData icon, List<Color> gradient, bool value, Function(bool) onChanged, bool isDark, Color textColor, Color subColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Row(
        children: [
          _buildPremiumIcon(icon, gradient),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: textColor)),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(color: subColor, fontSize: 12, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
          CupertinoSwitch(value: value, activeColor: gradient[0], onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _buildPremiumIcon(IconData icon, List<Color> gradient) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: gradient[0].withOpacity(0.15), borderRadius: BorderRadius.circular(16)),
      child: ShaderMask(
        shaderCallback: (bounds) => LinearGradient(colors: gradient, begin: Alignment.topLeft, end: Alignment.bottomRight).createShader(bounds),
        child: Icon(icon, color: Colors.white, size: 24),
      ),
    );
  }
}

// ============================================================================
// 1. SHAXSIY MA'LUMOTLAR EKRANI
// ============================================================================
class PersonalInfoScreen extends StatefulWidget {
  final Map<dynamic, dynamic>? selectedChild;
  const PersonalInfoScreen({super.key, this.selectedChild});

  @override
  State<PersonalInfoScreen> createState() => _PersonalInfoScreenState();
}

class _PersonalInfoScreenState extends State<PersonalInfoScreen> {
  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _schoolCtrl = TextEditingController();
  final _classCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _populateInstantData();
  }

  Future<void> _populateInstantData() async {
    if (widget.selectedChild != null) {
      String fullName = widget.selectedChild!['name'] ?? 'Noma\'lum';
      List<String> nameParts = fullName.split(' ');

      _firstNameCtrl.text = nameParts.isNotEmpty ? nameParts[0] : '';
      _lastNameCtrl.text = nameParts.length > 1 ? nameParts.sublist(1).join(' ') : '';
      _schoolCtrl.text = widget.selectedChild!['school'] ?? 'Kiritilmagan';
      _classCtrl.text = widget.selectedChild!['sinf'] ?? 'Kiritilmagan';
    }

    final prefs = await SharedPreferences.getInstance();
    String rawPhone = prefs.getString('phone') ?? '953281507';
    String cleanPhone = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanPhone.startsWith('998')) {
      cleanPhone = cleanPhone.substring(3);
    }
    setState(() {
      _phoneCtrl.text = '+998 $cleanPhone';
    });
  }

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _schoolCtrl.dispose();
    _classCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _showRestrictedAlert() {
    PremiumToast.show(context, 'Tahrirlash yopiq', 'Ma\'lumotlarni o\'zgartirish faqat maktab ma\'muriyati orqali amalga oshiriladi.', ToastType.warning);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgGradient = isDark ? const LinearGradient(colors: [Color(0xFF0B0F19), Color(0xFF111827)], begin: Alignment.topCenter, end: Alignment.bottomCenter) : const LinearGradient(colors: [Color(0xFFF8FAFC), Color(0xFFF1F5F9)], begin: Alignment.topCenter, end: Alignment.bottomCenter);
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: PremiumBounce(onTap: () => Navigator.pop(context), child: Container(margin: const EdgeInsets.all(8), decoration: BoxDecoration(color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.05), shape: BoxShape.circle), child: Icon(CupertinoIcons.back, color: textColor))),
          title: Text('O\'quvchi profili', style: TextStyle(fontWeight: FontWeight.w900, color: textColor)),
          centerTitle: true,
        ),
        body: Container(
          height: double.infinity,
          decoration: BoxDecoration(gradient: bgGradient),
          child: SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Center(
                    child: PremiumBounce(
                      onTap: _showRestrictedAlert,
                      child: Stack(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFF3B82F6).withOpacity(0.5), width: 2), boxShadow: [BoxShadow(color: const Color(0xFF3B82F6).withOpacity(0.2), blurRadius: 20, spreadRadius: 5)]),
                            child: const CircleAvatar(radius: 50, backgroundColor: Color(0xFF1E293B), child: Icon(CupertinoIcons.person_fill, size: 50, color: Colors.white)),
                          ),
                          Positioned(
                            bottom: 0, right: 0,
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF64748B), Color(0xFF475569)]), shape: BoxShape.circle, border: Border.all(color: isDark ? const Color(0xFF0B0F19) : Colors.white, width: 3)),
                              child: const Icon(CupertinoIcons.lock_fill, color: Colors.white, size: 16),
                            ),
                          )
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  _PremiumTextField(label: 'Ism', controller: _firstNameCtrl, icon: CupertinoIcons.person, isDark: isDark, readOnly: true, onTap: _showRestrictedAlert),
                  const SizedBox(height: 16),
                  _PremiumTextField(label: 'Familiya', controller: _lastNameCtrl, icon: CupertinoIcons.person_2, isDark: isDark, readOnly: true, onTap: _showRestrictedAlert),
                  const SizedBox(height: 16),
                  _PremiumTextField(label: 'Maktab nomi', controller: _schoolCtrl, icon: CupertinoIcons.building_2_fill, isDark: isDark, readOnly: true, onTap: _showRestrictedAlert),
                  const SizedBox(height: 16),
                  _PremiumTextField(label: 'O\'qiyotgan sinfi', controller: _classCtrl, icon: CupertinoIcons.book_solid, isDark: isDark, readOnly: true, onTap: _showRestrictedAlert),
                  const SizedBox(height: 16),
                  _PremiumTextField(label: 'Ota-ona telefon raqami', controller: _phoneCtrl, icon: CupertinoIcons.phone, isDark: isDark, readOnly: true, onTap: _showRestrictedAlert),

                  const SizedBox(height: 40),

                  PremiumBounce(
                    onTap: _showRestrictedAlert,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFF64748B), Color(0xFF475569)]),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 15, offset: const Offset(0, 5))],
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(CupertinoIcons.lock_fill, color: Colors.white, size: 18),
                          SizedBox(width: 8),
                          Text('Tahrirlash yopiq', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PremiumTextField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final IconData icon;
  final bool isDark;
  final bool readOnly;
  final VoidCallback onTap;

  const _PremiumTextField({
    required this.label,
    required this.controller,
    required this.icon,
    required this.isDark,
    required this.readOnly,
    required this.onTap
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey[700], fontSize: 13, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.withOpacity(0.1), width: 1),
            ),
            child: TextFormField(
              controller: controller,
              enabled: false,
              style: TextStyle(color: isDark ? Colors.white : Colors.black, fontWeight: FontWeight.w600, fontSize: 15),
              decoration: InputDecoration(
                prefixIcon: Icon(icon, color: Colors.grey, size: 20),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 18),
                disabledBorder: InputBorder.none,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// 2. FARZANDLAR RO'YXATI EKRANI
// ============================================================================
class StudentInfoScreen extends StatefulWidget {
  const StudentInfoScreen({super.key});

  @override
  State<StudentInfoScreen> createState() => _StudentInfoScreenState();
}

class _StudentInfoScreenState extends State<StudentInfoScreen> with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  List<Map<String, dynamic>> _filteredChildren = [];
  late AnimationController _fadeController;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..forward();
    _fetchChildrenData();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _fetchChildrenData() async {
    final prefs = await SharedPreferences.getInstance();
    final String token = prefs.getString('token') ?? '';
    String rawPhone = prefs.getString('phone') ?? '';

    String cleanPhone = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanPhone.startsWith('998')) {
      cleanPhone = cleanPhone.substring(3);
    }

    try {
      final response = await http.get(
        Uri.parse('https://my.skor.uz/api/bot/profile-by-phone?phone=$cleanPhone'),
        headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'ok' && data['children'] != null) {
          final List dynamicChildren = data['children'];
          final List<Map<String, dynamic>> cleanedList = dynamicChildren.map((child) => {
            "name": child["name"] ?? "Noma'lum",
            "school": child["school"] ?? "Maktab belgilanmagan",
            "sinf": child["sinf"] ?? "-",
            "is_bot": child["is_bot"] == true,
            "is_premium": child["is_premium"] == true,
            "premium_until": child["premium_until"],
          }).toList();

          if (mounted) {
            setState(() {
              _filteredChildren = cleanedList;
              _isLoading = false;
            });
          }
        } else {
          if (mounted) setState(() => _isLoading = false);
        }
      } else {
        if (mounted) setState(() => _isLoading = false);
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return '';
    try {
      DateTime dt = DateTime.parse(dateStr);
      const months = ["Yan", "Fev", "Mar", "Apr", "May", "Iyun", "Iyl", "Avg", "Sen", "Okt", "Noy", "Dek"];
      return "${dt.day}-${months[dt.month - 1]}, ${dt.year}";
    } catch (e) {
      return dateStr.split(' ')[0];
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgGradient = isDark ? const LinearGradient(colors: [Color(0xFF0B0F19), Color(0xFF111827)], begin: Alignment.topCenter, end: Alignment.bottomCenter) : const LinearGradient(colors: [Color(0xFFF8FAFC), Color(0xFFF1F5F9)], begin: Alignment.topCenter, end: Alignment.bottomCenter);
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: PremiumBounce(onTap: () => Navigator.pop(context), child: Container(margin: const EdgeInsets.all(8), decoration: BoxDecoration(color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.05), shape: BoxShape.circle), child: Icon(CupertinoIcons.back, color: textColor))),
          title: Text('Barcha farzandlar', style: TextStyle(fontWeight: FontWeight.w900, color: textColor)),
          centerTitle: true,
        ),
        body: Container(
          height: double.infinity,
          decoration: BoxDecoration(gradient: bgGradient),
          child: SafeArea(
            child: _isLoading
                ? const Center(child: CupertinoActivityIndicator(radius: 15))
                : _filteredChildren.isEmpty
                ? _buildEmptyState(isDark, textColor)
                : FadeTransition(
              opacity: _fadeController,
              child: ListView.builder(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(20),
                itemCount: _filteredChildren.length,
                itemBuilder: (context, index) {
                  final child = _filteredChildren[index];
                  return _buildChildCard(child, isDark);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChildCard(Map<String, dynamic> child, bool isDark) {
    final bool isPremium = child['is_premium'];
    final bool isBot = child['is_bot'];

    if (isPremium) {
      return PremiumBounce(
        onTap: () {},
        child: Container(
          margin: const EdgeInsets.only(bottom: 20),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)], begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(32),
            boxShadow: [BoxShadow(color: const Color(0xFF6366F1).withOpacity(0.4), blurRadius: 25, offset: const Offset(0, 10))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
                    child: CircleAvatar(radius: 28, backgroundColor: Colors.white, child: Text(child['name'][0], style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Color(0xFF6366F1)))),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(child['name'], style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -0.5), maxLines: 1, overflow: TextOverflow.ellipsis)),
                            if (isBot) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
                                child: const Row(
                                  children: [
                                    Icon(Icons.smart_toy_rounded, color: Colors.white, size: 14),
                                    SizedBox(width: 4),
                                    Text('BOT', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                                  ],
                                ),
                              ),
                            ]
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(CupertinoIcons.building_2_fill, color: Colors.white70, size: 14),
                            const SizedBox(width: 6),
                            Text(child['school'], style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(CupertinoIcons.book_solid, color: Colors.white70, size: 14),
                            const SizedBox(width: 6),
                            Text('${child['sinf']} sinf', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(color: Colors.black.withOpacity(0.15), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white.withOpacity(0.1))),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(CupertinoIcons.star_circle_fill, color: Colors.amber, size: 20),
                        SizedBox(width: 8),
                        Text('Premium aktiv', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                      ],
                    ),
                    if (child['premium_until'] != null)
                      Text('Gacha: ${_formatDate(child['premium_until'])}', style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 11, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
      final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
      final subColor = isDark ? Colors.grey[400]! : Colors.grey[600]!;

      return PremiumBounce(
        onTap: () {},
        child: Container(
          margin: const EdgeInsets.only(bottom: 20),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.withOpacity(0.1)),
            boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 20, offset: const Offset(0, 10))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(color: const Color(0xFF64748B).withOpacity(0.1), shape: BoxShape.circle),
                    child: CircleAvatar(radius: 28, backgroundColor: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9), child: Text(child['name'][0], style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: subColor))),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(child['name'], style: TextStyle(color: textColor, fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -0.5), maxLines: 1, overflow: TextOverflow.ellipsis)),
                            if (isBot) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(color: const Color(0xFF64748B).withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
                                child: Row(
                                  children: [
                                    Icon(Icons.smart_toy_rounded, color: subColor, size: 14),
                                    const SizedBox(width: 4),
                                    Text('BOT', style: TextStyle(color: subColor, fontSize: 10, fontWeight: FontWeight.bold)),
                                  ],
                                ),
                              ),
                            ]
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(CupertinoIcons.building_2_fill, color: subColor, size: 14),
                            const SizedBox(width: 6),
                            Text(child['school'], style: TextStyle(color: subColor, fontSize: 13, fontWeight: FontWeight.w500)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(CupertinoIcons.book_solid, color: subColor, size: 14),
                            const SizedBox(width: 6),
                            Text('${child['sinf']} sinf', style: TextStyle(color: subColor, fontSize: 13, fontWeight: FontWeight.w500)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(color: isDark ? Colors.white.withOpacity(0.02) : Colors.black.withOpacity(0.02), borderRadius: BorderRadius.circular(20)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(CupertinoIcons.star_slash_fill, color: subColor, size: 20),
                        const SizedBox(width: 8),
                        Text('Premium emas', style: TextStyle(color: subColor, fontWeight: FontWeight.bold, fontSize: 13)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  Widget _buildEmptyState(bool isDark, Color textColor) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.03), shape: BoxShape.circle),
            child: Icon(CupertinoIcons.person_3_fill, size: 60, color: isDark ? Colors.grey[600] : Colors.grey[400]),
          ),
          const SizedBox(height: 20),
          Text('Ma\'lumot topilmadi', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: textColor)),
          const SizedBox(height: 8),
          Text('Hozircha farzandlar ro\'yxati bo\'sh', style: TextStyle(fontSize: 14, color: isDark ? Colors.grey[500] : Colors.grey[600])),
        ],
      ),
    );
  }
}

// ============================================================================
// MAXFIYLIK SIYOSATI EKRANI
// ============================================================================
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgGradient = isDark ? const LinearGradient(colors: [Color(0xFF0B0F19), Color(0xFF111827)], begin: Alignment.topCenter, end: Alignment.bottomCenter) : const LinearGradient(colors: [Color(0xFFF8FAFC), Color(0xFFF1F5F9)], begin: Alignment.topCenter, end: Alignment.bottomCenter);
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: Container(
          decoration: BoxDecoration(gradient: bgGradient),
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverAppBar(
                expandedHeight: 120.0,
                pinned: true,
                backgroundColor: isDark ? const Color(0xFF0B0F19) : const Color(0xFFF8FAFC),
                elevation: 0,
                leading: PremiumBounce(onTap: () => Navigator.pop(context), child: Container(margin: const EdgeInsets.all(8), decoration: BoxDecoration(color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.05), shape: BoxShape.circle), child: Icon(CupertinoIcons.back, color: textColor))),
                flexibleSpace: FlexibleSpaceBar(
                  titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
                  title: Text('Maxfiylik siyosati', style: TextStyle(fontWeight: FontWeight.w900, color: textColor, fontSize: 18)),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : Colors.white,
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.withOpacity(0.1)),
                      boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 20, offset: const Offset(0, 10))],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFF10B981).withOpacity(0.15), shape: BoxShape.circle), child: const Icon(CupertinoIcons.shield_lefthalf_fill, color: Color(0xFF10B981), size: 32)),
                        const SizedBox(height: 24),
                        Text(
                          "Ushbu ilova foydalanuvchilarning shaxsiy ma’lumotlarini hurmat qiladi va himoya qiladi. Biz sizning ismingiz, emailingiz va boshqa ma’lumotlaringizni faqat xizmat sifatini yaxshilash maqsadida ishlatamiz.\n\n"
                              "• Ma’lumotlar uchinchi shaxslarga sotilmaydi yoki tarqatilmaydi.\n\n"
                              "• Ilova xavfsizlikni ta’minlash uchun zamonaviy himoya texnologiyalaridan foydalanadi.\n\n"
                              "• Foydalanuvchi o‘z ma’lumotlarini istalgan vaqtda yangilashi yoki o‘chirishni so‘rashi mumkin.\n\n"
                              "Ilovadan foydalanish orqali siz ushbu siyosatga rozilik bildirasiz.",
                          style: TextStyle(fontSize: 15, color: isDark ? Colors.grey[300] : Colors.grey[700], height: 1.8, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 40)),
            ],
          ),
        ),
      ),
    );
  }
}

class PremiumBounce extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  const PremiumBounce({super.key, required this.child, required this.onTap});

  @override
  State<PremiumBounce> createState() => _PremiumBounceState();
}

class _PremiumBounceState extends State<PremiumBounce> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 100));
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.92).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() { _controller.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _controller.forward(),
      onTapUp: (_) => _controller.reverse(),
      onTapCancel: () => _controller.reverse(),
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      child: ScaleTransition(scale: _scaleAnimation, child: widget.child),
    );
  }
}