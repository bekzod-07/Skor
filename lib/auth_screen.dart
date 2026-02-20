import 'dart:convert';
import 'dart:math';
import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'main.dart';

// ============================================================================
// PREMIUM TOAST NOTIFICATION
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
        margin: const EdgeInsets.only(top: 10, left: 16, right: 16),
        content: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B).withOpacity(0.95) : Colors.white.withOpacity(0.98),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withOpacity(0.3), width: 1.5),
            boxShadow: [BoxShadow(color: color.withOpacity(0.2), blurRadius: 20, offset: const Offset(0, 8))],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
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
                          Text(title, style: TextStyle(fontWeight: FontWeight.w900, color: isDark ? Colors.white : Colors.black, fontSize: 15)),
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
// 1. LOGIN EKRANI
// ============================================================================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  final TextEditingController _phoneController = TextEditingController();
  bool _isLoading = false;
  bool _isButtonActive = false;

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _fadeAnimation = CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _slideAnimation = Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero).animate(CurvedAnimation(parent: _fadeController, curve: Curves.easeOutQuart));
    _fadeController.forward();

    // Dastlabki holatni tekshirish (agar xotirada raqam qolgan bo'lsa)
    _isButtonActive = _phoneController.text.replaceAll(' ', '').length == 9;

    _phoneController.addListener(() {
      String text = _phoneController.text.replaceAll(' ', '');
      if (text.length == 9 && !_isButtonActive) {
        setState(() => _isButtonActive = true);
      } else if (text.length < 9 && _isButtonActive) {
        setState(() => _isButtonActive = false);
      }
    });
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<String?> _getBearerToken() async {
    try {
      final response = await http.post(Uri.parse('https://my.skor.uz/api/login'), body: {'email': 'bek_super_root@gmail.com', 'password': 'E!R00t@2004#B'});
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['ok'] == true) return data['token'];
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<bool> _checkUserExists(String phone, String token) async {
    try {
      final response = await http.get(Uri.parse('https://my.skor.uz/api/bot/profile-by-phone?phone=$phone'), headers: {'Authorization': 'Bearer $token'});
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'ok') return ((data['children_count'] ?? 0) > 0 || (data['staff_count'] ?? 0) > 0);
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<bool> _sendSmsOTP(String phone, int code) async {
    String formattedPhone = '%2B998$phone';
    String messageText = "Skor tizimga kirish uchun sms kod: $code";
    String encodedMessage = Uri.encodeQueryComponent(messageText);
    final url = 'https://smsapp.uz/new/services/send.php?key=364e33d47fb02d534c21111f01717d0ee1137b36&number=$formattedPhone&message=$encodedMessage&devices=4124|0&type=sms&prioritize=0';
    try {
      final response = await http.get(Uri.parse(url));
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  void _onLoginPressed() async {
    String rawPhone = _phoneController.text.replaceAll(' ', '');
    if (rawPhone.length != 9) return;

    setState(() => _isLoading = true);

    String? token = await _getBearerToken();
    if (token == null) {
      setState(() => _isLoading = false);
      PremiumToast.show(context, 'Xatolik', 'Serverga ulanishda muammo yuz berdi.', ToastType.error);
      return;
    }

    bool exists = await _checkUserExists(rawPhone, token);
    if (!exists) {
      setState(() => _isLoading = false);
      PremiumToast.show(context, 'Topilmadi', 'Ushbu raqam tizimda ro\'yxatdan o\'tmagan.', ToastType.error);
      return;
    }

    int generatedCode = Random().nextInt(90000) + 10000;
    bool smsSuccess = await _sendSmsOTP(rawPhone, generatedCode);

    setState(() => _isLoading = false);

    if (smsSuccess) {
      if (mounted) {
        Navigator.push(context, CupertinoPageRoute(builder: (context) => VerificationScreen(phone: rawPhone, actualCode: generatedCode.toString())));
      }
    } else {
      PremiumToast.show(context, 'SMS yuborilmadi', 'Kodni yuborishda xatolik. Qaytadan urinib ko\'ring.', ToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0B0F19) : const Color(0xFFF8FAFC),
        body: Stack(
          children: [
            Positioned(top: -50, right: -50, child: ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 100, sigmaY: 100), child: Container(width: 250, height: 250, decoration: BoxDecoration(color: const Color(0xFF6366F1).withOpacity(isDark ? 0.3 : 0.15), shape: BoxShape.circle)))),
            Positioned(bottom: -100, left: -50, child: ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 100, sigmaY: 100), child: Container(width: 300, height: 300, decoration: BoxDecoration(color: const Color(0xFF3B82F6).withOpacity(isDark ? 0.2 : 0.1), shape: BoxShape.circle)))),

            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0),
                  physics: const BouncingScrollPhysics(),
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: SlideTransition(
                      position: _slideAnimation,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                              shape: BoxShape.circle,
                              boxShadow: [BoxShadow(color: const Color(0xFF6366F1).withOpacity(0.4), blurRadius: 30, offset: const Offset(0, 10))],
                            ),
                            child: const Icon(CupertinoIcons.lock_shield_fill, size: 60, color: Colors.white),
                          ),
                          const SizedBox(height: 40),

                          Text('Xush kelibsiz', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: isDark ? Colors.white : const Color(0xFF0F172A), letterSpacing: -1)),
                          const SizedBox(height: 12),
                          Text('Tizimga kirish uchun telefon raqamingizni kiriting', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: isDark ? Colors.grey[400] : Colors.grey[600], height: 1.5)),
                          const SizedBox(height: 40),

                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1E293B).withOpacity(0.7) : Colors.white,
                              borderRadius: BorderRadius.circular(32),
                              border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade200, width: 1.5),
                              boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 30, offset: const Offset(0, 15))],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Telefon raqam', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: isDark ? Colors.grey[400] : Colors.grey[700])),
                                const SizedBox(height: 12),
                                Container(
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.transparent),
                                  ),
                                  child: Row(
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 16),
                                        child: Row(
                                          children: [
                                            Image.network('https://flagcdn.com/w40/uz.png', width: 24, errorBuilder: (c, e, s) => const Icon(Icons.flag, size: 24)),
                                            const SizedBox(width: 8),
                                            Text('+998', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: isDark ? Colors.white : Colors.black)),
                                            const SizedBox(width: 8),
                                            Container(width: 2, height: 24, color: Colors.grey.withOpacity(0.3)),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        child: TextField(
                                          controller: _phoneController,
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(9)],
                                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: isDark ? Colors.white : Colors.black, letterSpacing: 2),
                                          decoration: InputDecoration(
                                            hintText: '901234567',
                                            hintStyle: TextStyle(color: Colors.grey.withOpacity(0.5), letterSpacing: 2),
                                            border: InputBorder.none,
                                            contentPadding: const EdgeInsets.symmetric(vertical: 20),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 24),

                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 300),
                                  width: double.infinity,
                                  height: 60,
                                  decoration: BoxDecoration(
                                    gradient: _isButtonActive
                                        ? const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)])
                                        : LinearGradient(colors: [Color(0xFFD1D5DB), Color(0xFFE2E8F0)]), // Light modeda chiroyliroq kulrang
                                    borderRadius: BorderRadius.circular(20),
                                    boxShadow: _isButtonActive ? [BoxShadow(color: const Color(0xFF6366F1).withOpacity(0.4), blurRadius: 20, offset: const Offset(0, 8))] : [],
                                  ),
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      onTap: _isButtonActive && !_isLoading ? _onLoginPressed : null,
                                      borderRadius: BorderRadius.circular(20),
                                      child: Center(
                                        child: _isLoading
                                            ? const CupertinoActivityIndicator(color: Colors.white)
                                            : Text('Kod olish', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _isButtonActive ? Colors.white : (isDark ? Colors.grey[600] : Colors.grey[500]))),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// 2. VERIFIKATSIYA (OTP) EKRANI (MUAMMOLAR HAL ETILGAN)
