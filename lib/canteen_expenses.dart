import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';

class CanteenExpensesScreen extends StatefulWidget {
  const CanteenExpensesScreen({super.key});

  @override
  State<CanteenExpensesScreen> createState() => _CanteenExpensesScreenState();
}

// Animatsiya uchun SingleTickerProviderStateMixin qo'shildi
class _CanteenExpensesScreenState extends State<CanteenExpensesScreen> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    // 1.5 soniyada kattalashib-kichrayib turuvchi nafas oluvchi (pulse) animatsiya
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // DINAMIK RANGLAR (Dark va Light rejimlar uchun)
    final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1E293B);
    final shadowColor = isDark ? Colors.black.withOpacity(0.4) : const Color(0xFFF97316).withOpacity(0.15);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text(
          'Bufet va Xarajatlar',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
        backgroundColor: Colors.transparent,
        foregroundColor: textColor,
        elevation: 0,
        centerTitle: true,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(30.0),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 50),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(
                  color: shadowColor,
                  blurRadius: 30,
                  offset: const Offset(0, 10),
                )
              ],
              border: Border.all(color: const Color(0xFFF97316).withOpacity(isDark ? 0.3 : 0.1), width: 1.5),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ANIMATSIYALI ICON VA ZAGRUZKA
                SizedBox(
                  height: 140,
                  width: 140,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Aylanib turuvchi zagruzka (Loading)
                      SizedBox(
                        width: 130,
                        height: 130,
                        child: CircularProgressIndicator(
                          color: const Color(0xFFF97316).withOpacity(0.5),
                          strokeWidth: 2,
                        ),
                      ),
                      // Pulsatsiyali kredit karta/bufet ikonkasi
                      ScaleTransition(
                        scale: _pulseAnimation,
                        child: Container(
                          padding: const EdgeInsets.all(25),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFF59E0B), Color(0xFFF97316), Color(0xFFEF4444)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFF97316).withOpacity(0.5),
                                blurRadius: 20,
                                spreadRadius: 5,
                              )
                            ],
                          ),
                          child: const Icon(
                            CupertinoIcons.creditcard_fill,
                            size: 55,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 40),

                // Asosiy xabar
                Text(
                  'Tizim tayyorlanmoqda...',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: textColor,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 16),

                // Qo'shimcha tushuntirish matni
                Text(
                  'Farzandingizning maktabdagi oziq-ovqat xarajatlari, bufetdagi hisob qoldig\'i va kunlik menyu nazorati tez orada to\'liq ishga tushiriladi.\n\nBarcha to\'lovlar endi sizning to\'liq nazoratingizda bo\'ladi!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: isDark ? Colors.grey[400] : Colors.grey[600],
                    height: 1.6,
                    fontWeight: FontWeight.w500,
                  ),
                ),

                const SizedBox(height: 40),

                // Qaytish tugmasi
                SizedBox(
                  width: double.infinity,
                  child: CupertinoButton(
                    color: const Color(0xFFF97316),
                    borderRadius: BorderRadius.circular(16),
                    child: const Text('Tushunarli, ortga', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                    onPressed: () {
                      Navigator.pop(context);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}