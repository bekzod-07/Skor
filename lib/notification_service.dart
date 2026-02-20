import 'dart:async';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart'; // MUHIM: Xotirani tekshirish uchun qo'shildi!

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notificationsPlugin = FlutterLocalNotificationsPlugin();

  static Timer? _timer;

  static Future<void> init() async {
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Tashkent'));

    const AndroidInitializationSettings androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings iOSSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const InitializationSettings settings = InitializationSettings(
      android: androidSettings,
      iOS: iOSSettings,
    );

    await _notificationsPlugin.initialize(
      settings,
      onDidReceiveNotificationResponse: (details) {
        debugPrint("Xabarnoma bosildi: ${details.payload}");
      },
    );

    await _notificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  // --- DARHOL XABAR CHIQARISH ---
  static Future<void> showInstantNotification() async {
    const NotificationDetails details = NotificationDetails(
      android: AndroidNotificationDetails(
        'skor_voice_channel_v1',
        'SKOR Ovozli Xabarlar',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        sound: RawResourceAndroidNotificationSound('skor_voice'),
        fullScreenIntent: true,
      ),
      iOS: DarwinNotificationDetails(
        sound: 'skor_voice.mp3',
      ),
    );

    await _notificationsPlugin.show(
        0,
        'SKOR: Maktab nazorati 🔔',
        'Farzandingiz Bekzod Sindarov maktabga keldi.',
        details
    );
  }

  // --- HAR 10 SONIYADA CHIQADIGAN XABAR (AKILLI TAYMER) ---
  static void start10SecondTimer() {
    _timer?.cancel();

    debugPrint("10 soniyalik ovozli taymer ishga tushdi!");

    _timer = Timer.periodic(const Duration(seconds: 1000), (timer) async {
      // 1. Xotiradan foydalanuvchi sozlamasini o'qiymiz
      final prefs = await SharedPreferences.getInstance();

      // 'notifications' kaliti bo'yicha qiymatni olamiz. Agar hali belgilanmagan bo'lsa, default holati true (yoqilgan) bo'ladi
      final isEnabled = prefs.getBool('notifications') ?? true;

      // 2. Agar yoqilgan bo'lsa xabar chiqaramiz, o'chirilgan bo'lsa jim turamiz
      if (isEnabled) {
        await showInstantNotification();
        debugPrint("10 soniya o'tdi: Xabarnoma yuborildi (Sozlama yoqilgan)!");
      } else {
        debugPrint("10 soniya o'tdi: Xabarnomalar Sozlamalardan o'chirilgan, yuborilmadi.");
      }
    });
  }

  static void stopTimer() {
    _timer?.cancel();
    debugPrint("Taymer to'xtatildi.");
  }

  static Future<void> scheduleArrivalNotification() async {
    try {
      final now = tz.TZDateTime.now(tz.local);
      final scheduledDate = now.add(const Duration(seconds: 30));

      await _notificationsPlugin.zonedSchedule(
        1,
        'SKOR: Maktab nazorati 🔔',
        'Farzandingiz Bekzod Sindarov maktabdan chiqdi.',
        scheduledDate,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'skor_voice_schedule_v1',
            'SKOR Ovozli Rejali Xabarlar',
            importance: Importance.max,
            priority: Priority.high,
            playSound: true,
            sound: RawResourceAndroidNotificationSound('skor_voice'),
            fullScreenIntent: true,
          ),
          iOS: DarwinNotificationDetails(
            sound: 'skor_voice.mp3',
          ),
        ),
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
      debugPrint("Ovozli xabarnoma 30 soniyadan keyin chiqishi kerak: $scheduledDate");
    } catch (e) {
      debugPrint("Rejalashtirishda xato: $e");
    }
  }
}