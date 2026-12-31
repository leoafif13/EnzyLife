import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../models/user_routine.dart';

class ScheduleReminderSummary {
  final int scheduledCount;
  final DateTime? nextScheduledTime;
  final bool usedExactAlarm;

  const ScheduleReminderSummary({
    required this.scheduledCount,
    this.nextScheduledTime,
    this.usedExactAlarm = true,
  });
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  static bool _isInitialized = false;
  static void Function(String? payload)? onNotificationTap;

  /// Inisialisasi service notifikasi lokal
  static Future<void> init() async {
    if (_isInitialized) return;

    try {
      // Inisialisasi basis data zona waktu & atur zona waktu lokal perangkat
      tz.initializeTimeZones();
      _configureLocalTimeZone();

      // Android settings
      const AndroidInitializationSettings androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');

      // iOS settings
      const DarwinInitializationSettings iosSettings =
          DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );

      const InitializationSettings initSettings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );

      await _notificationsPlugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          debugPrint('Notification clicked: ${response.payload}');
          onNotificationTap?.call(response.payload);
        },
      );

      // Buat Android Notification Channel secara eksplisit
      if (!kIsWeb && Platform.isAndroid) {
        final androidImplementation = _notificationsPlugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();

        const routineChannel = AndroidNotificationChannel(
          'enzylife_routine_channel',
          'Pengingat Rutinitas Eco Enzyme',
          description:
              'Notifikasi pengingat jadwal pemakaian Eco Enzyme harian & mingguan.',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
        );
        await androidImplementation?.createNotificationChannel(routineChannel);

        const orderChannel = AndroidNotificationChannel(
          'enzylife_order_channel',
          'Status Pesanan EnzyLife',
          description:
              'Notifikasi saat pesanan sedang dikirim atau siap diambil.',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
        );
        await androidImplementation?.createNotificationChannel(orderChannel);
      }

      _isInitialized = true;
      debugPrint('NotificationService initialized successfully.');
    } catch (e) {
      debugPrint('Error initializing NotificationService: $e');
    }
  }

  /// Konfigurasi zona waktu lokal berdasarkan offset perangkat
  static void _configureLocalTimeZone() {
    try {
      final offset = DateTime.now().timeZoneOffset;
      String? locationName;

      switch (offset.inMinutes) {
        case 420:
          locationName = 'Asia/Jakarta';
          break;
        case 480:
          locationName = 'Asia/Makassar';
          break;
        case 540:
          locationName = 'Asia/Jayapura';
          break;
      }

      if (locationName != null) {
        tz.setLocalLocation(tz.getLocation(locationName));
        debugPrint('NotificationService timezone set to $locationName');
        return;
      }

      for (final loc in tz.timeZoneDatabase.locations.values) {
        if (loc.currentTimeZone.offset == offset.inMilliseconds) {
          tz.setLocalLocation(loc);
          debugPrint('NotificationService timezone matched to ${loc.name}');
          return;
        }
      }

      tz.setLocalLocation(tz.UTC);
      debugPrint('NotificationService timezone fallback to UTC');
    } catch (e) {
      debugPrint('Error configuring local timezone: $e');
      tz.setLocalLocation(tz.UTC);
    }
  }

  /// Minta izin notifikasi (Android 13+ / iOS) & exact alarm (Android 12+)
  static Future<bool> requestPermission() async {
    try {
      if (kIsWeb) return false;
      if (Platform.isAndroid) {
        final androidImplementation = _notificationsPlugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        final bool? granted =
            await androidImplementation?.requestNotificationsPermission();

        try {
          final canExact =
              await androidImplementation?.canScheduleExactNotifications() ??
                  false;
          if (!canExact) {
            await androidImplementation?.requestExactAlarmsPermission();
          }
        } catch (e) {
          debugPrint('Error checking/requesting exact alarm permission: $e');
        }

        return granted ?? false;
      }
      return true;
    } catch (e) {
      debugPrint('Error requesting notification permission: $e');
      return false;
    }
  }

  /// Channel detail untuk Android
  static const AndroidNotificationDetails _routineChannel =
      AndroidNotificationDetails(
    'enzylife_routine_channel',
    'Pengingat Rutinitas Eco Enzyme',
    channelDescription:
        'Notifikasi pengingat jadwal pemakaian Eco Enzyme harian & mingguan.',
    importance: Importance.max,
    priority: Priority.high,
    icon: '@mipmap/ic_launcher',
    playSound: true,
    enableVibration: true,
  );

  /// Jadwalkan notifikasi pengingat pemakaian hanya di hari aktif (bukan Off Day)
  static Future<ScheduleReminderSummary> scheduleRoutineReminders(
    List<UserRoutineItem> routines, {
    String jamPengingat = '19:00',
  }) async {
    if (kIsWeb) {
      return const ScheduleReminderSummary(scheduledCount: 0);
    }

    int scheduledCount = 0;
    DateTime? earliestScheduled;
    bool usedExactAlarm = true;

    try {
      if (!_isInitialized) await init();

      bool canExact = true;
      if (Platform.isAndroid) {
        final androidImpl = _notificationsPlugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        canExact = await androidImpl?.canScheduleExactNotifications() ?? false;
        usedExactAlarm = canExact;
      }

      // Parse jam dan menit (misal '19:00' -> hour: 19, minute: 0)
      int hour = 19;
      int minute = 0;
      if (jamPengingat.contains(':')) {
        final parts = jamPengingat.split(':');
        hour = int.tryParse(parts[0]) ?? 19;
        minute = int.tryParse(parts[1]) ?? 0;
      }

      final now = DateTime.now();

      for (var routine in routines) {
        final notificationId = 1000 + routine.id;

        // Batalkan jadwal lama untuk rutinitas ini
        await _notificationsPlugin.cancel(notificationId);

        // Tentukan tanggal target
        DateTime? targetDate;

        if (routine.isOffDay) {
          // Jika hari ini Off Day, jadwalkan ke tanggal jadwal berikutnya
          if (routine.nextScheduledDate != null &&
              routine.nextScheduledDate!.isNotEmpty) {
            targetDate = DateTime.tryParse(routine.nextScheduledDate!);
          }
        } else if (!routine.hasCheckedToday) {
          // Hari ini jadwal aktif dan belum check-in
          targetDate = DateTime(now.year, now.month, now.day);
        } else {
          // Sudah check-in hari ini, jadwal berikutnya sesuai jeda
          if (routine.nextScheduledDate != null &&
              routine.nextScheduledDate!.isNotEmpty) {
            targetDate = DateTime.tryParse(routine.nextScheduledDate!);
          }
        }

        if (targetDate == null) continue;

        // Gabungkan tanggal dengan jam pengingat
        var scheduledDateTime = DateTime(
          targetDate.year,
          targetDate.month,
          targetDate.day,
          hour,
          minute,
        );

        // Jika jam target sudah lewat atau tepat di menit sekarang
        if (!scheduledDateTime.isAfter(now)) {
          if (routine.isOffDay) {
            continue;
          } else {
            DateTime? nextCandidate;
            if (routine.nextScheduledDate != null &&
                routine.nextScheduledDate!.isNotEmpty) {
              final nextDate = DateTime.tryParse(routine.nextScheduledDate!);
              if (nextDate != null) {
                final candidate = DateTime(
                  nextDate.year,
                  nextDate.month,
                  nextDate.day,
                  hour,
                  minute,
                );
                if (candidate.isAfter(now)) {
                  nextCandidate = candidate;
                }
              }
            }

            scheduledDateTime = nextCandidate ??
                DateTime(now.year, now.month, now.day, hour, minute)
                    .add(const Duration(days: 1));
          }
        }

        final tzScheduled = tz.TZDateTime(
          tz.local,
          scheduledDateTime.year,
          scheduledDateTime.month,
          scheduledDateTime.day,
          scheduledDateTime.hour,
          scheduledDateTime.minute,
        );

        final title = '🌿 Waktunya Eco Enzyme: ${routine.kategoriNama}';
        final body =
            'Hari ini jadwal pemakaian ±${routine.takaranMlPerPakai.toStringAsFixed(0)} mL. Yuk gunakan & catat rutinitasmu!';

        const notificationDetails = NotificationDetails(
          android: _routineChannel,
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        );

        try {
          await _notificationsPlugin.zonedSchedule(
            notificationId,
            title,
            body,
            tzScheduled,
            notificationDetails,
            androidScheduleMode: canExact
                ? AndroidScheduleMode.exactAllowWhileIdle
                : AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
          );
        } catch (scheduleError) {
          if (canExact) {
            debugPrint(
                'Exact alarm failed for [${routine.kategoriNama}], falling back to inexact: $scheduleError');
            usedExactAlarm = false;
            canExact = false;
            await _notificationsPlugin.zonedSchedule(
              notificationId,
              title,
              body,
              tzScheduled,
              notificationDetails,
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              uiLocalNotificationDateInterpretation:
                  UILocalNotificationDateInterpretation.absoluteTime,
            );
          } else {
            rethrow;
          }
        }

        scheduledCount++;
        if (earliestScheduled == null ||
            scheduledDateTime.isBefore(earliestScheduled)) {
          earliestScheduled = scheduledDateTime;
        }

        debugPrint(
            'Scheduled reminder for [${routine.kategoriNama}] at $tzScheduled (ID: $notificationId, exact: $canExact)');
      }
    } catch (e) {
      debugPrint('Error scheduling routine reminders: $e');
    }

    return ScheduleReminderSummary(
      scheduledCount: scheduledCount,
      nextScheduledTime: earliestScheduled,
      usedExactAlarm: usedExactAlarm,
    );
  }

  /// Munculkan notifikasi tes instan untuk memastikan notifikasi bekerja
  static Future<bool> showInstantTestNotification() async {
    try {
      if (!_isInitialized) await init();

      // Minta izin jika belum
      final hasPermission = await requestPermission();

      await _notificationsPlugin.show(
        9999,
        '🌿 Pengingat Eco Enzyme (Tes)',
        'Notifikasi EnzyLife berhasil diaktifkan! Pengingat akan bunyi otomatis pada hari jadwal aktif.',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'enzylife_routine_channel',
            'Pengingat Rutinitas Eco Enzyme',
            channelDescription:
                'Notifikasi pengingat jadwal pemakaian Eco Enzyme harian & mingguan.',
            importance: Importance.max,
            priority: Priority.high,
            playSound: true,
            enableVibration: true,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
      );
      return hasPermission;
    } catch (e) {
      debugPrint('Error showing instant test notification: $e');
      return false;
    }
  }

  /// Tampilkan push notification lokal saat status pesanan berubah ke DIKIRIM atau SIAP_DIAMBIL
  static Future<void> showOrderStatusNotification({
    required int orderId,
    required String status,
    required String productSummary,
  }) async {
    if (kIsWeb) return;

    try {
      if (!_isInitialized) await init();

      final isDikirim = status == 'DIKIRIM';
      final title = isDikirim
          ? '🚚 Pesanan #$orderId Sedang Dikirim!'
          : '🛍️ Pesanan #$orderId Siap Diambil!';
      final body = isDikirim
          ? 'Pesanan $productSummary sedang dalam perjalanan menuju alamat tujuanmu.'
          : 'Pesanan $productSummary sudah siap diambil di lokasi kami.';

      await _notificationsPlugin.show(
        20000 + orderId,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            'enzylife_order_channel',
            'Status Pesanan EnzyLife',
            channelDescription:
                'Notifikasi saat pesanan sedang dikirim atau siap diambil.',
            importance: Importance.max,
            priority: Priority.high,
            playSound: true,
            enableVibration: true,
            icon: '@mipmap/ic_launcher',
            styleInformation: BigTextStyleInformation(body, contentTitle: title),
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        payload: 'order_status:$orderId',
      );
    } catch (e) {
      debugPrint('Error showing order status notification: $e');
    }
  }

  /// Batalkan pengingat rutinitas (misal saat siklus tertunda/perlu diulang)
  static Future<void> cancelRoutineReminders(List<UserRoutineItem> routines) async {
    if (kIsWeb) return;
    try {
      if (!_isInitialized) await init();
      for (final routine in routines) {
        await _notificationsPlugin.cancel(1000 + routine.id);
      }
    } catch (e) {
      debugPrint('Error cancelling routine reminders: $e');
    }
  }

  /// Batalkan semua notifikasi pengingat
  static Future<void> cancelAll() async {
    await _notificationsPlugin.cancelAll();
  }
}
