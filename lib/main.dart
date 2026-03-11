import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/cupertino.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:async';
import 'package:intl/intl.dart';

// Sahifalar importi
import 'today_attendance.dart';
import 'weekly_attendance.dart';
import 'monthly_attendance.dart';
import 'yearly_attendance.dart';
import 'canteen_expenses.dart';
import 'ai_analysis.dart';
import 'settings_screen.dart';
import 'auth_screen.dart';
import 'notification_service.dart';
import 'premium_purchase_screen.dart'; // Oxiriga ; qo'shing

final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.init();
  NotificationService.start10SecondTimer();

  final prefs = await SharedPreferences.getInstance();
  final isDark = prefs.getBool('isDark') ?? false;
  final bool isLoggedIn = prefs.getBool('isLoggedIn') ?? false;

  themeNotifier.value = isDark ? ThemeMode.dark : ThemeMode.light;

  runApp(EduParentApp(isLoggedIn: isLoggedIn));
}

class EduParentApp extends StatelessWidget {
  final bool isLoggedIn;

  const EduParentApp({super.key, required this.isLoggedIn});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (_, ThemeMode currentMode, __) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'SKOR Premium',
          themeMode: currentMode,
          theme: ThemeData(
            brightness: Brightness.light,
            primaryColor: const Color(0xFF4F46E5),
            scaffoldBackgroundColor: const Color(0xFFF8FAFC),
            fontFamily: 'Roboto',
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            brightness: Brightness.dark,
            primaryColor: const Color(0xFF6366F1),
            scaffoldBackgroundColor: const Color(0xFF0B0F19), // Chuqur kosmik qora
            fontFamily: 'Roboto',
            useMaterial3: true,
          ),
          home: isLoggedIn ? const MainDashboardScreen() : const LoginScreen(),
        );
      },
    );
  }
}

class MainDashboardScreen extends StatefulWidget {
  const MainDashboardScreen({super.key});

  @override
  State<MainDashboardScreen> createState() => _MainDashboardScreenState();
}

class _MainDashboardScreenState extends State<MainDashboardScreen> with TickerProviderStateMixin {
  late final Stream<DateTime> _clockStream;
  bool _isLoading = true;
  List<dynamic> _childrenList = [];
  Map<dynamic, dynamic>? _selectedChild;

  String? _rawWeekData;
  String? _rawMonthData;
  String? _rawYearData;

  String _weeklyStat = "...";
  String _monthlyStat = "...";
  String _yearlyStat = "...";
  double _yearlyPercentDouble = 0.0;

  late AnimationController _fadeController;

