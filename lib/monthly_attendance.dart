import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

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
    await _fetchMonthlyData();
    // Premium Loader effekti uchun ozgina kutish
    await Future.delayed(const Duration(milliseconds: 1000));
    if (mounted) {
      setState(() => _isLoading = false);
      _fadeController.forward();
    }
  }

  Future<void> _fetchMonthlyData() async {
    final prefs = await SharedPreferences.getInstance();
    final String token = prefs.getString('token') ?? '';
    String rawPhone = prefs.getString('phone') ?? '';
    String cleanPhone = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (!cleanPhone.startsWith('998') && cleanPhone.isNotEmpty) cleanPhone = '998$cleanPhone';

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
            _attendanceRate = (p + abs) > 0 ? (p / (p + abs)) * 100 : 0.0;
          });
        }
      }
    } catch (e) {
      debugPrint("API Error: $e");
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
          width: double.infinity,
          height: double.infinity,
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
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildProgressCard(isDark),
                          const SizedBox(height: 24),
                          _buildStatsGrid(isDark),
                          const SizedBox(height: 24),
                          Text("Oylik kalendar",
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: textColor, letterSpacing: -0.5)
                          ),
                          const SizedBox(height: 16),
                          _buildPremiumCalendar(isDark, textColor),
                          const SizedBox(height: 50),
                        ],
                      ),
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

  Widget _buildAppBar(Color textColor, bool isDark) {
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          PremiumBounce(
            onTap: () => Navigator.pop(context),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: isDark ? Colors.white10 : Colors.black12, shape: BoxShape.circle),
              child: Icon(CupertinoIcons.back, color: textColor, size: 24),
            ),
          ),
          Column(
            children: [
              Text('$_monthNameUz Tahlili', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: textColor)),
              Text(widget.childName, style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget _buildPremiumLoader() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: Color(0xFFF59E0B), strokeWidth: 3),
          const SizedBox(height: 20),
          Text("Premium ma'lumotlar yuklanmoqda...",
              style: TextStyle(color: Colors.grey[500], fontWeight: FontWeight.w600, fontSize: 14)),
        ],
      ),
    );
  }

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
          Text("Farzandingiz o'zlashtirish va davomati bo'yicha yuqori natija ko'rsatmoqda.",
              style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildStatsGrid(bool isDark) {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 2.3,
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
        border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05)),
        boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(val, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color)),
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildPremiumCalendar(bool isDark, Color textColor) {
    final now = DateTime.now();
    final firstDay = DateTime(now.year, now.month, 1);
    final daysCount = DateTime(now.year, now.month + 1, 0).day;
    final startOffset = firstDay.weekday - 1;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: ["Du", "Se", "Ch", "Pa", "Ju", "Sh", "Ya"].map((d) =>
                SizedBox(width: 35, child: Text(d, textAlign: TextAlign.center,
                    style: TextStyle(color: d == "Ya" ? Colors.redAccent : Colors.grey, fontWeight: FontWeight.w900, fontSize: 12)))
            ).toList(),
          ),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7, mainAxisSpacing: 10, crossAxisSpacing: 10),
            itemCount: daysCount + startOffset,
            itemBuilder: (context, index) {
              if (index < startOffset) return const SizedBox();
              int day = index - startOffset + 1;
              return _buildCalendarDay(day, isDark, textColor);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCalendarDay(int day, bool isDark, Color textColor) {
    final now = DateTime.now();
    String dateKey = "${now.year}-${now.month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}";
    DateTime dateObj = DateTime(now.year, now.month, day);

    bool wasPresent = _monthlyGroupedData.containsKey(dateKey);
    bool isSunday = dateObj.weekday == 7;
    bool isLate = false;

    if (wasPresent) {
      var events = _monthlyGroupedData[dateKey]!;
      events.sort((a, b) => a['event_time'].compareTo(b['event_time']));
      var firstIn = events.firstWhere((e) => e['direction'] == 'Kirdi', orElse: () => null);
      if (firstIn != null) {
        DateTime t = DateTime.parse(firstIn['event_time']);
        if (t.hour > 8 || (t.hour == 8 && t.minute > 0)) isLate = true;
      }
    }

    Color boxColor = Colors.transparent;
    Color tColor = isDark ? Colors.white24 : Colors.grey.shade300;

    if (wasPresent) {
      boxColor = isLate ? Colors.orange : Colors.green;
      tColor = Colors.white;
    } else if (isSunday) {
      tColor = Colors.redAccent.withOpacity(0.5);
    } else if (dateObj.isBefore(DateTime(now.year, now.month, now.day))) {
      boxColor = Colors.redAccent.withOpacity(0.1);
      tColor = Colors.redAccent;
    }

    return PremiumBounce(
      onTap: wasPresent ? () => _showDayDetails(dateKey, _monthlyGroupedData[dateKey]!, isDark) : null,
      child: Container(
        decoration: BoxDecoration(
          color: boxColor,
          borderRadius: BorderRadius.circular(12),
          boxShadow: wasPresent ? [BoxShadow(color: boxColor.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))] : [],
        ),
        child: Center(child: Text(day.toString(), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: tColor))),
      ),
    );
  }

  void _showDayDetails(String date, List<dynamic>? events, bool isDark) {
    // Sana formatini chiroyli qilish (masalan: 2025-10-25 -> 25-Oktabr)
    List<String> dateParts = date.split('-');
    String day = dateParts.length > 2 ? dateParts[2] : "";
    String month = dateParts.length > 1 ? _monthNameUz : "";
    String formattedDate = "$day-$month, $date";

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.75,
          minHeight: 300, // Bo'sh bo'lsa ham juda kichrayib ketmaydi
        ),
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 30),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle (Tepadagi chiziq)
            Center(
              child: Container(
                width: 40,
                height: 5,
                margin: const EdgeInsets.only(bottom: 24),
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),

            Text(
              formattedDate,
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: isDark ? Colors.white : Colors.black
              ),
            ),
            const SizedBox(height: 25),

            // ASOSIY KONTENT
            Flexible(
              child: (events == null || events.isEmpty)
                  ? _buildEmptyState(isDark) // Ma'lumot yo'q bo'lsa chiqadi
                  : SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  children: events.map((e) {
                    bool isKirdi = e['direction'] == 'Kirdi';
                    String time = e['event_time'].toString().split(' ')[1].substring(0, 5);
                    Color sColor = isKirdi ? Colors.green : const Color(0xFFEF4444);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white.withOpacity(0.03) : Colors.grey.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: sColor.withOpacity(0.15)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                                color: sColor.withOpacity(0.1),
                                shape: BoxShape.circle
                            ),
                            child: Icon(
                                isKirdi ? CupertinoIcons.arrow_down_circle_fill : CupertinoIcons.arrow_up_circle_fill,
                                color: sColor,
                                size: 24
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                    isKirdi ? "Maktabga kirdi" : "Maktabdan chiqdi",
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16,
                                        color: isDark ? Colors.white : Colors.black
                                    )
                                ),
                                Text(
                                    e['device'] ?? "Terminal",
                                    style: const TextStyle(fontSize: 12, color: Colors.grey)
                                ),
                              ],
                            ),
                          ),
                          Text(
                              time,
                              style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 18,
                                  color: sColor
                              )
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Ma'lumot yo'q bo'lganda chiroyli vizual chiqarish uchun vidjet
  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 20),
          Icon(
              CupertinoIcons.doc_text_search,
              size: 80,
              color: Colors.grey.withOpacity(0.5)
          ),
          const SizedBox(height: 20),
          Text(
            "Ma'lumot topilmadi",
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white70 : Colors.black54
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              "Ushbu kunda tizimda hech qanday harakat qayd etilmagan.",
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey[500]
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildLockScreen(bool isDark) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(CupertinoIcons.lock_shield_fill, size: 80, color: Color(0xFFF59E0B)),
            const SizedBox(height: 20),
            const Text("Premium Xizmat", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const Padding(padding: EdgeInsets.all(30), child: Text("Oylik tahlillarni ko'rish uchun obunani faollashtiring.", textAlign: TextAlign.center)),
            ElevatedButton(onPressed: () {}, child: const Text("Faollashtirish")),
          ],
        ),
      ),
    );
  }
}

class PremiumBounce extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const PremiumBounce({super.key, required this.child, this.onTap});
  @override
  State<PremiumBounce> createState() => _PremiumBounceState();
}
class _PremiumBounceState extends State<PremiumBounce> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 100), lowerBound: 0.0, upperBound: 0.05);
  }
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _controller.forward(),
      onTapUp: (_) { _controller.reverse(); widget.onTap?.call(); },
      onTapCancel: () => _controller.reverse(),
      child: ScaleTransition(scale: Tween<double>(begin: 1.0, end: 0.95).animate(_controller), child: widget.child),
    );
  }
}