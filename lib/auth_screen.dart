import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'main.dart';

/// ============================================================================
/// ESKIZ SMS SERVICE (LOGIN + REFRESH + SEND) + DEBUG + ANIQ ERRORLAR
/// ============================================================================
class EskizSmsService {
  static const String _base = 'https://notify.eskiz.uz/api';

  final String email;
  final String password;
  final String from;

  String? _token;

  EskizSmsService({
    required this.email,
    required this.password,
    required this.from,
  });

  bool get _isConfigValid =>
      email.trim().isNotEmpty && password.isNotEmpty && from.trim().isNotEmpty;

  Future<_ApiResult<String>> _loginAndGetToken() async {
    if (email.trim().isEmpty || password.isEmpty) {
      return _ApiResult.fail('Eskiz email/parol to‘ldirilmagan.');
    }

    try {
      final uri = Uri.parse('$_base/auth/login');

      final req = http.MultipartRequest('POST', uri)
        ..fields['email'] = email.trim()
        ..fields['password'] = password.trim();

      final streamed = await req.send();
      final body = await streamed.stream.bytesToString();

      debugPrint('ESKIZ LOGIN -> status=${streamed.statusCode}');
      debugPrint('ESKIZ LOGIN -> body=$body');

      if (streamed.statusCode == 401) {
        return _ApiResult.fail('Eskiz: Email yoki parol noto‘g‘ri (401).');
      }
      if (streamed.statusCode != 200) {
        return _ApiResult.fail(
            'Eskiz login xatoligi: ${streamed.statusCode} body=$body');
      }

      final jsonBody = json.decode(body);

      String? token;
      if (jsonBody is Map<String, dynamic>) {
        final data = jsonBody['data'];
        if (data is Map<String, dynamic>) token = data['token']?.toString();
        token ??= jsonBody['token']?.toString();
      }

      if (token == null || token.isEmpty) {
        return _ApiResult.fail(
            'Eskiz token topilmadi (response parse muammo). body=$body');
      }

      _token = token;
      return _ApiResult.ok(token);
    } catch (e) {
      debugPrint('ESKIZ LOGIN EXCEPTION: $e');
      return _ApiResult.fail('Internet yoki Eskiz server bilan muammo: $e');
    }
  }

  Future<_ApiResult<String>> _refreshToken() async {
    if (_token == null) {
      return _ApiResult.fail('Token yo‘q (refresh qilish mumkin emas).');
    }

    try {
      final uri = Uri.parse('$_base/auth/refresh');
      final res = await http.patch(uri, headers: {
        'Authorization': 'Bearer $_token',
      });

      debugPrint('ESKIZ REFRESH -> status=${res.statusCode}');
      debugPrint('ESKIZ REFRESH -> body=${res.body}');

      if (res.statusCode != 200) {
        return _ApiResult.fail(
            'Eskiz refresh xatoligi: ${res.statusCode} body=${res.body}');
      }

      final jsonBody = json.decode(res.body);

      String? token;
      if (jsonBody is Map<String, dynamic>) {
        final data = jsonBody['data'];
        if (data is Map<String, dynamic>) token = data['token']?.toString();
        token ??= jsonBody['token']?.toString();
      }

      if (token == null || token.isEmpty) {
        return _ApiResult.fail('Refresh token parse xatolik. body=${res.body}');
      }

      _token = token;
      return _ApiResult.ok(token);
    } catch (e) {
      debugPrint('ESKIZ REFRESH EXCEPTION: $e');
      return _ApiResult.fail('Refresh exception: $e');
    }
  }

  Future<_ApiResult<String>> _ensureToken() async {
    if (_token != null) return _ApiResult.ok(_token!);
    return _loginAndGetToken();
  }