  @override
  void initState() {
    super.initState();
    _clockStream =
        Stream
            .periodic(const Duration(seconds: 1), (_) => DateTime.now())
            .asBroadcastStream();
    _fadeController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800));
    _initData();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  String _getUzbekDate(DateTime date) {
    const weekdays = [
      "Dushanba",
      "Seshanba",
      "Chorshanba",
      "Payshanba",
      "Juma",
      "Shanba",
      "Yakshanba"
    ];
    const months = [
      "Yanvar",
      "Fevral",
      "Mart",
      "Aprel",
      "May",
      "Iyun",
      "Iyul",
      "Avgust",
      "Sentabr",
      "Oktabr",
      "Noyabr",
      "Dekabr"
    ];
    return "${weekdays[date.weekday - 1]}, ${date.day}-${months[date.month -
        1]}";
  }

  String _getGreeting() {
    int h = DateTime
        .now()
        .hour;
    if (h < 12) return 'XAYRLI TONG';
    if (h < 18) return 'XAYRLI KUN';
    return 'XAYRLI KECH';
  }

  Future<void> _initData() async {
    setState(() => _isLoading = true);
    await _fetchProfileData();
    await _fetchAllStatsOnce();
    setState(() => _isLoading = false);
    _fadeController.forward();
  }

  Future<void> _refreshQuietly() async {
    await _fetchProfileData();
    await _fetchAllStatsOnce();
  }

  Future<void> _fetchProfileData() async {
    final prefs = await SharedPreferences.getInstance();
    final String token = prefs.getString('token') ??
        'nlDj7IiLomGjrWCu4SVmPeYaChPjlzrXCvTUrwtb8edOclaxpKeIOmV7RVrw6lT8fFg1cgGCmEr4Q7zv';
    final String phone = prefs.getString('phone') ?? '953281507';

    try {
      final response = await http.get(
        Uri.parse('https://my.skor.uz/api/bot/profile-by-phone?phone=$phone'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json'
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'ok' && data['children'] != null) {
          if (mounted) {
            setState(() {
              _childrenList = data['children'];
              if (_childrenList.isNotEmpty) {
                if (_selectedChild == null) {
                  _selectedChild = _childrenList[0];
                } else {
                  _selectedChild = _childrenList.firstWhere((c) =>
                  c['id'] ==
                      _selectedChild!['id'], orElse: () => _childrenList[0]);
                }
              }
            });
          }
        }
      }
    } catch (e) {
      debugPrint("Profile API Error: $e");
    }
  }

  Future<void> _fetchAllStatsOnce() async {
    final prefs = await SharedPreferences.getInstance();
    final String token = prefs.getString('token') ??
        'nlDj7IiLomGjrWCu4SVmPeYaChPjlzrXCvTUrwtb8edOclaxpKeIOmV7RVrw6lT8fFg1cgGCmEr4Q7zv';
    String rawPhone = prefs.getString('phone') ?? '953281507';
    String cleanPhone = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanPhone.startsWith('998')) cleanPhone = cleanPhone.substring(3);

    try {
      var results = await Future.wait([
        http.get(Uri.parse(
            'https://my.skor.uz/api/attendance/week?phone=%2B998$cleanPhone'),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json'
            }),
        http.get(Uri.parse(
            'https://my.skor.uz/api/attendance/month?phone=%2B998$cleanPhone'),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json'
            }),
        http.get(Uri.parse(
            'https://my.skor.uz/api/attendance/year?phone=%2B998$cleanPhone'),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json'
            }),
      ]);

      if (results[0].statusCode == 200) _rawWeekData = results[0].body;
      if (results[1].statusCode == 200) _rawMonthData = results[1].body;
      if (results[2].statusCode == 200) _rawYearData = results[2].body;

      _calculateStatsForSelectedChild();
    } catch (e) {
      debugPrint("Stats API Error: $e");
    }
  }

  void _calculateStatsForSelectedChild() {
    if (_selectedChild == null || _rawWeekData == null ||
        _rawMonthData == null || _rawYearData == null) return;
    String pCode = _selectedChild!['person_code'].toString();
    int wDays = _countUniqueDays(_rawWeekData!, pCode);
    int mDays = _countUniqueDays(_rawMonthData!, pCode);
    int yDays = _countUniqueDays(_rawYearData!, pCode);

    double yPercentDouble = (yDays / 175).clamp(0.0, 1.0);
    int yPercent = (yPercentDouble * 100).toInt();

    if (mounted) {
      setState(() {
        _weeklyStat = "$wDays kun";
        _monthlyStat = "$mDays kun";
        _yearlyStat = "$yPercent%";
        _yearlyPercentDouble = yPercentDouble;
      });
    }
  }

  int _countUniqueDays(String responseBody, String pCode) {
    try {
      var data = json.decode(responseBody);
      if (data['status'] == 'ok' && data['data'] != null) {
        List items = data['data'];
        var childItems = items.where((e) =>
        e['person_code'].toString() == pCode).toList();
        Set<String> uniqueDates = {};
        for (var item in childItems) {
          uniqueDates.add(item['event_time'].toString().split(' ')[0]);
        }
        return uniqueDates.length;
      }
    } catch (e) {}
    return 0;
  }

  void _showChildSelector() {
    showCupertinoModalPopup(
      context: context,
      builder: (BuildContext context) =>
          CupertinoActionSheet(
            title: const Text('Farzandni tanlang',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            actions: _childrenList.map((child) =>
                CupertinoActionSheetAction(
                  onPressed: () {
                    Navigator.pop(context);
                    if (_selectedChild?['id'] != child['id']) {
                      setState(() {
                        _selectedChild = child;
                        _weeklyStat = "...";
                        _monthlyStat = "...";
                        _yearlyStat = "...";
                        _yearlyPercentDouble = 0.0;
                      });
                      _fadeController.reset();
                      _fadeController.forward();
                      _calculateStatsForSelectedChild();
                      _refreshQuietly();
                    }
                  },
                  child: Text('${child['name']}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                )).toList(),
            cancelButton: CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.pop(context),
              child: const Text('Bekor qilish'),
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme
        .of(context)
        .brightness == Brightness.dark;

    final bgGradient = isDark
        ? const LinearGradient(colors: [Color(0xFF0B0F19), Color(0xFF111827)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter)
        : const LinearGradient(colors: [Color(0xFFF1F5F9), Color(0xFFF8FAFC)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter);

    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subtitleColor = isDark ? const Color(0xFF94A3B8) : const Color(
        0xFF64748B);

    return Scaffold(
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        // ZARYADKA VA WIFI (STATUS BAR) RANGI UCHUN ENG MUHIM QATOR:
        value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: Container(
          decoration: BoxDecoration(gradient: bgGradient),
          child: SafeArea(
            child: _isLoading
                ? _buildPremiumLoader(isDark)
                : RefreshIndicator(
              color: const Color(0xFF6366F1),
              backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
              onRefresh: _refreshQuietly,
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(colors: [
                                    Color(0xFF6366F1),
                                    Color(0xFF8B5CF6)
                                  ]),
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(color: const Color(0xFF6366F1)
                                        .withOpacity(0.4),
                                        blurRadius: 12,
                                        spreadRadius: 2)
                                  ],
                                ),
                                child: const CircleAvatar(
                                    backgroundColor: Colors.transparent,
                                    child: Icon(CupertinoIcons.person_fill,
                                        color: Colors.white, size: 20)),
                              ),
                              const SizedBox(width: 16),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(_getGreeting(), style: TextStyle(
                                      color: subtitleColor,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.2)),
                                  Text('Ota-ona paneli', style: TextStyle(
                                      color: textColor,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.5)),
                                ],
                              ),
                            ],
                          ),
                          BouncingWidget(
                            onTap: () =>
                                Navigator.push(context,
                                CupertinoPageRoute(
                                    builder: (context) =>
                                        SettingsScreen(
                                        selectedChild: _selectedChild))),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white.withOpacity(0.05)
                                    : Colors.black.withOpacity(0.03),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Icon(
                                  CupertinoIcons.settings, color: textColor,
                                  size: 22),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        const SizedBox(height: 10),
                        _buildAnimatedItem(0, _buildLiveClock(isDark, textColor, subtitleColor)),
                        const SizedBox(height: 24),

                        if (_childrenList.length > 1) ...[
                          _buildAnimatedItem(1, _buildChildSelectorButton(isDark, textColor, subtitleColor)),
                          const SizedBox(height: 20),
                        ],

                        if (_selectedChild != null)
                          _buildAnimatedItem(2, _buildGlassHeroCard(isDark)),

                        const SizedBox(height: 35),
                        _buildAnimatedItem(3, _buildPremiumStatsGrid(context, isDark, textColor, subtitleColor)),

                        // --- PREMIUM SOTIB OLISH BANNERI ---
                        const SizedBox(height: 24),
                        _buildAnimatedItem(4, _buildPremiumOfferCard(context, isDark)),

                        const SizedBox(height: 35),
                        _buildAnimatedItem(5, Text('Qo\'shimcha xizmatlar',
                            style: TextStyle(fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: textColor,
                                letterSpacing: -0.5))),
                        const SizedBox(height: 16),

                        // Bufet kartasi
                        _buildAnimatedItem(6, _buildLargeActionCard(context, isDark, textColor, subtitleColor)),
                        const SizedBox(height: 16),

                        // AI Tahlil kartasi (alohida bo'lib chiqadi)
                        _buildAnimatedItem(7, _buildAICard(isDark)),

                        const SizedBox(height: 50),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPremiumLoader(bool isDark) {
    return Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.8, end: 1.2),
        duration: const Duration(seconds: 1),
        curve: Curves.easeInOutSine,
        builder: (context, scale, child) {
          return Transform.scale(
            scale: scale,
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                    colors: [Color(0xFF6366F1), Color(0xFF3B82F6)]),
                boxShadow: [
                  BoxShadow(color: const Color(0xFF6366F1).withOpacity(0.5),
                      blurRadius: 30,
                      spreadRadius: 10)
                ],
              ),
              child: const Icon(
                  CupertinoIcons.sparkles, color: Colors.white, size: 40),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAnimatedItem(int index, Widget child) {
    return SlideTransition(
      position: Tween<Offset>(begin: const Offset(0, 0.2), end: Offset.zero)
          .animate(
        CurvedAnimation(
          parent: _fadeController,
          curve: Interval(index * 0.1, 1.0, curve: Curves.easeOutCubic),
        ),
      ),
      child: FadeTransition(
        opacity: CurvedAnimation(
          parent: _fadeController,
          curve: Interval(index * 0.1, 1.0, curve: Curves.easeOut),
        ),
        child: child,
      ),
    );
  }

  Widget _buildLiveClock(bool isDark, Color textColor, Color subtitleColor) {
    return StreamBuilder<DateTime>(
      stream: _clockStream,
      builder: (context, snapshot) {
        final now = snapshot.data ?? DateTime.now();
        String timeStr = "${now.hour.toString().padLeft(2, '0')}:${now.minute
            .toString().padLeft(2, '0')}";

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 24),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B).withOpacity(0.5) : Colors
                .white,
            borderRadius: BorderRadius.circular(32),
            boxShadow: isDark ? [] : [
              BoxShadow(color: Colors.black.withOpacity(0.03),
                  blurRadius: 20,
                  offset: const Offset(0, 10))
            ],
            border: Border.all(
                color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey
                    .shade200, width: 1.5),
          ),
          child: Column(
            children: [
              Text(timeStr, style: TextStyle(fontSize: 52,
                  fontWeight: FontWeight.w900,
                  color: textColor,
                  letterSpacing: -2)),
              const SizedBox(height: 4),
              Text(_getUzbekDate(now).toUpperCase(), style: TextStyle(
                  fontSize: 12,
                  color: subtitleColor,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5)),
            ],
          ),
        );
      },
    );
  }

  // F.I.O VA MAKTAB/SINF BORDER RADIUS MUAMMOSI HAL QILINDI
  Widget _buildGlassHeroCard(bool isDark) {
    final child = _selectedChild!;
    bool isPremium = child['is_premium'] == true;
    bool hasIn = child['today'] != null && child['today']['check_in'] != null;
    bool hasOut = child['today'] != null && child['today']['check_out'] != null;

    String statusText = "Kelmagan";
    Color statusColor = const Color(0xFFF43F5E);
    if (hasIn && !hasOut) {
      statusText = "Maktabda";
      statusColor = const Color(0xFF10B981);
    }
    else if (hasIn && hasOut) {
      statusText = "Chiqib ketgan";
      statusColor = const Color(0xFFF59E0B);
    }

    return Stack(
      children: [
        Positioned(
          top: -20,
          left: -20,
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 50, sigmaY: 50),
            child: Container(width: 100,
                height: 100,
                decoration: BoxDecoration(
                    color: const Color(0xFF6366F1).withOpacity(0.6),
                    shape: BoxShape.circle)),
          ),
        ),
        Positioned(
          bottom: -20,
          right: -20,
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 50, sigmaY: 50),
            child: Container(width: 120,
                height: 120,
                decoration: BoxDecoration(
                    color: const Color(0xFF8B5CF6).withOpacity(0.6),
                    shape: BoxShape.circle)),
          ),
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(32), // Tashqi border radius
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withOpacity(0.03) : const Color(
                    0xFF6366F1).withOpacity(0.95),
                borderRadius: BorderRadius.circular(32), // Ichki border radius
                border: Border.all(
                    color: Colors.white.withOpacity(0.15), width: 1.5),
                boxShadow: isDark ? [] : [
                  BoxShadow(color: const Color(0xFF6366F1).withOpacity(0.3),
                      blurRadius: 25,
                      offset: const Offset(0, 10))
                ],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            shape: BoxShape.circle),
                        child: CircleAvatar(radius: 30,
                            backgroundColor: Colors.white,
                            child: Text(
                                child['name'][0], style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF4F46E5)))),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(child['name'], style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 8),
                            // Yozuv o'rniga chiroyli Kapsulalar
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(10)),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(CupertinoIcons.building_2_fill,
                                          color: Colors.white, size: 12),
                                      const SizedBox(width: 6),
                                      Text(child['school'],
                                          style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600)),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(10)),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(CupertinoIcons.book_solid,
                                          color: Colors.white, size: 12),
                                      const SizedBox(width: 6),
                                      Text('${child['sinf']} sinf',
                                          style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                        color: Colors.black.withOpacity(isDark ? 0.3 : 0.15),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: Colors.white.withOpacity(0.05))),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0.5, end: 1.0),
                              duration: const Duration(seconds: 1),
                              curve: Curves.easeInOut,
                              builder: (ctx, val, child) =>
                                  Container(
                                    width: 10, height: 10,
                                    decoration: BoxDecoration(
                                        color: statusColor,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                              color: statusColor.withOpacity(
                                                  val), blurRadius: 8 * val)
                                        ]),
                                  ),
                            ),
                            const SizedBox(width: 10),
                            Text(statusText, style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 14)),
                          ],
                        ),
                        Row(
                          children: [
                            if (isPremium) const Icon(
                                CupertinoIcons.star_fill, color: Colors.amber,
                                size: 14),
                            const SizedBox(width: 4),
                            Text(isPremium ? "PREMIUM" : "STANDART",
                                style: TextStyle(
                                    color: isPremium ? Colors.amber : Colors
                                        .white54,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChildSelectorButton(bool isDark, Color textColor,
      Color subtitleColor) {
    return BouncingWidget(
      onTap: _showChildSelector,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B).withOpacity(0.5) : Colors
              .white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
              color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey
                  .shade200, width: 1.5),
          boxShadow: isDark ? [] : [
            BoxShadow(color: Colors.black.withOpacity(0.02),
                blurRadius: 15,
                offset: const Offset(0, 5))
          ],
        ),
        child: Row(
          children: [
            Container(padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: const Color(0xFF6366F1).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12)),
                child: const Icon(CupertinoIcons.person_2_fill, size: 20,
                    color: Color(0xFF6366F1))),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('O\'quvchini almashtirish', style: TextStyle(
                      fontSize: 11,
                      color: subtitleColor,
                      fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(_selectedChild?['name'] ?? '', style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                      color: textColor))
                ])),
            Icon(CupertinoIcons.chevron_up_chevron_down, size: 16,
                color: subtitleColor)
          ],
        ),
      ),
    );
  }

  Widget _buildPremiumStatsGrid(BuildContext context, bool isDark,
      Color textColor, Color subtitleColor) {
    String todayTime = "--:--";
    if (_selectedChild?['today'] != null &&
        _selectedChild?['today']['check_in'] != null) {
      var cin = _selectedChild!['today']['check_in'];
      String rawTime = cin is Map ? cin['time'].toString() : cin.toString();
      if (rawTime.contains(':') && rawTime.length >= 5)
        todayTime = rawTime.substring(0, 5);
      else
        todayTime = rawTime;
    }

    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
      childAspectRatio: 0.95,
      children: [
        _buildPremiumGridItem(
            context,
            isDark,
            'Bugun',
            todayTime == "--:--" ? "Kelmadi" : todayTime,
            'Kirish vaqti',
            const [Color(0xFF10B981), Color(0xFF059669)],
            CupertinoIcons.clock_fill,
            textColor,
            subtitleColor),
        _buildPremiumGridItem(
            context,
            isDark,
            'Haftalik',
            _weeklyStat,
            'Oxirgi 7 kun',
            const [Color(0xFF3B82F6), Color(0xFF2563EB)],
            CupertinoIcons.calendar,
            textColor,
            subtitleColor),
        _buildPremiumGridItem(
            context,
            isDark,
            'Oylik',
            _monthlyStat,
            'Joriy oyda',
            const [Color(0xFFF59E0B), Color(0xFFD97706)],
            CupertinoIcons.doc_text_fill,
            textColor,
            subtitleColor),
        _buildPremiumGridItem(
            context,
            isDark,
            'Yillik',
            _yearlyStat,
            'Umumiy natija',
            const [Color(0xFF8B5CF6), Color(0xFF7C3AED)],
            CupertinoIcons.star_fill,
            textColor,
            subtitleColor,
            showProgress: true),
      ],
    );
  }

  Widget _buildPremiumGridItem(BuildContext context, bool isDark, String title,
      String val, String sub, List<Color> gradient, IconData icon,
      Color textColor, Color subtitleColor, {bool showProgress = false}) {
    return BouncingWidget(
      onTap: () {
        String screenTitle = title == 'Bugun' ? 'Bugungi holat' : title ==
            'Haftalik' ? 'Haftalik natija' : title == 'Oylik'
            ? 'Oylik hisobot'
            : 'Yillik reyting';
        _openDetailScreen(context, screenTitle, gradient[0]);
      },
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B).withOpacity(0.5) : Colors
              .white,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(
              color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey
                  .shade200, width: 1.5),
          boxShadow: isDark ? [] : [
            BoxShadow(color: gradient[0].withOpacity(0.05),
                blurRadius: 20,
                offset: const Offset(0, 10))
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: gradient,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(color: gradient[0].withOpacity(0.4),
                      blurRadius: 12,
                      offset: const Offset(0, 4))
                ],
              ),
              child: Icon(icon, color: Colors.white, size: 24),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(val, style: TextStyle(fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: textColor,
                    letterSpacing: -0.5)),
                const SizedBox(height: 2),
                Text(sub, style: TextStyle(fontSize: 12,
                    color: subtitleColor,
                    fontWeight: FontWeight.w600)),
                if (showProgress) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    // Bu yerdagi radius qirrali emas silliq qilindi
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 1000),
                      curve: Curves.easeOutCubic,
                      height: 5,
                      width: 100 * _yearlyPercentDouble,
                      color: gradient[0],
                    ),
                  )
                ]
              ],
            )
          ],
        ),
      ),
    );
  }

  Widget _buildLargeActionCard(BuildContext context, bool isDark,
      Color textColor, Color subtitleColor) {
    return BouncingWidget(
      onTap: () =>
          _openDetailScreen(
          context, 'Bufet va xarajatlar', const Color(0xFFF97316)),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B).withOpacity(0.5) : Colors
              .white,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(
              color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey
                  .shade200, width: 1.5),
          boxShadow: isDark ? [] : [
            BoxShadow(color: Colors.black.withOpacity(0.03),
                blurRadius: 20,
                offset: const Offset(0, 10))
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [Color(0xFFF59E0B), Color(0xFFF97316)]),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(color: const Color(0xFFF97316).withOpacity(0.3),
                      blurRadius: 15,
                      offset: const Offset(0, 5))
                ],
              ),
              child: const Icon(
                  CupertinoIcons.creditcard_fill, color: Colors.white,
                  size: 28),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Bufet va to\'lovlar', style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                      color: textColor)),
                  const SizedBox(height: 4),
                  Text('Oziq-ovqat nazorati', style: TextStyle(fontSize: 13,
                      color: subtitleColor,
                      fontWeight: FontWeight.w500)),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: isDark ? Colors.white.withOpacity(0.05) : Colors.black
                      .withOpacity(0.03), shape: BoxShape.circle),
              child: Icon(
                  CupertinoIcons.chevron_right, size: 18, color: textColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAICard(bool isDark) {
    return BouncingWidget(
      onTap: () =>
          _openDetailScreen(
          context, 'AI Davomat Tahlili', const Color(0xFF0EA5E9)),
      child: Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(32),
          boxShadow: [
            BoxShadow(color: const Color(0xFF0EA5E9).withOpacity(0.2),
                blurRadius: 25,
                offset: const Offset(0, 10))
          ],
          border: Border.all(
              color: const Color(0xFF0EA5E9).withOpacity(0.3), width: 1.5),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: const Color(0xFF0EA5E9).withOpacity(0.2),
                  shape: BoxShape.circle),
              child: const Icon(
                  CupertinoIcons.sparkles, color: Color(0xFF38BDF8), size: 35),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('AI Tahlil', style: TextStyle(color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5)),
                  const SizedBox(height: 6),
                  Text('O\'zlashtirish va xulq-atvorni bashorat qilish',
                      style: TextStyle(color: Colors.white.withOpacity(0.6),
                          fontSize: 12,
                          fontWeight: FontWeight.w500)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPremiumOfferCard(BuildContext context, bool isDark) {
    // 1. Premium statusini tekshiramiz
    // API dan kelayotgan is_premium qiymati bool, int yoki String bo'lishi mumkinligini hisobga olamiz
    final dynamic rawPremium = _selectedChild?['is_premium'];
    final bool isPremium = (rawPremium == true ||
        rawPremium == 1 ||
        rawPremium?.toString() == "true" ||
        rawPremium?.toString() == "1");

    // 2. AGAR PREMIUM BO'LSA - vidjetni ko'rsatmaymiz (yashiramiz)
    if (isPremium) {
      return const SizedBox.shrink();
    }

    // 3. AGAR PREMIUM BO'LMASA - kartani chiqaramiz
    return BouncingWidget(
      onTap: () async {
        // SharedPreferences dan telefon raqamini olamiz
        final prefs = await SharedPreferences.getInstance();
        final String currentPhone = prefs.getString('phone') ?? '953281507';

        // Tanlangan bola ma'lumotlarini olamiz
        final String pCode = _selectedChild?['person_code']?.toString() ?? '0';
        final String cName = _selectedChild?['name']?.toString() ?? "O'quvchi";
        final String? pUntil = _selectedChild?['premium_until']?.toString();

        if (context.mounted) {
          // Premium sotib olish sahifasiga o'tish
          Navigator.push(
            context,
            CupertinoPageRoute(
              fullscreenDialog: true,
              builder: (context) => PremiumPurchaseScreen(
                parentPhone: currentPhone,
                childName: cName,
                childId: pCode,
                initialIsPremium: isPremium,
                premiumUntil: pUntil,
              ),
            ),
          ).then((_) {
            // Sahifadan qaytganda Dashboardni yangilash (agar to'lov qilingan bo'lsa)
            setState(() {});
          });
        }
      },
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 8), // Atrofida biroz masofa
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF6366F1), Color(0xFF8B5CF6), Color(0xFFD946EF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(32),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF6366F1).withOpacity(0.3),
              blurRadius: 20,
              offset: const Offset(0, 10),
            )
          ],
        ),
        child: Stack(
          children: [
            // Orqa fondagi yulduzcha iconi (bezak uchun)
            Positioned(
              right: -15,
              top: -15,
              child: Icon(
                CupertinoIcons.star_fill,
                color: Colors.white.withOpacity(0.15),
                size: 80,
              ),
            ),
            Row(
              children: [
                // Sparkle (yaltiroq) iconi
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    CupertinoIcons.sparkles,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 16),
                // Matnlar qismi
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'PREMIUMGA O\'TING',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Barcha imkoniyatlarni cheksiz oching',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.8),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                // O'ng tarafdagi o'tish tugmasi iconi
                const Icon(
                  CupertinoIcons.chevron_right_circle_fill,
                  color: Colors.white,
                  size: 26,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
  // async qo'shildi, chunki SharedPreferences kutishni talab qiladi
  void _openDetailScreen(BuildContext context, String title, Color color) async {
    final String pCode = _selectedChild?['person_code']?.toString() ?? '';
    final String cName = _selectedChild?['name']?.toString() ?? '';

    // 1. SharedPreferences dan telefon raqamini olamiz
    final prefs = await SharedPreferences.getInstance();
    final String currentPhone = prefs.getString('phone') ?? '953281507';

    // 2. Premium tekshiruvi
    final dynamic rawPremium = _selectedChild?['is_premium'];
    final bool isPrem = (rawPremium == true ||
        rawPremium == 1 ||
        rawPremium?.toString() == "true" ||
        rawPremium?.toString() == "1");

    final List<String> premiumSections = [
      'Haftalik natija',
      'Oylik hisobot',
      'Yillik reyting',
      'AI Davomat Tahlili'
    ];

    // 3. Agar bo'lim premium bo'lsa va foydalanuvchida yo'q bo'lsa
    if (premiumSections.contains(title) && !isPrem) {
      Navigator.push(
        context,
        CupertinoPageRoute(
          fullscreenDialog: true,
          // BU YERDA PARAMETRLARNI BERISH SHART:
          builder: (context) => PremiumPurchaseScreen(
            parentPhone: currentPhone,
            childName: cName,
            childId: pCode,
          ),
        ),
      );
      return;
    }

    // 4. Maqsadli sahifani aniqlash
    Widget targetScreen;
    switch (title) {
      case 'Bugungi holat':
        targetScreen = TodayAttendanceScreen(personCode: pCode, childName: cName);
        break;
      case 'Haftalik natija':
        targetScreen = WeeklyAttendanceScreen(personCode: pCode, childName: cName, isPremium: isPrem);
        break;
      case 'Oylik hisobot':
        targetScreen = MonthlyAttendanceScreen(personCode: pCode, childName: cName, isPremium: isPrem);
        break;
      case 'Yillik reyting':
        targetScreen = YearlyAttendanceScreen(personCode: pCode, childName: cName, isPremium: isPrem);
        break;
      case 'Bufet va xarajatlar':
        targetScreen = const CanteenExpensesScreen();
        break;
      case 'AI Davomat Tahlili':
        targetScreen = const AiAnalysisScreen();
        break;
      default:
        targetScreen = DetailScreen(pageTitle: title, themeColor: color);
    }

    Navigator.push(context, CupertinoPageRoute(builder: (context) => targetScreen));
  }
}

class BouncingWidget extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;

  const BouncingWidget({super.key, required this.child, required this.onTap});

  @override
  State<BouncingWidget> createState() => _BouncingWidgetState();
}

class _BouncingWidgetState extends State<BouncingWidget> with SingleTickerProviderStateMixin {
  late double _scale;
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
      lowerBound: 0.0,
      upperBound: 0.05,
    )..addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _scale = 1 - _controller.value;
    return GestureDetector(
      onTapDown: _tapDown,
      onTapUp: _tapUp,
      onTapCancel: _tapCancel,
      onTap: () {
        Future.delayed(const Duration(milliseconds: 150), () {
          widget.onTap();
        });
      },
      child: Transform.scale(
        scale: _scale,
        child: widget.child,
      ),
    );
  }

  void _tapDown(TapDownDetails details) => _controller.forward();
  void _tapUp(TapUpDetails details) => _controller.reverse();
  void _tapCancel() => _controller.reverse();
}

class DetailScreen extends StatelessWidget {
  final String pageTitle;
  final Color themeColor;
  const DetailScreen({super.key, required this.pageTitle, required this.themeColor});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(pageTitle), backgroundColor: themeColor, foregroundColor: Colors.white),
      body: const Center(child: Text('Sahifa tayyorlanmoqda...')),
    );
  }
}