// ============================================================================
class VerificationScreen extends StatefulWidget {
  final String phone;
  final String actualCode;

  const VerificationScreen({super.key, required this.phone, required this.actualCode});

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  final TextEditingController _otpController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  bool _isError = false;
  bool _isLoading = false;

  int _start = 60;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();

    // Klaviaturani ishonchli va doimiy chiqaruvchi funksiya
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        FocusScope.of(context).requestFocus(_focusNode);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otpController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _startTimer() {
    setState(() => _start = 60);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_start == 0) {
        setState(() => timer.cancel());
      } else {
        setState(() => _start--);
      }
    });
  }

  void _resendCode() async {
    setState(() => _isLoading = true);
    int newCode = Random().nextInt(90000) + 10000;
    String formattedPhone = '%2B998${widget.phone}';
    String messageText = "Skor tizimga kirish uchun sms kod: $newCode";
    String encodedMessage = Uri.encodeQueryComponent(messageText);
    final url = 'https://smsapp.uz/new/services/send.php?key=364e33d47fb02d534c21111f01717d0ee1137b36&number=$formattedPhone&message=$encodedMessage&devices=4124|0&type=sms&prioritize=0';

    try {
      final response = await http.get(Uri.parse(url));
      setState(() => _isLoading = false);
      if (response.statusCode == 200) {
        _startTimer();
        PremiumToast.show(context, 'Yuborildi', 'Yangi kod SMS orqali yuborildi', ToastType.success);
        // Qayta yuborilganda ham klaviatura chiqishi uchun
        FocusScope.of(context).requestFocus(_focusNode);
      } else {
        PremiumToast.show(context, 'Xatolik', 'Kodni yuborish imkoni bo\'lmadi', ToastType.error);
      }
    } catch (e) {
      setState(() => _isLoading = false);
      PremiumToast.show(context, 'Xatolik', 'Internet bilan aloqa yo\'q', ToastType.error);
    }
  }

  void _verifyCode() async {
    if (_otpController.text == widget.actualCode) {
      FocusScope.of(context).unfocus();
      Navigator.pushReplacement(context, CupertinoPageRoute(builder: (context) => TermsScreen(phone: widget.phone)));
    } else {
      setState(() {
        _isError = true;
        _otpController.clear();
      });
      PremiumToast.show(context, 'Xatolik', 'Noto\'g\'ri kod kiritildi!', ToastType.error);
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) setState(() => _isError = false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // TEPADAGI SOAT VA ZARYADKA RANGINI TO'G'RILAYDI
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0B0F19) : const Color(0xFFF8FAFC),
        appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, leading: IconButton(icon: Icon(CupertinoIcons.back, color: textColor), onPressed: () => Navigator.pop(context))),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 20),
                Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: const Color(0xFF10B981).withOpacity(0.1), shape: BoxShape.circle), child: const Icon(CupertinoIcons.chat_bubble_text_fill, color: Color(0xFF10B981), size: 36)),
                const SizedBox(height: 32),
                Text('Kodni tasdiqlash', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: textColor, letterSpacing: -1)),
                const SizedBox(height: 12),
                RichText(
                  text: TextSpan(
                    style: TextStyle(fontSize: 16, color: isDark ? Colors.grey[400] : Colors.grey[600], height: 1.5),
                    children: [
                      const TextSpan(text: 'Biz '),
                      TextSpan(text: '+998 ${widget.phone}', style: TextStyle(fontWeight: FontWeight.bold, color: textColor)),
                      const TextSpan(text: ' raqamiga 5 xonali kod yubordik.'),
                    ],
                  ),
                ),
                const SizedBox(height: 40),

                // ===============================================
                // KLAVIATURA YO'QOLISHI VA LIGHT MODE BORDER MUAMMOSI YECHILDI
                // ===============================================
                GestureDetector(
                  onTap: () {
                    // Qutichalarning istalgan joyiga bosilganda klaviatura qayta chiqadi
                    FocusScope.of(context).unfocus();
                    Future.delayed(const Duration(milliseconds: 50), () {
                      if (mounted) FocusScope.of(context).requestFocus(_focusNode);
                    });
                  },
                  behavior: HitTestBehavior.opaque, // Butun qatorni bosiladigan qiladi
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Stack(
                      children: [
                        Opacity(
                          opacity: 0.0,
                          child: TextField(
                            controller: _otpController,
                            focusNode: _focusNode,
                            keyboardType: TextInputType.number,
                            autofocus: true, // Avtomat ochilish
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            maxLength: 5,
                            onChanged: (value) {
                              setState(() {});
                              if (value.length == 5) _verifyCode();
                            },
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: List.generate(5, (index) => _buildOTPBox(index, isDark)),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 40),

                // TAYMER
                Center(
                  child: _start > 0
                      ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(CupertinoIcons.time, size: 18, color: isDark ? Colors.grey[400] : Colors.grey[600]),
                      const SizedBox(width: 8),
                      Text('00:${_start.toString().padLeft(2, '0')}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: isDark ? Colors.grey[300] : Colors.grey[800])),
                    ],
                  )
                      : TextButton(
                    onPressed: _isLoading ? null : _resendCode,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      backgroundColor: const Color(0xFF6366F1).withOpacity(0.1),
                    ),
                    child: _isLoading
                        ? const CupertinoActivityIndicator()
                        : const Text('Kodni qayta yuborish', style: TextStyle(color: Color(0xFF6366F1), fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOTPBox(int index, bool isDark) {
    String text = _otpController.text.length > index ? _otpController.text[index] : "";
    bool isActive = _otpController.text.length == index && _focusNode.hasFocus;
    bool isFilled = text.isNotEmpty;

    Color borderColor = Colors.transparent;
    if (_isError) borderColor = const Color(0xFFEF4444);
    else if (isActive) borderColor = const Color(0xFF6366F1);
    else if (isFilled) borderColor = const Color(0xFF10B981).withOpacity(0.5);
    else borderColor = isDark ? Colors.white.withOpacity(0.1) : Colors.grey.shade300; // LIGHT MODE UCHUN YAXSHILANGAN KONTRAST

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 60, height: 70,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: isActive ? 2 : 1.5),
        // Oq rejimda qutichalar aniq ko'rinishi uchun yengil soya qo'shildi
        boxShadow: isActive
            ? [BoxShadow(color: const Color(0xFF6366F1).withOpacity(0.3), blurRadius: 15, spreadRadius: 2)]
            : (isDark ? [] : [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4))]),
      ),
      child: Center(
        child: Text(text, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: _isError ? const Color(0xFFEF4444) : (isDark ? Colors.white : Colors.black))),
      ),
    );
  }
}

