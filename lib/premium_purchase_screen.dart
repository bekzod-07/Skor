import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

class PremiumPurchaseScreen extends StatefulWidget {
  final String parentPhone;
  final String childName;
  final String childId;
  final bool initialIsPremium;
  final String? premiumUntil;

  const PremiumPurchaseScreen({
    super.key,
    required this.parentPhone,
    required this.childName,
    required this.childId,
    this.initialIsPremium = false,
    this.premiumUntil,
  });

  @override
  State<PremiumPurchaseScreen> createState() => _PremiumPurchaseScreenState();
}

class _PremiumPurchaseScreenState extends State<PremiumPurchaseScreen> {
  final String apiToken = "nlDj7IiLomGjrWCu4SVmPeYaChPjlzrXCvTUrwtb8edOclaxpKeIOmV7RVrw6lT8fFg1cgGCmEr4Q7zv";
  bool isLoading = false;
  late bool isPremiumActive;
  String? expiryDate;

  @override
  void initState() {
    super.initState();
    isPremiumActive = widget.initialIsPremium;
    expiryDate = widget.premiumUntil;
    if (!isPremiumActive) {
      _checkStatusSilently();
    }
  }

  Future<void> _checkStatusSilently() async {
    try {
      final res = await http.get(Uri.parse("https://randomtest.uz/check_premium?student_id=${widget.childId}"));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data['is_premium'] == true) {
        setState(() {
          isPremiumActive = true;
          expiryDate = DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days: 365)));
        });
      }
    } catch (e) {
      debugPrint("Status check error: $e");
    }
  }

  // TO'G'RILANGAN LAUNCHER FUNKSIYASI
  Future<void> _launchClick() async {
    final String encodedName = Uri.encodeComponent(widget.childName);
    final String query = "service_id=96683&merchant_id=50150&amount=1000.00&transaction_param=${widget.childId}&merchant_trans_id=${widget.childId}&extra_param=$encodedName";

    final Uri appUrl = Uri.parse("clickuz://pay?$query");
    final Uri webUrl = Uri.parse("https://my.click.uz/services/pay?$query");

    try {
      // 1. Avval Click ilovasini ochishga harakat qilamiz
      bool launched = await launchUrl(appUrl, mode: LaunchMode.externalApplication);

      if (!launched) {
        // 2. Agar ilova ochilmasa (False qaytsa), brauzerda ochamiz
        await launchUrl(webUrl, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      // 3. Agar ilova topilmay xato (Exception) bersa ham brauzerga yo'naltiramiz
      debugPrint("App launch failed, trying web: $e");
      await launchUrl(webUrl, mode: LaunchMode.externalApplication);
    }
  }

  Future<bool> _syncWithSkorUz() async {
    try {
      String phone = widget.parentPhone.replaceAll(RegExp(r'[^0-9]'), '');
      if (!phone.startsWith('998')) phone = '998$phone';

      final response = await http.post(
        Uri.parse("https://my.skor.uz/api/parent/child/premium"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $apiToken",
          "Accept": "application/json",
        },
        body: jsonEncode({
          "parent_phone": "+$phone",
          "child_name": widget.childName,
          "pay_source": "bot",
        }),
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      return false;
    }
  }

  Future<void> _verifyPayment() async {
    setState(() => isLoading = true);
    try {
      final checkRes = await http.get(Uri.parse("https://randomtest.uz/check_premium?student_id=${widget.childId}"));
      final checkData = jsonDecode(checkRes.body);

      if (checkRes.statusCode == 200 && checkData['is_premium'] == true) {
        bool isSynced = await _syncWithSkorUz();
        if (isSynced) {
          setState(() {
            isPremiumActive = true;
            expiryDate = DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days: 365)));
          });
          _showSuccessEffect();
        } else {
          _msg("To'lov muvaffaqiyatli, Skor.uz yangilanmadi.");
        }
      } else {
        _msg("To'lov hali amalga oshmagan ⏳");
      }
    } catch (e) {
      _msg("Ulanish xatosi");
    } finally {
      setState(() => isLoading = false);
    }
  }

  void _msg(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t), behavior: SnackBarBehavior.floating));

  void _showSuccessEffect() {
    showCupertinoDialog(
      context: context,
      builder: (c) => CupertinoAlertDialog(
        title: const Text("Tabriklaymiz! ✨"),
        content: const Text("Sizning Premium obunangiz faollashtirildi."),
        actions: [CupertinoDialogAction(child: const Text("OK"), onPressed: () => Navigator.pop(c))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, leading: const BackButton(color: Colors.white)),
      body: AnimatedContainer(
        duration: const Duration(seconds: 1),
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isPremiumActive
                ? [const Color(0xFFD4AF37), const Color(0xFFB8860B)]
                : (isDark ? [const Color(0xFF1a2a6c), Colors.black] : [const Color(0xFF6A11CB), const Color(0xFF2575FC)]),
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    children: [
                      const SizedBox(height: 40),
                      _buildHeaderIcon(),
                      const SizedBox(height: 20),
                      Text(
                        isPremiumActive ? "SIZ PREMIUMDASIZ" : "PREMIUMGA O'TING",
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white),
                      ),
                      const SizedBox(height: 40),
                      _buildInfoCard(isDark),
                    ],
                  ),
                ),
              ),
              _buildBottomAction(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderIcon() {
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.1), shape: BoxShape.circle),
      child: Icon(
        isPremiumActive ? CupertinoIcons.checkmark_seal_fill : Icons.workspace_premium_rounded,
        size: 80,
        color: isPremiumActive ? Colors.white : Colors.amberAccent,
      ),
    );
  }

  Widget _buildInfoCard(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? Colors.black54 : Colors.white,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Column(
        children: [
          _infoRow(CupertinoIcons.person_fill, "O'quvchi", widget.childName, isDark),
          const Divider(height: 30),
          _infoRow(CupertinoIcons.barcode, "Student ID", widget.childId, isDark),
          const Divider(height: 30),
          _infoRow(
            isPremiumActive ? CupertinoIcons.calendar : CupertinoIcons.money_dollar_circle_fill,
            isPremiumActive ? "Muddati" : "Narxi",
            isPremiumActive ? (expiryDate ?? "365 kun") : "1 000 so'm / yil",
            isDark,
            isBold: true,
            color: isPremiumActive ? Colors.orange : Colors.blue,
          ),
        ],
      ),
    );
  }

  Widget _buildBottomAction() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          if (isLoading) const CircularProgressIndicator(color: Colors.white),
          const SizedBox(height: 15),
          if (!isPremiumActive) ...[
            ElevatedButton(
              onPressed: isLoading ? null : _launchClick,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 60),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
              child: const Text("CLICK BILAN TO'LASH", style: TextStyle(color: Color(0xFF007AFF), fontWeight: FontWeight.bold)),
            ),
            CupertinoButton(
              onPressed: isLoading ? null : _verifyPayment,
              child: const Text("To'lovni tasdiqlash", style: TextStyle(color: Colors.white)),
            ),
          ] else
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black.withOpacity(0.3),
                minimumSize: const Size(double.infinity, 60),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
              child: const Text("YOPISH", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value, bool isDark, {bool isBold = false, Color? color}) {
    return Row(
      children: [
        Icon(icon, size: 20, color: color ?? Colors.grey),
        const SizedBox(width: 15),
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 14)),
        const Spacer(),
        Text(value, style: TextStyle(fontWeight: isBold ? FontWeight.bold : FontWeight.w600, color: isDark ? Colors.white : Colors.black87, fontSize: 15)),
      ],
    );
  }
}