  /// SMS yuboradi. Xato bo‘lsa result.message ichida aniq sabab.
  Future<_ApiResult<void>> sendSms({
    required String phone9digits,
    required String message,
    String? callbackUrl,
  }) async {
    if (!_isConfigValid) {
      return _ApiResult.fail(
          'Eskiz sozlamalari to‘liq emas: email/parol/from tekshiring.');
    }
    if (phone9digits.length != 9) {
      return _ApiResult.fail(
          'Telefon raqam 9 ta raqam bo‘lishi kerak. (masalan: 901234567)');
    }

    final tokenRes = await _ensureToken();
    if (!tokenRes.ok) return _ApiResult.fail(tokenRes.message);

    Future<_ApiResult<void>> _doSend(String bearer) async {
      try {
        final uri = Uri.parse('$_base/message/sms/send');

        final req = http.MultipartRequest('POST', uri)
          ..headers['Authorization'] = 'Bearer $bearer'
          ..fields['mobile_phone'] = '998$phone9digits'
          ..fields['message'] = message
          ..fields['from'] = from.trim();

        if (callbackUrl != null && callbackUrl.trim().isNotEmpty) {
          req.fields['callback_url'] = callbackUrl.trim();
        }

        debugPrint('ESKIZ SEND -> $uri');
        debugPrint('ESKIZ FIELDS -> mobile_phone=998$phone9digits, from=$from');
        debugPrint('ESKIZ MESSAGE -> ${message.replaceAll('\n', ' ')}');

        final streamed = await req.send();
        final body = await streamed.stream.bytesToString();

        debugPrint('ESKIZ SEND RESP -> status=${streamed.statusCode}');
        debugPrint('ESKIZ SEND RESP -> body=$body');

        if (streamed.statusCode == 200) return _ApiResult.ok(null);

        if (streamed.statusCode == 401) {
          return _ApiResult.fail('Eskiz send: token eskirgan yoki noto‘g‘ri (401).');
        }

        return _ApiResult.fail(
            'Eskiz send xatoligi: ${streamed.statusCode} body=$body');
      } catch (e) {
        debugPrint('ESKIZ SEND EXCEPTION: $e');
        return _ApiResult.fail('Eskiz send exception: $e');
      }
    }

    // 1) send
    final r1 = await _doSend(tokenRes.data!);
    if (r1.ok) return r1;

    // 2) 401 bo‘lsa refresh + retry
    if (r1.message.contains('(401)') || r1.message.contains('401')) {
      final refreshRes = await _refreshToken();
      if (refreshRes.ok) {
        final r2 = await _doSend(refreshRes.data!);
        if (r2.ok) return r2;
        return r2;
      }
      return _ApiResult.fail(refreshRes.message);
    }

    return r1;
  }
}

class _ApiResult<T> {
  final bool ok;
  final T? data;
  final String message;
  const _ApiResult._(this.ok, this.data, this.message);
  factory _ApiResult.ok(T? data) => _ApiResult._(true, data, '');
  factory _ApiResult.fail(String message) => _ApiResult._(false, null, message);
}

String buildSkorOtpMessage(String code) {
  return 'SKOR Face id tizimidagi akkauntingizga kirish uchun tasdiqlash kodi: $code\n'
      'Xavfsizlik maqsadida kodni hech kimga bermang.';
}

/// ============================================================================
/// PREMIUM TOAST NOTIFICATION
/// ============================================================================
enum ToastType { success, error, warning, info }

class PremiumToast {
  static void show(
      BuildContext context, String title, String message, ToastType type) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Color color;
    IconData icon;