// ============================================================================
// 3. OFERTA (FOYDALANISH SHARTLARI) EKRANI
// ============================================================================
class TermsScreen extends StatefulWidget {
  final String phone;
  const TermsScreen({super.key, required this.phone});

  @override
  State<TermsScreen> createState() => _TermsScreenState();
}

class _TermsScreenState extends State<TermsScreen> {
  bool isAgreed = false;

  void _acceptTerms() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isLoggedIn', true);
    await prefs.setString('phone', widget.phone);

    if (!mounted) return;
    PremiumToast.show(context, 'Muvaffaqiyatli', 'Tizimga kirdingiz', ToastType.success);

    Navigator.pushAndRemoveUntil(context, CupertinoPageRoute(builder: (context) => const MainDashboardScreen()), (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0B0F19) : const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(icon: Icon(CupertinoIcons.back, color: textColor), onPressed: () => Navigator.pushReplacement(context, CupertinoPageRoute(builder: (context) => const LoginScreen()))),
          title: Text('Oferta', style: TextStyle(fontWeight: FontWeight.w900, color: textColor)),
          centerTitle: true,
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  physics: const BouncingScrollPhysics(),
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : Colors.white,
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade200),
                      boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 20, offset: const Offset(0, 10))],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFF3B82F6).withOpacity(0.15), shape: BoxShape.circle), child: const Icon(CupertinoIcons.doc_text_fill, color: Color(0xFF3B82F6), size: 32)),
                        const SizedBox(height: 24),
                        Text("Foydalanish shartlari", style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: textColor)),
                        const SizedBox(height: 16),
                        Text(
                          "Ushbu ilova foydalanuvchilarning shaxsiy ma’lumotlarini hurmat qiladi va himoya qiladi. Biz sizning ismingiz, emailingiz va boshqa ma’lumotlaringizni faqat xizmat sifatini yaxshilash maqsadida ishlatamiz.\n\n"
                              "• Ma’lumotlar uchinchi shaxslarga sotilmaydi yoki ruxsatsiz tarqatilmaydi.\n\n"
                              "• Ilova xavfsizlikni ta’minlash uchun zamonaviy himoya texnologiyalaridan foydalanadi.\n\n"
                              "• Foydalanuvchi o‘z ma’lumotlarini istalgan vaqtda yangilashi yoki o‘chirishni so‘rashi mumkin.\n\n"
                              "Ilovadan foydalanish orqali siz ushbu siyosatga to'liq rozilik bildirasiz.",
                          style: TextStyle(fontSize: 15, color: isDark ? Colors.grey[400] : Colors.grey[700], height: 1.8, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // BOTTOM ACTION BAR
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, -5))],
                ),
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: () => setState(() => isAgreed = !isAgreed),
                      child: Row(
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 24, height: 24,
                            decoration: BoxDecoration(
                              color: isAgreed ? const Color(0xFF10B981) : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: isAgreed ? Colors.transparent : Colors.grey.withOpacity(0.5), width: 2),
                            ),
                            child: isAgreed ? const Icon(Icons.check, color: Colors.white, size: 16) : null,
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: Text("Men barcha shartlarga roziman", style: TextStyle(fontWeight: FontWeight.w600, color: textColor))),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: double.infinity,
                      height: 60,
                      decoration: BoxDecoration(
                        gradient: isAgreed
                            ? const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)])
                            : LinearGradient(colors: [Colors.grey.withOpacity(0.2), Colors.grey.withOpacity(0.2)]),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: isAgreed ? [BoxShadow(color: const Color(0xFF6366F1).withOpacity(0.4), blurRadius: 20, offset: const Offset(0, 8))] : [],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: isAgreed ? _acceptTerms : null,
                          borderRadius: BorderRadius.circular(20),
                          child: Center(
                            child: Text('Tasdiqlash', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: isAgreed ? Colors.white : Colors.grey)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}