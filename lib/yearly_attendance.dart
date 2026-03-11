import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

// ============================================================================
// PREMIUM YILLIK HISOBOT (FINAL PRO VERSION)
// RANG VA BOSISH REAKSIYALARI TO'G'RILANDI
// ============================================================================
class YearlyAttendanceScreen extends StatefulWidget {
  final String personCode;
  final String childName;
  final bool isPremium;

  const YearlyAttendanceScreen({
    super.key,
    required this.personCode,
    required this.childName,
    required this.isPremium,
  });

  @override
  State<YearlyAttendanceScreen> createState() => _YearlyAttendanceScreenState();
}

class _YearlyAttendanceScreenState extends State<YearlyAttendanceScreen> with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  Map<String, List<dynamic>> _yearlyGroupedData = {};

  final List<String> studyMonths = ['Sentabr', 'Oktabr', 'Noyabr', 'Dekabr', 'Yanvar', 'Fevral', 'Mart', 'Aprel', 'May'];
  final Map<int, int> monthIndexToReal = {0: 9, 1: 10, 2: 11, 3: 12, 4: 1, 5: 2, 6: 3, 7: 4, 8: 5};

  int selectedIdx = 0;
  int _totalDays = 0;
  int _lateCount = 0;
  double _attendanceRate = 0.0;

  late AnimationController _fadeController;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _setCurrentMonth();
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

  void _setCurrentMonth() {
    int currentMonth = DateTime.now().month;
    monthIndexToReal.forEach((index, realMonth) {
      if (realMonth == currentMonth) selectedIdx = index;
    });
  }

  Future<void> _initDataFlow() async {
    final futureData = _fetchYearlyData();
    await Future.delayed(const Duration(milliseconds: 1000));
    await futureData;
    if (mounted) {
      setState(() => _isLoading = false);
      _fadeController.forward();
    }
  }

  bool _isActualStudyDay(int month, int day) {
    if (month == 9 && day < 3) return false;
    if (month == 5 && day > 25) return false;
    if (month == 11 && day >= 2 && day <= 7) return false;
    if (month == 12 && day >= 29) return false;
    if (month == 1 && day <= 11) return false;
    if (month == 3 && day >= 20 && day <= 28) return false;
    return true;
  }

  String _getUzWeekday(int weekday) {
    const days = {1: "Dushanba", 2: "Seshanba", 3: "Chorshanba", 4: "Payshanba", 5: "Juma", 6: "Shanba", 7: "Yakshanba"};
    return days[weekday] ?? "";
  }

  String _getUzMonth(int month) {
    const months = {1: "Yanvar", 2: "Fevral", 3: "Mart", 4: "Aprel", 5: "May", 6: "Iyun", 7: "Iyul", 8: "Avgust", 9: "Sentabr", 10: "Oktabr", 11: "Noyabr", 12: "Dekabr"};
    return months[month] ?? "";
  }

  Future<void> _fetchYearlyData() async {
    final prefs = await SharedPreferences.getInstance();
    final String token = prefs.getString('token') ?? 'nlDj7IiLomGjrWCu4SVmPeYaChPjlzrXCvTUrwtb8edOclaxpKeIOmV7RVrw6lT8fFg1cgGCmEr4Q7zv';
    String rawPhone = prefs.getString('phone') ?? '953281507';
    String cleanPhone = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (!cleanPhone.startsWith('998')) cleanPhone = '998$cleanPhone';

    try {
      final url = 'https://my.skor.uz/api/attendance/year?phone=%2B$cleanPhone';
      final response = await http.get(Uri.parse(url), headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'});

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

        int temporaryLateCount = 0;
        grouped.forEach((date, events) {
          events.sort((a, b) => a['event_time'].compareTo(b['event_time']));
          var firstIn = events.firstWhere((e) => e['direction'] == 'Kirdi', orElse: () => null);
          if (firstIn != null) {
            String fullTime = firstIn['event_time'].toString().split(' ')[1];
            int h = int.parse(fullTime.split(':')[0]);
            int m = int.parse(fullTime.split(':')[1]);
            if (h > 8 || (h == 8 && m > 0)) temporaryLateCount++;
          }
        });

        if (mounted) {
          setState(() {
            _yearlyGroupedData = grouped;
            _totalDays = grouped.length;
            _lateCount = temporaryLateCount;
            _attendanceRate = (_totalDays / 175).clamp(0.0, 1.0);
          });
        }
      }
    } catch (e) {
      debugPrint("Yearly Fetch Error: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgGradient = isDark
        ? const LinearGradient(colors: [Color(0xFF0B0F19), Color(0xFF111827)], begin: Alignment.topCenter, end: Alignment.bottomCenter)
        : const LinearGradient(colors: [Color(0xFFF8FAFC), Color(0xFFF1F5F9)], begin: Alignment.topCenter, end: Alignment.bottomCenter);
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
                : FadeTransition(
              opacity: _fadeController,
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  _buildHeader(textColor, isDark),
                  _buildStudyProgressCard(isDark),
                  _buildMonthlyTabs(isDark),
                  _buildAttendanceGrid(isDark, textColor),
                  const SliverToBoxAdapter(child: SizedBox(height: 50)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPremiumLoader() {
    return Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.8, end: 1.2),
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeInOutSine,
        builder: (context, scale, child) => Transform.scale(
          scale: scale,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(colors: [Color(0xFF6D28D9), Color(0xFF4F46E5)]),
              boxShadow: [BoxShadow(color: const Color(0xFF6D28D9).withOpacity(0.4), blurRadius: 30, spreadRadius: 5)],
            ),
            child: const Icon(CupertinoIcons.book_fill, color: Colors.white, size: 40),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(Color textColor, bool isDark) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            PremiumBouncingButton(
              onTap: () => Navigator.pop(context),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: isDark ? Colors.white10 : Colors.black12, shape: BoxShape.circle),
                child: Icon(CupertinoIcons.back, color: textColor),
              ),
            ),
            Column(
              children: [
                Text('Yillik Tahlil', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: textColor, letterSpacing: -0.5)),
                Text(widget.childName, style: TextStyle(fontSize: 12, color: isDark ? Colors.grey[400] : Colors.grey[600], fontWeight: FontWeight.w600)),
              ],
            ),
            const SizedBox(width: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildStudyProgressCard(bool isDark) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)], begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(32),
            boxShadow: [BoxShadow(color: const Color(0xFF4F46E5).withOpacity(0.3), blurRadius: 25, offset: const Offset(0, 10))],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('O\'quv yili natijasi', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
                  Text('${(_attendanceRate * 100).toInt()}%', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 24)),
                ],
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: _attendanceRate,
                  minHeight: 10,
                  backgroundColor: Colors.white.withOpacity(0.2),
                  valueColor: const AlwaysStoppedAnimation(Colors.white),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _summaryMiniStat("$_totalDays", "Kelgan", Colors.greenAccent),
                  _summaryMiniStat("$_lateCount", "Kechikkan", Colors.orangeAccent),
                  _summaryMiniStat("175", "Jami kun", Colors.white70),
                ],
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryMiniStat(String val, String label, Color col) {
    return Column(
      children: [
        Text(val, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: col)),
        Text(label, style: TextStyle(fontSize: 10, color: col.withOpacity(0.7), fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildMonthlyTabs(bool isDark) {
    return SliverToBoxAdapter(
      child: SizedBox(
        height: 50,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 15),
          itemCount: studyMonths.length,
          itemBuilder: (context, index) {
            bool isSelected = selectedIdx == index;
            return GestureDetector(
              onTap: () => setState(() => selectedIdx = index),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF4F46E5) : (isDark ? Colors.white.withOpacity(0.05) : Colors.white),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: isSelected ? [BoxShadow(color: const Color(0xFF4F46E5).withOpacity(0.3), blurRadius: 10)] : [],
                ),
                child: Center(
                  child: Text(studyMonths[index], style: TextStyle(color: isSelected ? Colors.white : Colors.grey, fontWeight: FontWeight.bold, fontSize: 13)),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildAttendanceGrid(bool isDark, Color textColor) {
    int realMonth = monthIndexToReal[selectedIdx]!;
    int realYear = (realMonth >= 9) ? 2025 : 2026;
    final firstDay = DateTime(realYear, realMonth, 1);
    final daysCount = DateTime(realYear, realMonth + 1, 0).day;
    final startOffset = firstDay.weekday - 1;
    final now = DateTime.now();

    return SliverPadding(
      padding: const EdgeInsets.all(20),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, mainAxisSpacing: 10, crossAxisSpacing: 10),
        delegate: SliverChildBuilderDelegate((context, index) {
          if (index < startOffset) return const SizedBox();
          int day = index - startOffset + 1;
          String dateKey = "$realYear-${realMonth.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}";
          DateTime dateObj = DateTime(realYear, realMonth, day);

          bool isStudyDay = _isActualStudyDay(realMonth, day);
          bool wasPresent = _yearlyGroupedData.containsKey(dateKey);
          bool isSunday = dateObj.weekday == 7;
          bool isBeforeToday = dateObj.isBefore(DateTime(now.year, now.month, now.day).add(const Duration(days: 1))); // Bugunni ham o'z ichiga oladi

          bool dayLate = false;
          if (wasPresent) {
            var dayEvents = _yearlyGroupedData[dateKey]!;
            dayEvents.sort((a,b) => a['event_time'].compareTo(b['event_time']));
            var firstIn = dayEvents.firstWhere((e) => e['direction'] == 'Kirdi', orElse: () => null);
            if (firstIn != null) {
              String t = firstIn['event_time'].toString().split(' ')[1];
              if (int.parse(t.split(':')[0]) > 8 || (int.parse(t.split(':')[0]) == 8 && int.parse(t.split(':')[1]) > 0)) dayLate = true;
            }
          }

          // --- RANG VA HOLAT MANTIQI (YANGILANGAN) ---
          Color boxColor = isDark ? Colors.white.withOpacity(0.02) : Colors.grey.withOpacity(0.05); // Default fon
          Color txtColor = isDark ? Colors.white.withOpacity(0.3) : Colors.grey.withOpacity(0.4); // Default matn
          bool isTapEnabled = false;

          if (wasPresent) {
            // KELGAN (Yashil yoki Sariq)
            boxColor = dayLate ? Colors.orange.withOpacity(0.15) : Colors.green.withOpacity(0.15);
            txtColor = dayLate ? Colors.orange : Colors.green;
            isTapEnabled = true;
          } else if (isStudyDay && !isSunday && isBeforeToday) {
            // KELMAGAN (Yumshoq Qizil)
            boxColor = const Color(0xFFEF4444).withOpacity(isDark ? 0.2 : 0.1);
            txtColor = const Color(0xFFEF4444);
            isTapEnabled = true;
          } else if (isSunday && isBeforeToday) {
            // YAKSHANBA (Ko'kimtir/Kulrang) - O'tgan yakshanbalar uchun
            boxColor = isDark ? const Color(0xFF3B82F6).withOpacity(0.1) : const Color(0xFF3B82F6).withOpacity(0.05);
            txtColor = isDark ? const Color(0xFF60A5FA) : const Color(0xFF3B82F6);
            isTapEnabled = true;
          } else if (!isBeforeToday) {
            // KELAJAK KUNLAR (Xira)
            txtColor = isDark ? Colors.white.withOpacity(0.1) : Colors.grey.withOpacity(0.2);
          }


          return PremiumBouncingButton(
            onTap: isTapEnabled ? () => _showDetailedStatus(dateObj, wasPresent, isSunday, isStudyDay && !wasPresent && !isSunday, isDark) : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              decoration: BoxDecoration(
                color: boxColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: boxColor != (isDark ? Colors.white.withOpacity(0.02) : Colors.grey.withOpacity(0.05)) ? txtColor.withOpacity(0.4) : Colors.transparent, width: 1.5),
              ),
              child: Center(
                child: Text(day.toString(), style: TextStyle(fontWeight: FontWeight.w900, color: txtColor)),
              ),
            ),
          );
        }, childCount: daysCount + startOffset),
      ),
    );
  }

  // --- PRO MODAL SHEET ---
  // --- PRO MODAL SHEET (BUZILMAYDIGAN VERSIYA) ---
  void _showDetailedStatus(DateTime date, bool wasPresent, bool isSunday, bool isAbsent, bool isDark) {
    String dateStr = "${date.day}-${_getUzMonth(date.month)}, ${_getUzWeekday(date.weekday)}";
    String dateKey = "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          // Modal oyna balandligi juda kichik bo'lib qolmasligi uchun minHeight beramiz
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.75,
            minHeight: 380,
          ),
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 30),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(40)),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 40)],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min, // Kontentga qarab o'sadi
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Tepadagi chiziqcha
              Container(
                width: 40,
                height: 5,
                margin: const EdgeInsets.only(bottom: 24),
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),

              // SANA HEADER
              Text(
                dateStr,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 25),

              // ASOSIY QISM (Scrollable)
              Flexible(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    children: [
                      if (isSunday)
                        _buildStatusInfo(
                            CupertinoIcons.moon_stars_fill,
                            Colors.blue,
                            "Dam olish kuni",
                            "Bugun maktabda darslar mavjud emas. Farzandingiz bilan mazmunli vaqt o'tkazing.",
                            isDark
                        ),

                      if (isAbsent && !isSunday)
                        _buildStatusInfo(
                            CupertinoIcons.xmark_circle_fill,
                            const Color(0xFFEF4444),
                            "Maktabga kelmagan",
                            "Ushbu o'quv kunida farzandingiz davomati qayd etilmadi. Sababini aniqlashtiring.",
                            isDark
                        ),

                      if (wasPresent) ...[
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: EdgeInsets.only(left: 4, bottom: 15),
                            child: Text(
                              "KUNLIK HARAKATLAR",
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.grey,
                                  letterSpacing: 1.2
                              ),
                            ),
                          ),
                        ),
                        ..._yearlyGroupedData[dateKey]!.map((e) {
                          bool isEntry = e['direction'] == 'Kirdi';
                          String fullTime = e['event_time'].toString().split(' ')[1];
                          int h = int.parse(fullTime.split(':')[0]);
                          int m = int.parse(fullTime.split(':')[1]);
                          bool isLate = isEntry && (h > 8 || (h == 8 && m > 0));

                          Color statusColor = isLate ? Colors.orange : (isEntry ? Colors.green : const Color(0xFFEF4444));

                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white.withOpacity(0.03) : Colors.grey.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: statusColor.withOpacity(0.2)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                      color: statusColor.withOpacity(0.1),
                                      shape: BoxShape.circle
                                  ),
                                  child: Icon(
                                    isEntry ? CupertinoIcons.arrow_right_circle_fill : CupertinoIcons.arrow_left_circle_fill,
                                    color: statusColor,
                                    size: 24,
                                  ),
                                ),
                                const SizedBox(width: 15),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isEntry ? (isLate ? "Kechikib kirdi" : "Maktabga kirdi") : "Maktabdan chiqdi",
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                            color: isDark ? Colors.white : Colors.black
                                        ),
                                      ),
                                      Text(
                                        e['device'] ?? "Terminal",
                                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  fullTime.substring(0, 5),
                                  style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 18,
                                      color: statusColor
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
  Widget _buildStatusInfo(IconData icon, Color color, String title, String sub, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(30)),
      child: Column(
        children: [
          Icon(icon, color: color, size: 60),
          const SizedBox(height: 20),
          Text(title, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color)),
          const SizedBox(height: 12),
          Text(sub, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: isDark ? Colors.grey[400] : Colors.grey[600], height: 1.5, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  Widget _buildLockScreen(bool isDark) {
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final bgColor = isDark ? const Color(0xFF0B0F19) : const Color(0xFFF8FAFC);

    return Scaffold(
      backgroundColor: bgColor,
      body: Stack(
        alignment: Alignment.center,
        children: [
          // 1. Orqa fondagi harakatlanuvchi nur (Glow effect)
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(seconds: 10),
            builder: (context, value, child) {
              return Transform.rotate(
                angle: value * 2 * 3.1415,
                child: Container(
                  width: 500,
                  height: 500,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        const Color(0xFF4F46E5).withOpacity(0.12),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              );
            },
          ),

          // 2. Orqaga qaytish tugmasi
          Positioned(
            top: 40,
            left: 15,
            child: SafeArea(
              child: PremiumBouncingButton(
                onTap: () => Navigator.pop(context),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white10 : Colors.black12,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(CupertinoIcons.back, color: textColor, size: 22),
                ),
              ),
            ),
          ),

          // 3. ASOSIY KONTENT (Xatosiz skrol)
          SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 60),

                // O'rta qism skrol bo'ladi (Overflow xatosi endi chiqmaydi)
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 40),
                    child: Column(
                      children: [
                        // Nafas oluvchi effektli ikonka
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.95, end: 1.05),
                          duration: const Duration(milliseconds: 2000),
                          curve: Curves.easeInOutSine,
                          builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
                          child: Container(
                            padding: const EdgeInsets.all(25),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFF4F46E5).withOpacity(0.1),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF4F46E5).withOpacity(0.2),
                                  blurRadius: 30,
                                ),
                              ],
                            ),
                            child: const Icon(
                              CupertinoIcons.star_circle_fill,
                              size: 70,
                              color: Color(0xFF4F46E5),
                            ),
                          ),
                        ),
                        const SizedBox(height: 30),

                        Text(
                          'Premium Imkoniyat',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                            color: textColor,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 15),
                        Text(
                          'Farzandingizning yillik davomat tahlili va grafiklarini ochish uchun obunani faollashtiring.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            color: isDark ? Colors.grey[400] : Colors.grey[600],
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 35),

                        // IMKONIYATLAR (Ikonka nomlari Flutter versiyasiga moslandi)
                        _buildModernFeature(CupertinoIcons.graph_circle, "Yillik statistik grafiklar", isDark),
                        _buildModernFeature(CupertinoIcons.doc_text, "PDF hisobotlarni yuklash", isDark),
                        _buildModernFeature(CupertinoIcons.infinite, "Cheksiz arxiv ma'lumotlari", isDark),
                        _buildModernFeature(CupertinoIcons.bell, "Maxsus bildirishnomalar", isDark), // bell_badge o'rniga
                        _buildModernFeature(CupertinoIcons.shield_fill, "Xavfsiz va tezkor kirish", isDark), // shield_check o'rniga

                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),

                // 4. Pastki qism: Faollashtirish tugmasi (Qotirilgan)
                Padding(
                  padding: const EdgeInsets.fromLTRB(30, 10, 30, 20),
                  child: SizedBox(
                    width: double.infinity,
                    child: PremiumBouncingButton(
                      onTap: () {
                        // To'lov mantiqi shu yerda
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
                          ),
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF4F46E5).withOpacity(0.4),
                              blurRadius: 15,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: const Center(
                          child: Text(
                            "HOZIR FAOLLASHTIRISH",
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                              letterSpacing: 0.8,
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
        ],
      ),
    );
  }

  Widget _buildModernFeature(IconData icon, String title, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF4F46E5), size: 24),
          const SizedBox(width: 15),
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white70 : Colors.black87,
            ),
          ),
        ],
      ),
    );
  }


}

// ============================================================================
// BOUNCING BUTTON WIDGET
// ============================================================================
class PremiumBouncingButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const PremiumBouncingButton({super.key, required this.child, this.onTap});

  @override
  State<PremiumBouncingButton> createState() => _PremiumBouncingButtonState();
}

class _PremiumBouncingButtonState extends State<PremiumBouncingButton> with SingleTickerProviderStateMixin {
  late double _scale;
  late AnimationController _controller;

  @override
  void initState() {
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 100), lowerBound: 0.0, upperBound: 0.05)..addListener(() => setState(() {}));
    super.initState();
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
      onTapDown: (_) => widget.onTap != null ? _controller.forward() : null,
      onTapUp: (_) {
        _controller.reverse();
        if (widget.onTap != null) widget.onTap!();
      },
      onTapCancel: () => _controller.reverse(),
      child: Transform.scale(scale: _scale, child: widget.child),
    );
  }
}