    switch (type) {
      case ToastType.success:
        color = const Color(0xFF10B981);
        icon = CupertinoIcons.checkmark_seal_fill;
        break;
      case ToastType.error:
        color = const Color(0xFFEF4444);
        icon = CupertinoIcons.exclamationmark_triangle_fill;
        break;
      case ToastType.warning:
        color = const Color(0xFFF59E0B);
        icon = CupertinoIcons.exclamationmark_circle_fill;
        break;
      case ToastType.info:
        color = const Color(0xFF3B82F6);
        icon = CupertinoIcons.info_circle_fill;
        break;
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
            color: isDark
                ? const Color(0xFF1E293B).withOpacity(0.95)
                : Colors.white.withOpacity(0.98),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withOpacity(0.3), width: 1.5),
            boxShadow: [
              BoxShadow(
                  color: color.withOpacity(0.2),
                  blurRadius: 20,
                  offset: const Offset(0, 8))
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                          color: color.withOpacity(0.15),
                          shape: BoxShape.circle),
                      child: Icon(icon, color: color, size: 24),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(title,
                              style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: isDark ? Colors.white : Colors.black,
                                  fontSize: 15)),
                          const SizedBox(height: 2),
                          Text(message,
                              style: TextStyle(
                                  color: isDark
                                      ? Colors.grey[400]
                                      : Colors.grey[600],
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500)),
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

