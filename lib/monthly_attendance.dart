import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

// ============================================================================
// PREMIUM OYLIK HISOBOT (EDTECH STARTUP LEVEL)
// ============================================================================
class MonthlyAttendanceScreen extends StatefulWidget {
  final String personCode;
  final String childName;
  final bool isPremium;

  const MonthlyAttendanceScreen({
    super.key,
    required this.personCode,
    required this.childName,
    required this.isPremium,
  });

  @override
  State<MonthlyAttendanceScreen> createState() => _MonthlyAttendanceScreenState();
}

class _MonthlyAttendanceScreenState extends State<MonthlyAttendanceScreen> with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  Map<String, List<dynamic>> _monthlyGroupedData = {};

  // STATISTIKA
  int _presentCount = 0;
  int _onTimeCount = 0;
  int _lateCount = 0;
  int _absentCount = 0;
  double _attendanceRate = 0.0;
  String _monthNameUz = '';

  late AnimationController _fadeController;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _setMonthName();
    if (widget.isPremium) {
      _initDataFlow();
    } else {
      _isLoading = false;
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  void _setMonthName() {
    final months = ['Yanvar', 'Fevral', 'Mart', 'Aprel', 'May', 'Iyun', 'Iyul', 'Avgust', 'Sentabr', 'Oktabr', 'Noyabr', 'Dekabr'];
    _monthNameUz = months[DateTime.now().month - 1];
  }

  Future<void> _initDataFlow() async {
    final futureData = _fetchMonthlyData();
    // Premium Loader ko'rinishi uchun 1.2s kutish
    await Future.delayed(const Duration(milliseconds: 1200));
    await futureData;

    if (mounted) {
      setState(() => _isLoading = false);
      _fadeController.forward();
    }
  }

  Future<void> _fetchMonthlyData() async {
    final prefs = await SharedPreferences.getInstance();
    final String token = prefs.getString('token') ?? 'nlDj7IiLomGjrWCu4SVmPeYaChPjlzrXCvTUrwtb8edOclaxpKeIOmV7RVrw6lT8fFg1cgGCmEr4Q7zv';
    String rawPhone = prefs.getString('phone') ?? '953281507';
    String cleanPhone = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (!cleanPhone.startsWith('998')) cleanPhone = '998$cleanPhone';

    try {
      final url = 'https://my.skor.uz/api/attendance/month?phone=%2B$cleanPhone';
      final response = await http.get(
        Uri.parse(url),
        headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final jsonData = json.decode(response.body);
        final List allData = jsonData['data'] ?? [];
        final childData = allData.where((e) => e['person_code'].toString() == widget.personCode).toList();

        Map<String, List<dynamic>> grouped = {};
        for (var event in childData) {
          String date = event['event_time'].toString().split(' ')[0];
          if (!grouped.containsKey(date)) grouped[date] = [];
          grouped[date]!.add(event);
        }

        int p = 0; int onT = 0; int lt = 0; int abs = 0;
        final now = DateTime.now();
        final daysInMonth = DateTime(now.year, now.month + 1, 0).day;

        for (int i = 1; i <= daysInMonth; i++) {
          String dateKey = "${now.year}-${now.month.toString().padLeft(2, '0')}-${i.toString().padLeft(2, '0')}";
          DateTime dateObj = DateTime(now.year, now.month, i);

          if (grouped.containsKey(dateKey)) {
            p++;
            var events = grouped[dateKey]!;
            events.sort((a, b) => a['event_time'].compareTo(b['event_time']));
            var firstIn = events.firstWhere((e) => e['direction'] == 'Kirdi', orElse: () => null);

            if (firstIn != null) {
              DateTime entryTime = DateTime.parse(firstIn['event_time']);
              if (entryTime.hour > 8 || (entryTime.hour == 8 && entryTime.minute > 0)) { lt++; } else { onT++; }
            }
          } else {
            if (dateObj.isBefore(DateTime(now.year, now.month, now.day)) && dateObj.weekday != 7) { abs++; }
          }
        }

        if (mounted) {
          setState(() {
            _monthlyGroupedData = grouped;
            _presentCount = p;
            _onTimeCount = onT;
            _lateCount = lt;
            _absentCount = abs;
            _attendanceRate = (p / (p + abs)) * 100;
          });
        }
      }
    } catch (e) {
      debugPrint("Monthly API Error: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgGradient = isDark
        ? const LinearGradient(colors: [Color(0xFF0B0F19), Color(0xFF111827)], begin: Alignment.topCenter, end: Alignment.bottomCenter)
        : const LinearGradient(colors: [Color(0xFFF1F5F9), Color(0xFFF8FAFC)], begin: Alignment.topCenter, end: Alignment.bottomCenter);
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);

    if (!widget.isPremium) return _buildLockScreen(isDark);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: Container(
          decoration: BoxDecoration(gradient: bgGradient),
          child: SafeArea(
            child: _isLoading
                ? _buildPremiumLoader()
                : Column(
              children: [
                _buildAppBar(textColor, isDark),
                Expanded(
                  child: FadeTransition(
                    opacity: _fadeController,
                    child: ListView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      children: [
                        _buildProgressCard(isDark),
                        const SizedBox(height: 24),
                        _buildStatsGrid(isDark),
                        const SizedBox(height: 24),
                        Text("Oylik kalendar", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: textColor, letterSpacing: -0.5)),
                        const SizedBox(height: 16),
                        _buildPremiumCalendar(isDark, textColor),
                        const SizedBox(height: 50),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // APP BAR
  Widget _buildAppBar(Color textColor, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          PremiumBounce(
            onTap: () => Navigator.pop(context),
            child: Container(
              margin: const EdgeInsets.all(8),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05), shape: BoxShape.circle),
              child: Icon(CupertinoIcons.back, color: textColor, size: 24),
            ),
          ),
          Column(
            children: [
              Text('$_monthNameUz Tahlili', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: textColor, letterSpacing: -0.5)),
              const SizedBox(height: 2),
              Text(widget.childName, style: TextStyle(fontSize: 12, color: isDark ? Colors.grey[400] : Colors.grey[600], fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  // PREMIUM EDUCATION LOADER
// PREMIUM EDUCATION LOADER (XATOSIZ VERSIYA)
  Widget _buildPremiumLoader() {
    return Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.8, end: 1.15),
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOutSine,
        builder: (context, scale, child) {
          return Transform.scale(
            scale: scale,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(width: 90, height: 90, child: CircularProgressIndicator(color: const Color(0xFFF59E0B).withOpacity(0.5), strokeWidth: 3)),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFD97706)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: const Color(0xFFF59E0B).withOpacity(0.4), blurRadius: 20, spreadRadius: 5)],
                  ),
                  // BU YERDA CUPERTINOICONS.CAP O'RNIGA BOOK_FILL ISHLATILDI
                  child: const Icon(CupertinoIcons.book_fill, color: Colors.white, size: 30),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // PROGRESS CARD
  Widget _buildProgressCard(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [BoxShadow(color: const Color(0xFF6366F1).withOpacity(0.3), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Oylik Progress", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
              Text("${_attendanceRate.toStringAsFixed(1)}%", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 22)),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: _attendanceRate / 100,
              minHeight: 10,
              backgroundColor: Colors.white.withOpacity(0.2),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
          const SizedBox(height: 12),
          Text("Farzandingiz ushbu oyda o'quv kunlarining aksariyat qismida faol bo'ldi.", style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 12, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  // STATS GRID
  Widget _buildStatsGrid(bool isDark) {
    return GridView.count(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 2.1,
      children: [
        _buildStatTile("Jami keldi", "$_presentCount kun", Colors.blue, isDark),
        _buildStatTile("Vaqtida", "$_onTimeCount kun", Colors.green, isDark),
        _buildStatTile("Kechikdi", "$_lateCount marta", Colors.orange, isDark),
        _buildStatTile("Kelmagan", "$_absentCount kun", Colors.redAccent, isDark),
      ],
    );
  }

  Widget _buildStatTile(String label, String val, Color color, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade200, width: 1.5),
        boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(val, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color, letterSpacing: -0.5)),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 11, color: isDark ? Colors.grey[400] : Colors.grey[600], fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  // PREMIUM CALENDAR
  Widget _buildPremiumCalendar(bool isDark, Color textColor) {
    final now = DateTime.now();
    final firstDay = DateTime(now.year, now.month, 1);
    final daysCount = DateTime(now.year, now.month + 1, 0).day;
    final startOffset = firstDay.weekday - 1;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade200, width: 1.5),
        boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: ["Du", "Se", "Ch", "Pa", "Ju", "Sh", "Ya"].map((d) =>
                SizedBox(width: 35, child: Text(d, textAlign: TextAlign.center, style: TextStyle(color: d == "Ya" ? Colors.redAccent : Colors.grey, fontWeight: FontWeight.w900, fontSize: 12)))
            ).toList(),
          ),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, mainAxisSpacing: 10, crossAxisSpacing: 10),
            itemCount: daysCount + startOffset,
            itemBuilder: (context, index) {
              if (index < startOffset) return const SizedBox();
              int day = index - startOffset + 1;
              String dateKey = "${now.year}-${now.month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}";
              DateTime dateObj = DateTime(now.year, now.month, day);

              bool wasPresent = _monthlyGroupedData.containsKey(dateKey);
              bool isSunday = dateObj.weekday == 7;
              bool dayLate = false;

              if (wasPresent) {
                var firstIn = _monthlyGroupedData[dateKey]!.firstWhere((e) => e['direction'] == 'Kirdi', orElse: () => null);
                if (firstIn != null) {
                  DateTime t = DateTime.parse(firstIn['event_time']);
                  if (t.hour > 8 || (t.hour == 8 && t.minute > 0)) dayLate = true;
                }
              }

              Color boxColor = Colors.transparent;
              Color tColor = isDark ? Colors.white24 : Colors.grey.shade300;

              if (wasPresent) {
                boxColor = dayLate ? Colors.orange : Colors.green;
                tColor = Colors.white;
              } else if (isSunday) {
                boxColor = Colors.transparent;
                tColor = Colors.redAccent.withOpacity(0.5);
              } else if (dateObj.isBefore(DateTime(now.year, now.month, now.day))) {
                boxColor = Colors.redAccent.withOpacity(0.1);
                tColor = Colors.redAccent;
              }

              return PremiumBounce(
                onTap: wasPresent ? () => _showDayDetails(dateKey, _monthlyGroupedData[dateKey]!, isDark) : null,
                child: Container(
                  decoration: BoxDecoration(
                    color: wasPresent ? boxColor : boxColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: wasPresent ? boxColor.withOpacity(0.5) : Colors.transparent),
                    boxShadow: wasPresent ? [BoxShadow(color: boxColor.withOpacity(0.4), blurRadius: 8, offset: const Offset(0, 4))] : [],
                  ),
                  child: Center(
                    child: Text(day.toString(), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: tColor)),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  void _showDayDetails(String date, List<dynamic> events, bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: isDark ? const Color(0xFF1E293B) : Colors.white, borderRadius: const BorderRadius.vertical(top: Radius.circular(32))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3), borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 24),
            Text(date, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 20),
            ...events.map((e) {
              bool isKirdi = e['direction'] == 'Kirdi';
              String time = e['event_time'].toString().split(' ')[1].substring(0, 5);
              Color sColor = isKirdi ? Colors.green : Colors.redAccent;
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: isDark ? Colors.white.withOpacity(0.03) : Colors.grey.withOpacity(0.05), borderRadius: BorderRadius.circular(20), border: Border.all(color: sColor.withOpacity(0.1))),
                child: Row(
                  children: [
                    Icon(isKirdi ? CupertinoIcons.arrow_down_circle_fill : CupertinoIcons.arrow_up_circle_fill, color: sColor, size: 28),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(isKirdi ? "Maktabga kirdi" : "Maktabdan chiqdi", style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                          Text(e['device'] ?? "Terminal", style: const TextStyle(fontSize: 12, color: Colors.grey)),
                        ],
                      ),
                    ),
                    Text(time, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: isDark ? Colors.white : Colors.black)),
                  ],
                ),
              );
            }).toList(),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildLockScreen(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(30),
              decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFF97316)]), shape: BoxShape.circle, boxShadow: [BoxShadow(color: const Color(0xFFF59E0B).withOpacity(0.4), blurRadius: 30)]),
              child: const Icon(CupertinoIcons.lock_shield_fill, size: 60, color: Colors.white),
            ),
            const SizedBox(height: 32),
            const Text('Premium xizmat', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
            const SizedBox(height: 12),
            const Text('Oylik batafsil hisobotlarni va tahlillarni ko\'rish uchun Premium obuna bo\'ling.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey, height: 1.5)),
            const SizedBox(height: 40),
            PremiumBounce(
              onTap: (){},
              child: Container(
                width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 18),
                decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFF97316)]), borderRadius: BorderRadius.circular(24)),
                child: const Center(child: Text('Faollashtirish', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900))),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// PREMIUM BOUNCE ANIMATION
class PremiumBounce extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const PremiumBounce({super.key, required this.child, this.onTap});
  @override
  State<PremiumBounce> createState() => _PremiumBounceState();
}
class _PremiumBounceState extends State<PremiumBounce> with SingleTickerProviderStateMixin {
  late double _scale;
  late AnimationController _controller;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 100), lowerBound: 0.0, upperBound: 0.05)..addListener(() { setState(() {}); });
  }
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    _scale = 1 - _controller.value;
    return GestureDetector(
      onTapDown: (_) => widget.onTap != null ? _controller.forward() : null,
      onTapUp: (_) { _controller.reverse(); widget.onTap?.call(); },
      onTapCancel: () => _controller.reverse(),
      child: Transform.scale(scale: _scale, child: widget.child),
    );
  }
}