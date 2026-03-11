import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

// ============================================================================
// PREMIUM HAFTALIK HISOBOT (TOZALANGAN VERSIYA)
// ============================================================================
class WeeklyAttendanceScreen extends StatefulWidget {
  final String personCode;
  final String childName;
  final bool isPremium;

  const WeeklyAttendanceScreen({
    super.key,
    required this.personCode,
    required this.childName,
    required this.isPremium,
  });

  @override
  State<WeeklyAttendanceScreen> createState() => _WeeklyAttendanceScreenState();
}

class _WeeklyAttendanceScreenState extends State<WeeklyAttendanceScreen> with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  bool _showContent = false;
  Map<String, List<dynamic>> _groupedData = {};

  int _attendedCount = 0;
  int _onTimeCount = 0;
  int _lateCount = 0;
  int _absentCount = 0;

  late AnimationController _fadeController;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));

    if (widget.isPremium) {
      _initDataFlow();
    } else {
      setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _initDataFlow() async {
    final futureData = _fetchWeeklyData();
    await Future.delayed(const Duration(milliseconds: 1000));
    await futureData;

    if (mounted) {
      setState(() {
        _isLoading = false;
        _showContent = true;
      });
      _fadeController.forward();
    }
  }

  String _weekdayNameUz(int weekday) {
    const days = {1: "Dushanba", 2: "Seshanba", 3: "Chorshanba", 4: "Payshanba", 5: "Juma", 6: "Shanba", 7: "Yakshanba"};
    return days[weekday] ?? "";
  }

  String _monthNameUz(int month) {
    const months = {1: "Yan", 2: "Fev", 3: "Mar", 4: "Apr", 5: "May", 6: "Iyun", 7: "Iyul", 8: "Avg", 9: "Sen", 10: "Okt", 11: "Noy", 12: "Dek"};
    return months[month] ?? "";
  }

  Future<void> _fetchWeeklyData() async {
    final prefs = await SharedPreferences.getInstance();
    final String token = prefs.getString('token') ?? 'nlDj7IiLomGjrWCu4SVmPeYaChPjlzrXCvTUrwtb8edOclaxpKeIOmV7RVrw6lT8fFg1cgGCmEr4Q7zv';
    String rawPhone = prefs.getString('phone') ?? '953281507';
    String cleanPhone = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanPhone.startsWith('998')) cleanPhone = cleanPhone.substring(3);

    try {
      final url = 'https://my.skor.uz/api/attendance/week?phone=%2B998$cleanPhone';
      final response = await http.get(
        Uri.parse(url),
        headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final jsonData = json.decode(response.body);
        if (jsonData['status'] == 'ok' && jsonData['data'] != null) {
          final List allData = jsonData['data'];
          final childData = allData.where((e) => e['person_code'].toString() == widget.personCode).toList();

          Map<String, List<dynamic>> grouped = {};
          for (var event in childData) {
            String date = event['event_time'].toString().split(' ')[0];
            if (!grouped.containsKey(date)) grouped[date] = [];
            grouped[date]!.add(event);
          }

          int attended = 0; int onTime = 0; int lateCount = 0; int absent = 0;
          DateTime now = DateTime.now();

          for (int i = 0; i < 7; i++) {
            DateTime checkDate = now.subtract(Duration(days: i));
            String dateStr = DateFormat('yyyy-MM-dd').format(checkDate);
            if (checkDate.weekday == 7) continue;

            if (grouped.containsKey(dateStr)) {
              attended++;
              var dayEvents = grouped[dateStr]!;
              dayEvents.sort((a, b) => a['event_time'].compareTo(b['event_time']));
              var firstIn = dayEvents.firstWhere((e) => e['direction'] == 'Kirdi', orElse: () => null);

              if (firstIn != null) {
                DateTime entryTime = DateTime.parse(firstIn['event_time']);
                if (entryTime.hour > 8 || (entryTime.hour == 8 && entryTime.minute > 0)) {
                  lateCount++;
                } else {
                  onTime++;
                }
              }
            } else {
              absent++;
            }
          }

          var sortedKeys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
          Map<String, List<dynamic>> sortedGrouped = {for (var key in sortedKeys) key: grouped[key]!};

          if (mounted) {
            setState(() {
              _groupedData = sortedGrouped;
              _attendedCount = attended;
              _onTimeCount = onTime;
              _lateCount = lateCount;
              _absentCount = absent;
            });
          }
        }
      }
    } catch (e) {
      debugPrint("API Error: $e");
    }
  }

  void _showDayDetails(DateTime date, List<dynamic> events, bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        // Balandlikni ekran o'lchamiga moslaymiz
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.75,
          minHeight: 200,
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
            Center(
              child: Container(
                width: 40,
                height: 5,
                margin: const EdgeInsets.only(bottom: 24),
                decoration: BoxDecoration(color: Colors.grey.withOpacity(0.3), borderRadius: BorderRadius.circular(10)),
              ),
            ),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFF6366F1).withOpacity(0.15), shape: BoxShape.circle),
                  child: const Icon(CupertinoIcons.calendar, color: Color(0xFF6366F1)),
                ),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("${date.day}-${_monthNameUz(date.month)}", style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: isDark ? Colors.white : Colors.black)),
                    Text(_weekdayNameUz(date.weekday), style: const TextStyle(fontSize: 14, color: Colors.grey, fontWeight: FontWeight.w600)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 24),

            // SKROL BO'LADIGAN QISM
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  children: events.map((e) {
                    bool isEntry = e['direction'] == 'Kirdi';
                    DateTime eTime = DateTime.parse(e['event_time']);
                    String time = DateFormat('HH:mm').format(eTime);
                    bool isLateEntry = isEntry && (eTime.hour > 8 || (eTime.hour == 8 && eTime.minute > 0));
                    Color statusColor = isLateEntry ? const Color(0xFFF59E0B) : (isEntry ? const Color(0xFF10B981) : const Color(0xFFEF4444));

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white.withOpacity(0.03) : Colors.grey.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: statusColor.withOpacity(0.2)),
                      ),
                      child: Row(
                        children: [
                          Icon(isEntry ? CupertinoIcons.arrow_right_to_line_alt : CupertinoIcons.arrow_left_to_line_alt, color: statusColor, size: 20),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(isEntry ? (isLateEntry ? "Kechikib kirdi" : "Maktabga kirdi") : "Maktabdan chiqdi",
                                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: isDark ? Colors.white : Colors.black)),
                                const SizedBox(height: 4),
                                Text(e['device'] ?? "Terminal", style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w500)),
                              ],
                            ),
                          ),
                          Text(time, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: statusColor)),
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
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgGradient = isDark
        ? const LinearGradient(colors: [Color(0xFF0B0F19), Color(0xFF111827)], begin: Alignment.topCenter, end: Alignment.bottomCenter)
        : const LinearGradient(colors: [Color(0xFFF1F5F9), Color(0xFFF8FAFC)], begin: Alignment.topCenter, end: Alignment.bottomCenter);
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: Container(
          decoration: BoxDecoration(gradient: bgGradient),
          child: !widget.isPremium
              ? _buildLockScreen(isDark)
              : SafeArea(
            child: _isLoading
                ? _buildPremiumLoader()
                : Column(
              children: [
                _buildAppBar(textColor, isDark),
                Expanded(
                  child: FadeTransition(
                    opacity: _fadeController,
                    child: RefreshIndicator(
                      color: const Color(0xFF6366F1),
                      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                      onRefresh: () async {
                        await _fetchWeeklyData();
                        setState(() {});
                      },
                      child: ListView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                        children: [
                          if (_attendedCount >= 4) _buildStarBadge(isDark),
                          if (_attendedCount >= 4) const SizedBox(height: 24),

                          Text('Davomat statistikasi', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: textColor, letterSpacing: -0.5)),
                          const SizedBox(height: 16),
                          _buildAttendanceStatsGrid(isDark, textColor),

                          const SizedBox(height: 32),
                          Text('Kunlik tahlil', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: textColor, letterSpacing: -0.5)),
                          const SizedBox(height: 16),

                          ...List.generate(_groupedData.length, (index) {
                            String dateKey = _groupedData.keys.elementAt(index);
                            return _buildDailyCard(DateTime.parse(dateKey), _groupedData[dateKey]!, isDark, textColor);
                          }),
                          const SizedBox(height: 40),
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
              Text('1 Haftalik Tahlil', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: textColor, letterSpacing: -0.5)),
              const SizedBox(height: 2),
              Text(widget.childName, style: TextStyle(fontSize: 12, color: isDark ? Colors.grey[400] : Colors.grey[600], fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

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
                SizedBox(width: 90, height: 90, child: CircularProgressIndicator(color: const Color(0xFF6366F1).withOpacity(0.5), strokeWidth: 3)),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: const Color(0xFF6366F1).withOpacity(0.4), blurRadius: 20, spreadRadius: 5)],
                  ),
                  child: const Icon(CupertinoIcons.calendar, color: Colors.white, size: 30),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStarBadge(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFF97316)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: const Color(0xFFF59E0B).withOpacity(0.4), blurRadius: 25, offset: const Offset(0, 10))],
      ),
      child: Row(
        children: [
          Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle), child: const Icon(CupertinoIcons.star_fill, color: Colors.white, size: 30)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Haftalik Yulduz! 🌟', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
                const SizedBox(height: 4),
                Text('Farzandingiz bu hafta darslarni qoldirmadi va juda faol bo\'ldi.', style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 12, fontWeight: FontWeight.w500)),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildAttendanceStatsGrid(bool isDark, Color textColor) {
    return GridView.count(
      padding: EdgeInsets.zero,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 1.6,
      children: [
        _buildStatBox('Keldi', '$_attendedCount kun', const Color(0xFF10B981), isDark, textColor),
        _buildStatBox('Vaqtida', '$_onTimeCount kun', const Color(0xFF3B82F6), isDark, textColor),
        _buildStatBox('Kechikdi', '$_lateCount marta', const Color(0xFFF59E0B), isDark, textColor),
        _buildStatBox('Kelmadi', '$_absentCount kun', const Color(0xFFEF4444), isDark, textColor),
      ],
    );
  }

  Widget _buildStatBox(String title, String val, Color color, bool isDark, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade200, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(val, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color)),
          const SizedBox(height: 2),
          Text(title, style: TextStyle(fontSize: 12, color: isDark ? Colors.grey[400] : Colors.grey[600], fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildDailyCard(DateTime date, List<dynamic> events, bool isDark, Color textColor) {
    events.sort((a, b) => a['event_time'].compareTo(b['event_time']));
    var firstIn = events.firstWhere((e) => e['direction'] == 'Kirdi', orElse: () => null);
    bool isDayLate = false;
    if (firstIn != null) {
      DateTime dt = DateTime.parse(firstIn['event_time']);
      if (dt.hour > 8 || (dt.hour == 8 && dt.minute > 0)) isDayLate = true;
    }

    return PremiumBounce(
      onTap: () => _showDayDetails(date, events, isDark),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade200, width: 1.5),
        ),
        child: Row(
          children: [
            Container(
              width: 55, height: 55,
              decoration: BoxDecoration(color: (isDayLate ? Colors.orange : Colors.green).withOpacity(0.15), borderRadius: BorderRadius.circular(16)),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(date.day.toString(), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: isDayLate ? Colors.orange : Colors.green)),
                  Text(_monthNameUz(date.month).toUpperCase(), style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: isDayLate ? Colors.orange : Colors.green)),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_weekdayNameUz(date.weekday), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: textColor)),
                  const SizedBox(height: 4),
                  Text(isDayLate ? "Kechikib kelgan" : "Vaqtida kelgan", style: TextStyle(color: isDayLate ? Colors.orange : Colors.grey, fontSize: 12, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            Icon(CupertinoIcons.chevron_right, color: textColor.withOpacity(0.3), size: 16)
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
            Text('Premium xizmat', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: isDark ? Colors.white : Colors.black)),
            const SizedBox(height: 12),
            Text('Haftalik tahlilni ko\'rish uchun Premium obunani faollashtiring.', textAlign: TextAlign.center, style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey[600], fontSize: 15)),
            const SizedBox(height: 40),
            PremiumBounce(
              onTap: (){},
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 18),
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

class PremiumBounce extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  const PremiumBounce({super.key, required this.child, required this.onTap});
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
      onTapDown: (_) => _controller.forward(),
      onTapUp: (_) { _controller.reverse(); widget.onTap(); },
      onTapCancel: () => _controller.reverse(),
      child: Transform.scale(scale: _scale, child: widget.child),
    );
  }
}