/// ============================================================================
/// 1) LOGIN SCREEN (CHIROYLI UI) — LOGIKA O'ZGARMAGAN
/// ============================================================================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _phoneController = TextEditingController();
  bool _isLoading = false;
  bool _isButtonActive = false;

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  // ✅ Eskiz config (PASSWORDNI BU YERGA O'ZINGIZ QO'YASIZ)
  static const String _eskizEmail = 'asliddinayxanov2@gmail.com';
  static const String _eskizPassword = '9CwnOHjeIFVn9rk7lUkSndDRZKjEi70IeSxwuq79';
  static const String _eskizFrom = '4546';

  late final EskizSmsService _eskiz;

  @override
  void initState() {
    super.initState();
    _eskiz =
        EskizSmsService(email: _eskizEmail, password: _eskizPassword, from: _eskizFrom);

    _fadeController =
        AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _fadeAnimation = CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _slideAnimation = Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero)
        .animate(CurvedAnimation(parent: _fadeController, curve: Curves.easeOutQuart));
    _fadeController.forward();

    _isButtonActive = _phoneController.text.replaceAll(' ', '').length == 9;
    _phoneController.addListener(() {
      final text = _phoneController.text.replaceAll(' ', '');
      if (text.length == 9 && !_isButtonActive) setState(() => _isButtonActive = true);
      if (text.length < 9 && _isButtonActive) setState(() => _isButtonActive = false);
    });
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  // ✅ Backend login (bu yerga o'zingizning login/parolingizni qo'ying)
  Future<String?> _getBearerToken() async {
    try {
      final response = await http.post(
        Uri.parse('https://my.skor.uz/api/login'),
        body: {
          'email': 'bek_super_root@gmail.com',
          'password': 'E!R00t@2004#B',
        },
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['ok'] == true) return data['token'];
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<bool> _checkUserExists(String phone, String token) async {
    try {
      final response = await http.get(
        Uri.parse('https://my.skor.uz/api/bot/profile-by-phone?phone=$phone'),
        headers: {'Authorization': 'Bearer $token'},
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'ok') {
          return ((data['children_count'] ?? 0) > 0 || (data['staff_count'] ?? 0) > 0);
        }
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<_ApiResult<String>> _sendOtp(String phone9digits) async {
    final otp = (Random().nextInt(90000) + 10000).toString();
    final message = buildSkorOtpMessage(otp);

    final res = await _eskiz.sendSms(phone9digits: phone9digits, message: message);
    if (!res.ok) return _ApiResult.fail(res.message);

    return _ApiResult.ok(otp);
  }

  void _onLoginPressed() async {
    final rawPhone = _phoneController.text.replaceAll(' ', '');
    if (rawPhone.length != 9) return;

    setState(() => _isLoading = true);

    final token = await _getBearerToken();
    if (token == null) {
      setState(() => _isLoading = false);
      PremiumToast.show(context, 'Xatolik', 'Serverga ulanishda muammo yuz berdi.', ToastType.error);
      return;
    }

    final exists = await _checkUserExists(rawPhone, token);
    if (!exists) {
      setState(() => _isLoading = false);
      PremiumToast.show(context, 'Topilmadi', 'Ushbu raqam tizimda ro\'yxatdan o\'tmagan.', ToastType.error);
      return;
    }

    final sendRes = await _sendOtp(rawPhone);
    setState(() => _isLoading = false);

    if (!sendRes.ok) {
      PremiumToast.show(context, 'SMS yuborilmadi', sendRes.message, ToastType.error);
      return;
    }

    if (!mounted) return;
    Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (context) => VerificationScreen(
          phone: rawPhone,
          actualCode: sendRes.data!,
          eskizEmail: _eskizEmail,
          eskizPassword: _eskizPassword,
          eskizFrom: _eskizFrom,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bgTop = isDark ? const Color(0xFF070A12) : const Color(0xFFF7FAFF);
    final bgBottom = isDark ? const Color(0xFF0B1220) : const Color(0xFFEEF2FF);

    final cardColor =
    isDark ? const Color(0xFF0F172A).withOpacity(0.72) : Colors.white.withOpacity(0.92);
    final borderColor = isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.06);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: bgTop,
        body: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [bgTop, bgBottom],
                  ),
                ),
              ),
            ),
            Positioned(
              top: -120,
              right: -80,
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: (isDark ? const Color(0xFF3B82F6) : const Color(0xFF6366F1)).withOpacity(0.18),
                ),
              ),
            ),
            Positioned(
              bottom: -140,
              left: -100,
              child: Container(
                width: 320,
                height: 320,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: (isDark ? const Color(0xFF10B981) : const Color(0xFF22C55E)).withOpacity(0.14),
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: SlideTransition(
                      position: _slideAnimation,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Container(
                                  width: 46,
                                  height: 46,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        (isDark ? const Color(0xFF60A5FA) : const Color(0xFF6366F1)).withOpacity(0.95),
                                        (isDark ? const Color(0xFF34D399) : const Color(0xFF22C55E)).withOpacity(0.95),
                                      ],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: (isDark ? const Color(0xFF60A5FA) : const Color(0xFF6366F1))
                                            .withOpacity(0.22),
                                        blurRadius: 18,
                                        offset: const Offset(0, 10),
                                      )
                                    ],
                                  ),
                                  child: const Icon(CupertinoIcons.lock_shield_fill, color: Colors.white, size: 22),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Xush kelibsiz',
                                        style: TextStyle(
                                          fontSize: 30,
                                          height: 1.1,
                                          fontWeight: FontWeight.w900,
                                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Telefon raqamingiz orqali tezkor kirish',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: isDark ? Colors.white.withOpacity(0.65) : Colors.black.withOpacity(0.55),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Container(
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: cardColor,
                                borderRadius: BorderRadius.circular(26),
                                border: Border.all(color: borderColor, width: 1.2),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(isDark ? 0.35 : 0.08),
                                    blurRadius: 26,
                                    offset: const Offset(0, 16),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Telefon raqam',
                                    style: TextStyle(
                                      fontSize: 12,
                                      letterSpacing: 0.2,
                                      fontWeight: FontWeight.w800,
                                      color: isDark ? Colors.white.withOpacity(0.75) : Colors.black.withOpacity(0.6),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Container(
                                    height: 56,
                                    padding: const EdgeInsets.symmetric(horizontal: 14),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(18),
                                      color: isDark ? const Color(0xFF0B1220).withOpacity(0.85) : const Color(0xFFF1F5F9),
                                      border: Border.all(color: borderColor),
                                    ),
                                    child: Row(
                                      children: [
                                        Text(
                                          '+998',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w900,
                                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Container(width: 1, height: 22, color: borderColor),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: TextField(
                                            controller: _phoneController,
                                            keyboardType: TextInputType.number,
                                            inputFormatters: [
                                              FilteringTextInputFormatter.digitsOnly,
                                              LengthLimitingTextInputFormatter(9),
                                            ],
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                                            ),
                                            decoration: InputDecoration(
                                              border: InputBorder.none,
                                              hintText: '901234567',
                                              hintStyle: TextStyle(
                                                color: isDark ? Colors.white.withOpacity(0.35) : Colors.black.withOpacity(0.35),
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Row(
                                    children: [
                                      Icon(
                                        CupertinoIcons.info_circle_fill,
                                        size: 16,
                                        color: (isDark ? const Color(0xFF60A5FA) : const Color(0xFF6366F1)).withOpacity(0.9),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Kirish uchun SMS orqali tasdiqlash kodi yuboramiz.',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: isDark ? Colors.white.withOpacity(0.6) : Colors.black.withOpacity(0.55),
                                          ),
                                        ),
                                      )
                                    ],
                                  ),
                                  const SizedBox(height: 18),
                                  SizedBox(
                                    width: double.infinity,
                                    height: 54,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(18),
                                        gradient: LinearGradient(
                                          begin: Alignment.centerLeft,
                                          end: Alignment.centerRight,
                                          colors: [
                                            (isDark ? const Color(0xFF60A5FA) : const Color(0xFF6366F1))
                                                .withOpacity(_isButtonActive ? 0.98 : 0.45),
                                            (isDark ? const Color(0xFF34D399) : const Color(0xFF22C55E))
                                                .withOpacity(_isButtonActive ? 0.98 : 0.45),
                                          ],
                                        ),
                                        boxShadow: _isButtonActive
                                            ? [
                                          BoxShadow(
                                            color: (isDark ? const Color(0xFF60A5FA) : const Color(0xFF6366F1)).withOpacity(0.22),
                                            blurRadius: 22,
                                            offset: const Offset(0, 14),
                                          )
                                        ]
                                            : [],
                                      ),
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.transparent,
                                          shadowColor: Colors.transparent,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                                        ),
                                        onPressed: _isButtonActive && !_isLoading ? _onLoginPressed : null,
                                        child: _isLoading
                                            ? const CupertinoActivityIndicator()
                                            : const Text(
                                          'Kod olish',
                                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Davom etish orqali siz oferta shartlariga rozilik bildirasiz.',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isDark ? Colors.white.withOpacity(0.45) : Colors.black.withOpacity(0.45),
                              ),
                            ),
                          ],
                        ),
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

/// ============================================================================
/// 2) VERIFICATION SCREEN (CHIROYLI UI) — LOGIKA O'ZGARMAGAN
/// ============================================================================
class VerificationScreen extends StatefulWidget {
  final String phone;
  final String actualCode;
  final String eskizEmail;
  final String eskizPassword;
  final String eskizFrom;

  const VerificationScreen({
    super.key,
    required this.phone,
    required this.actualCode,
    required this.eskizEmail,
    required this.eskizPassword,
    required this.eskizFrom,
  });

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

  late String _actualCode;
  late final EskizSmsService _eskiz;

  @override
  void initState() {
    super.initState();
    _actualCode = widget.actualCode;
    _eskiz = EskizSmsService(
      email: widget.eskizEmail,
      password: widget.eskizPassword,
      from: widget.eskizFrom,
    );
    _startTimer();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) FocusScope.of(context).requestFocus(_focusNode);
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
      if (_start == 0) timer.cancel();
      setState(() => _start = max(0, _start - 1));
    });
  }

  Future<void> _resendCode() async {
    setState(() => _isLoading = true);

    final newCode = (Random().nextInt(90000) + 10000).toString();
    final res = await _eskiz.sendSms(
      phone9digits: widget.phone,
      message: buildSkorOtpMessage(newCode),
    );

    setState(() => _isLoading = false);

    if (res.ok) {
      setState(() => _actualCode = newCode);
      _startTimer();
      PremiumToast.show(context, 'Yuborildi', 'Yangi kod SMS orqali yuborildi', ToastType.success);
      FocusScope.of(context).requestFocus(_focusNode);
    } else {
      PremiumToast.show(context, 'Xatolik', res.message, ToastType.error);
    }
  }

  void _verifyCode() {
    if (_otpController.text == _actualCode) {
      FocusScope.of(context).unfocus();
      Navigator.pushReplacement(
        context,
        CupertinoPageRoute(builder: (context) => TermsScreen(phone: widget.phone)),
      );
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

    final bgTop = isDark ? const Color(0xFF070A12) : const Color(0xFFF7FAFF);
    final bgBottom = isDark ? const Color(0xFF0B1220) : const Color(0xFFEEF2FF);

    final cardColor =
    isDark ? const Color(0xFF0F172A).withOpacity(0.72) : Colors.white.withOpacity(0.92);
    final borderColor = isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.06);

    return Scaffold(
      backgroundColor: bgTop,
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [bgTop, bgBottom],
                ),
              ),
            ),
          ),
          Positioned(
            top: -120,
            left: -90,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: (isDark ? const Color(0xFF60A5FA) : const Color(0xFF6366F1)).withOpacity(0.16),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(CupertinoIcons.back),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Tasdiqlash',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: borderColor, width: 1.2),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(isDark ? 0.35 : 0.08),
                          blurRadius: 26,
                          offset: const Offset(0, 16),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '+998 ${widget.phone}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'SMS orqali yuborilgan 5 xonali kodni kiriting.',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white.withOpacity(0.6) : Colors.black.withOpacity(0.55),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          height: 60,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            color: isDark ? const Color(0xFF0B1220).withOpacity(0.85) : const Color(0xFFF1F5F9),
                            border: Border.all(
                              color: _isError
                                  ? const Color(0xFFEF4444).withOpacity(0.8)
                                  : borderColor,
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                CupertinoIcons.number_circle_fill,
                                size: 20,
                                color: _isError
                                    ? const Color(0xFFEF4444)
                                    : (isDark ? const Color(0xFF60A5FA) : const Color(0xFF6366F1)),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _otpController,
                                  focusNode: _focusNode,
                                  keyboardType: TextInputType.number,
                                  maxLength: 5,
                                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 6,
                                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                                  ),
                                  decoration: InputDecoration(
                                    counterText: '',
                                    border: InputBorder.none,
                                    hintText: '• • • • •',
                                    hintStyle: TextStyle(
                                      letterSpacing: 6,
                                      color: isDark ? Colors.white.withOpacity(0.25) : Colors.black.withOpacity(0.25),
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  onChanged: (v) {
                                    if (v.length == 5) _verifyCode();
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                color: (isDark ? Colors.white : Colors.black).withOpacity(0.05),
                                border: Border.all(color: borderColor),
                              ),
                              child: Row(
                                children: [
                                  Icon(CupertinoIcons.timer, size: 16, color: isDark ? Colors.white70 : Colors.black54),
                                  const SizedBox(width: 6),
                                  Text(
                                    _start > 0 ? '00:${_start.toString().padLeft(2, '0')}' : 'Vaqt tugadi',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: isDark ? Colors.white70 : Colors.black54,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            _start > 0
                                ? const SizedBox()
                                : TextButton(
                              onPressed: _isLoading ? null : _resendCode,
                              child: _isLoading
                                  ? const CupertinoActivityIndicator()
                                  : const Text('Kodni qayta yuborish',
                                  style: TextStyle(fontWeight: FontWeight.w900)),
                            ),
                          ],
                        ),
                        if (_isError) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Kod noto‘g‘ri. Qaytadan kiriting.',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFFEF4444).withOpacity(0.95),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ============================================================================
/// 3) TERMS SCREEN (CHIROYLI OFERTA) — LOGIKA O'ZGARMAGAN
/// ============================================================================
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

    Navigator.pushAndRemoveUntil(
      context,
      CupertinoPageRoute(builder: (context) => const MainDashboardScreen()),
          (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bgTop = isDark ? const Color(0xFF070A12) : const Color(0xFFF7FAFF);
    final bgBottom = isDark ? const Color(0xFF0B1220) : const Color(0xFFEEF2FF);

    final cardColor =
    isDark ? const Color(0xFF0F172A).withOpacity(0.72) : Colors.white.withOpacity(0.92);
    final borderColor = isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.06);

    Widget section(String title, String body, IconData icon) {
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: (isDark ? Colors.white : Colors.black).withOpacity(0.04),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: (isDark ? const Color(0xFF60A5FA) : const Color(0xFF6366F1)).withOpacity(0.14),
              ),
              child: Icon(icon, size: 18, color: (isDark ? const Color(0xFF60A5FA) : const Color(0xFF6366F1))),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    body,
                    style: TextStyle(
                      height: 1.5,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white.withOpacity(0.62) : Colors.black.withOpacity(0.55),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: bgTop,
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [bgTop, bgBottom],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(CupertinoIcons.back),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Oferta shartlari',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(color: borderColor, width: 1.2),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(isDark ? 0.35 : 0.08),
                            blurRadius: 26,
                            offset: const Offset(0, 16),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Foydalanish shartlari',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Quyidagi bandlar bilan tanishib chiqing. Davom etish uchun rozilik bildiring.',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white.withOpacity(0.62) : Colors.black.withOpacity(0.55),
                            ),
                          ),
                          const SizedBox(height: 14),
                          section(
                            '1) Xavfsizlik',
                            'Tasdiqlash kodi (OTP) — shaxsiy ma’lumot. Uni hech kimga bermang. Shubhali holatlarda darhol yordamga murojaat qiling.',
                            CupertinoIcons.shield_fill,
                          ),
                          section(
                            '2) Foydalanish qoidalari',
                            'Ilovadan qonuniy va odob doirasida foydalaning. Tizimga zarar yetkazuvchi harakatlar taqiqlanadi.',
                            CupertinoIcons.checkmark_seal_fill,
                          ),
                          section(
                            '3) Maxfiylik',
                            'Telefon raqamingiz va minimal zarur ma’lumotlar xizmat ko‘rsatish uchun ishlatiladi. Uchinchi tomonlarga ruxsatsiz uzatilmaydi.',
                            CupertinoIcons.lock_fill,
                          ),
                          section(
                            '4) Mas’uliyat',
                            'Kod/akkaunt xavfsizligi foydalanuvchining o‘z zimmasida. Noto‘g‘ri kiritishlar vaqtincha cheklovlarga olib kelishi mumkin.',
                            CupertinoIcons.exclamationmark_triangle_fill,
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              color: (isDark ? Colors.white : Colors.black).withOpacity(0.04),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              children: [
                                Checkbox(
                                  value: isAgreed,
                                  onChanged: (v) => setState(() => isAgreed = v ?? false),
                                ),
                                Expanded(
                                  child: Text(
                                    'Men barcha shartlarga roziman',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Telefon: +998 ${widget.phone}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white.withOpacity(0.5) : Colors.black.withOpacity(0.45),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
                  child: SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            (isDark ? const Color(0xFF60A5FA) : const Color(0xFF6366F1)).withOpacity(isAgreed ? 0.98 : 0.45),
                            (isDark ? const Color(0xFF34D399) : const Color(0xFF22C55E)).withOpacity(isAgreed ? 0.98 : 0.45),
                          ],
                        ),
                        boxShadow: isAgreed
                            ? [
                          BoxShadow(
                            color: (isDark ? const Color(0xFF60A5FA) : const Color(0xFF6366F1)).withOpacity(0.22),
                            blurRadius: 22,
                            offset: const Offset(0, 14),
                          )
                        ]
                            : [],
                      ),
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                        ),
                        onPressed: isAgreed ? _acceptTerms : null,
                        child: const Text(
                          'Tasdiqlash',
                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}