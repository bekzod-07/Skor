import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

// ============================================================================
// PREMIUM BUGUNGI HOLAT EKRANI (EDTECH STARTUP LEVEL)
// ============================================================================
class TodayAttendanceScreen extends StatefulWidget {
  final String personCode;
  final String childName;

  const TodayAttendanceScreen({super.key, required this.personCode, required this.childName});

  @override
  State<TodayAttendanceScreen> createState() => _TodayAttendanceScreenState();
}

class _TodayAttendanceScreenState extends State<TodayAttendanceScreen> with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  List<dynamic> _todayEvents = [];
  String firstIn = '--:--';
  String lastOut = '--:--';
  String checkInDevice = 'Asosiy terminal';
  bool isLate = false;

  late AnimationController _fadeController;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    _initDataFlow();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  // Aqlli yuklash: Oldin animatsiya (loader), keyin data.
  Future<void> _initDataFlow() async {
    final futureData = _fetchTodayEvents();

    // Premium Loader ko'rinib turishi uchun
    await Future.delayed(const Duration(milliseconds: 1000));
    await futureData;

    if (mounted) {
      setState(() {
        _isLoading = false;
      });
      _fadeController.forward();
    }
  }

  bool _checkIfLate(String timeStr) {
    if (timeStr == '--:--' || timeStr.isEmpty) return false;
    try {
      List<String> parts = timeStr.split(':');
      int h = int.parse(parts[0]);
      int m = int.parse(parts[1]);
      return (h > 8 || (h == 8 && m > 0));
    } catch (e) {
      return false;
    }
  }

  Future<void> _fetchTodayEvents() async {
    final prefs = await SharedPreferences.getInstance();
    final String token = prefs.getString('token') ?? 'nlDj7IiLomGjrWCu4SVmPeYaChPjlzrXCvTUrwtb8edOclaxpKeIOmV7RVrw6lT8fFg1cgGCmEr4Q7zv';
    String rawPhone = prefs.getString('phone') ?? '953281507';
    String cleanPhone = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanPhone.startsWith('998')) cleanPhone = cleanPhone.substring(3);

    final String todayDateStr = DateFormat('yyyy-MM-dd').format(DateTime.now());

    try {
      final profileUrl = 'https://my.skor.uz/api/bot/profile-by-phone?phone=$cleanPhone';
      final profileRes = await http.get(Uri.parse(profileUrl), headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'});

      if (profileRes.statusCode == 200) {
        final profileData = json.decode(profileRes.body);
        if (profileData['status'] == 'ok') {
          List children = profileData['children'] ?? [];
          var currentChild = children.firstWhere((c) => c['person_code'].toString() == widget.personCode, orElse: () => null);

          if (currentChild != null && currentChild['today'] != null) {
            var todayMap = currentChild['today'];
            if (todayMap['check_in'] != null) {
              if (todayMap['check_in'] is Map) {
                firstIn = todayMap['check_in']['time']?.toString() ?? '--:--';
                checkInDevice = todayMap['check_in']['device']?.toString() ?? 'Terminal';
              } else {
                firstIn = todayMap['check_in'].toString();
              }
              isLate = _checkIfLate(firstIn);
            }
            if (todayMap['check_out'] != null) {
              if (todayMap['check_out'] is Map) {
                lastOut = todayMap['check_out']['time']?.toString() ?? '--:--';
              } else {
                lastOut = todayMap['check_out'].toString();
              }
            }
          }
        }
      }

      final String historyUrl = 'https://my.skor.uz/api/attendance/week?phone=%2B998$cleanPhone';
      final response = await http.get(Uri.parse(historyUrl), headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'});

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'ok' && data['data'] != null) {
          List<dynamic> allEvents = data['data'];
          _todayEvents = allEvents.where((event) => event['person_code'].toString() == widget.personCode && event['event_time'].toString().startsWith(todayDateStr)).toList();
          _todayEvents.sort((a, b) => a['event_time'].compareTo(b['event_time']));
        }
      }

      if (_todayEvents.isEmpty && firstIn != '--:--') {
        _todayEvents.add({'event_time': '$todayDateStr $firstIn', 'direction': 'Kirdi', 'device': checkInDevice});
        if (lastOut != '--:--') _todayEvents.add({'event_time': '$todayDateStr $lastOut', 'direction': 'Chiqdi', 'device': checkInDevice});
      }
    } catch (e) {
      debugPrint("Today Screen Error: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Premium Background Gradient
    final bgGradient = isDark
        ? const LinearGradient(colors: [Color(0xFF0B0F19), Color(0xFF111827)], begin: Alignment.topCenter, end: Alignment.bottomCenter)
        : const LinearGradient(colors: [Color(0xFFF1F5F9), Color(0xFFF8FAFC)], begin: Alignment.topCenter, end: Alignment.bottomCenter);

    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: Container(
          decoration: BoxDecoration(gradient: bgGradient),
          child: SafeArea(
            child: _isLoading
                ? _buildPremiumLoader(isDark)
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
                        await _fetchTodayEvents();
                        setState(() {});
                      },
                      child: ListView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                        children: [
                          const SizedBox(height: 10),
                          Text('Asosiy ko\'rsatkichlar', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: textColor, letterSpacing: -0.5)),
                          const SizedBox(height: 16),
                          _buildSummaryHeader(isDark),

                          const SizedBox(height: 35),
                          Text('Xronologiya', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: textColor, letterSpacing: -0.5)),
                          const SizedBox(height: 16),
                          if (_todayEvents.isEmpty)
                            _buildEmptyState(isDark)
                          else
                            _buildPremiumTimeline(isDark, textColor),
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

  // ============================================================================
  // TARKIBIY QISMLAR (WIDGETS)
  // ============================================================================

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
              Text('Bugungi Holat', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: textColor, letterSpacing: -0.5)),
              const SizedBox(height: 2),
              Text(widget.childName, style: TextStyle(fontSize: 12, color: isDark ? Colors.grey[400] : Colors.grey[600], fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(width: 48), // Balansni ushlab turish uchun
        ],
      ),
    );
  }

  // PREMIUM LOADER
  Widget _buildPremiumLoader(bool isDark) {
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
                SizedBox(
                  width: 90, height: 90,
                  child: CircularProgressIndicator(color: const Color(0xFF6366F1).withOpacity(0.5), strokeWidth: 3),
                ),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: const Color(0xFF6366F1).withOpacity(0.4), blurRadius: 20, spreadRadius: 5)],
                  ),
                  child: const Icon(CupertinoIcons.book_fill, color: Colors.white, size: 30),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // DAVOMAT HEADER
  Widget _buildSummaryHeader(bool isDark) {
    return Row(
      children: [
        Expanded(child: _buildStatCard(isLate ? 'Kechikdi' : 'Kirdi', firstIn, isLate ? CupertinoIcons.exclamationmark_circle_fill : CupertinoIcons.arrow_down_circle_fill, isLate ? const [Color(0xFFF59E0B), Color(0xFFD97706)] : const [Color(0xFF10B981), Color(0xFF059669)], isDark)),
        const SizedBox(width: 12),
        Expanded(child: _buildStatCard('Chiqdi', lastOut, CupertinoIcons.arrow_up_circle_fill, const [Color(0xFFEF4444), Color(0xFFE11D48)], isDark)),
        const SizedBox(width: 12),
        Expanded(child: _buildStatCard('Harakat', '${_todayEvents.length}', CupertinoIcons.arrow_2_circlepath, const [Color(0xFF6366F1), Color(0xFF4F46E5)], isDark)),
      ],
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, List<Color> gradient, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade200, width: 1.5),
        boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 15, offset: const Offset(0, 5))],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: gradient[0].withOpacity(0.15), shape: BoxShape.circle),
            child: ShaderMask(
              shaderCallback: (bounds) => LinearGradient(colors: gradient, begin: Alignment.topLeft, end: Alignment.bottomRight).createShader(bounds),
              child: Icon(icon, color: Colors.white, size: 22),
            ),
          ),
          const SizedBox(height: 12),
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: isDark ? Colors.white : const Color(0xFF1E293B), letterSpacing: -0.5)),
          const SizedBox(height: 2),
          Text(title, style: TextStyle(fontSize: 11, color: isDark ? Colors.grey[400] : Colors.grey[600], fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  // ============================================================================
  // YAP-YANGI PREMIUM XRONOLOGIYA (PRO TIMELINE)
  // ============================================================================
  Widget _buildPremiumTimeline(bool isDark, Color textColor) {
    return Column(
      children: List.generate(_todayEvents.length, (index) {
        final event = _todayEvents[index];
        String timeStr = event['event_time']?.toString() ?? '';
        String fullTime = timeStr.contains(' ') ? timeStr.split(' ')[1] : timeStr;
        String time = fullTime.substring(0, 5);

        bool isEntry = event['direction'] == 'Kirdi';
        bool lateThisRow = isEntry && index == 0 && _checkIfLate(time);

        return _buildPremiumTimelineItem(
          time: time,
          title: isEntry ? (lateThisRow ? 'Kechikib kirdi' : 'Maktabga kirdi') : 'Maktabdan chiqdi',
          subtitle: event['device'] ?? 'Asosiy terminal',
          isEntry: isEntry,
          isLate: lateThisRow,
          textColor: textColor,
          isLast: index == _todayEvents.length - 1,
          isDark: isDark,
        );
      }),
    );
  }

  Widget _buildPremiumTimelineItem({
    required String time,
    required String title,
    required String subtitle,
    required bool isEntry,
    required bool isLate,
    required Color textColor,
    required bool isLast,
    required bool isDark
  }) {
    // Holatga qarab rang tanlash
    final Color statusColor = isLate ? const Color(0xFFF59E0B) : (isEntry ? const Color(0xFF10B981) : const Color(0xFFEF4444));
    final Color softBgColor = statusColor.withOpacity(isDark ? 0.15 : 0.08);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch, // Chiziq butun bo'yga tortilishi uchun
        children: [
          // 1. SOAT QISMI
          SizedBox(
            width: 55,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const SizedBox(height: 18), // Nuqta bilan tekislash uchun
                Text(time, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: textColor)),
              ],
            ),
          ),
          const SizedBox(width: 16),

          // 2. NUQTA VA CHIZIQ QISMI
          Column(
            children: [
              const SizedBox(height: 20),
              // Yonib turuvchi nuqta (Glow Dot)
              Container(
                width: 14, height: 14,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: statusColor.withOpacity(0.6), blurRadius: 8)],
                  border: Border.all(color: isDark ? const Color(0xFF0B0F19) : const Color(0xFFF8FAFC), width: 2),
                ),
              ),
              // Agar oxirgisi bo'lmasa, pastga chiziq tortamiz
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [statusColor.withOpacity(0.5), isDark ? Colors.white10 : Colors.black12],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 16),

          // 3. MA'LUMOT KARTASI (Premium Card)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 20.0), // Kartalar orasidagi ochiq joy
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: statusColor.withOpacity(isDark ? 0.3 : 0.4), width: 1.5),
                  boxShadow: [BoxShadow(color: softBgColor, blurRadius: 15, offset: const Offset(0, 5))],
                ),
                child: Row(
                  children: [
                    // Karta ichidagi ikonka
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: softBgColor, shape: BoxShape.circle),
                      child: Icon(
                        isEntry ? CupertinoIcons.arrow_right_to_line_alt : CupertinoIcons.arrow_left_to_line_alt,
                        color: statusColor,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 14),
                    // Matnlar
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: textColor, letterSpacing: -0.3)),
                          const SizedBox(height: 4),
                          Text(subtitle, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: isDark ? Colors.grey[400] : Colors.grey[600])),
                        ],
                      ),
                    )
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(50),
      decoration: BoxDecoration(color: isDark ? const Color(0xFF1E293B) : Colors.white, borderRadius: BorderRadius.circular(32), border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade200, width: 1.5)),
      child: Column(
        children: [
          Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.03), shape: BoxShape.circle), child: Icon(CupertinoIcons.doc_text_search, size: 50, color: isDark ? Colors.grey[600] : Colors.grey[400])),
          const SizedBox(height: 20),
          Text('Ma\'lumot yo\'q', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: isDark ? Colors.white : Colors.black)),
          const SizedBox(height: 8),
          Text('Bugun farzandingiz davomati qayd etilmagan.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: isDark ? Colors.grey[500] : Colors.grey[600], fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

// Bouncing Animatsiya uchun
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
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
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