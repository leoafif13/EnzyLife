import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';
import 'auth_service.dart';
import 'notification_service.dart';

class OrderStatusChangeEvent {
  final int orderId;
  final String status;
  final String productSummary;

  const OrderStatusChangeEvent({
    required this.orderId,
    required this.status,
    required this.productSummary,
  });
}

class OrderNotificationWatcher {
  OrderNotificationWatcher._internal();
  static final OrderNotificationWatcher instance =
      OrderNotificationWatcher._internal();

  Timer? _timer;
  bool _isChecking = false;

  /// Callback opsional (misal untuk memunculkan banner di Chrome/Web)
  void Function(OrderStatusChangeEvent event)? onNotifiableStatusChanged;

  void start({Duration interval = const Duration(seconds: 8)}) {
    _timer?.cancel();
    // Cek segera saat mulai
    checkNow();
    _timer = Timer.periodic(interval, (_) => checkNow());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> checkNow() async {
    if (_isChecking) return;
    _isChecking = true;

    try {
      final token = await AuthService.getToken();
      if (token == null || token.isEmpty) {
        return;
      }

      final res = await ApiService.checkOrderStatuses();
      if (res == null || res['data'] is! List) {
        return;
      }

      final userId = res['user_id']?.toString() ?? 'default';
      final storageKey = 'order_status_snapshot_$userId';
      final prefs = await SharedPreferences.getInstance();
      final savedRaw = prefs.getString(storageKey);

      final bool hasBaseline = savedRaw != null;
      final Map<String, String> previousMap = {};
      if (savedRaw != null) {
        try {
          final decoded = jsonDecode(savedRaw);
          if (decoded is Map) {
            decoded.forEach((k, v) {
              previousMap[k.toString()] = v.toString();
            });
          }
        } catch (_) {}
      }

      final List orders = res['data'] as List;
      final Map<String, String> currentMap = Map<String, String>.from(previousMap);
      final List<OrderStatusChangeEvent> triggeredEvents = [];

      for (final raw in orders) {
        if (raw is! Map) continue;
        final idInt = (raw['id'] as num?)?.toInt();
        if (idInt == null) continue;

        final idKey = idInt.toString();
        final newStatus = (raw['status_pemesanan'] ?? '').toString();
        final summary = (raw['produk_ringkasan'] ?? 'Pesanan Eco Enzyme').toString();
        final prevStatus = previousMap[idKey];

        currentMap[idKey] = newStatus;

        // Hanya picu notifikasi jika baseline user sudah ada
        // dan status BERUBAH menjadi DIKIRIM atau SIAP_DIAMBIL
        if (hasBaseline &&
            prevStatus != newStatus &&
            (newStatus == 'DIKIRIM' || newStatus == 'SIAP_DIAMBIL')) {
          triggeredEvents.add(
            OrderStatusChangeEvent(
              orderId: idInt,
              status: newStatus,
              productSummary: summary,
            ),
          );
        }
      }

      await prefs.setString(storageKey, jsonEncode(currentMap));

      for (final ev in triggeredEvents) {
        await NotificationService.showOrderStatusNotification(
          orderId: ev.orderId,
          status: ev.status,
          productSummary: ev.productSummary,
        );
        onNotifiableStatusChanged?.call(ev);
      }
    } catch (e) {
      debugPrint('OrderNotificationWatcher error: $e');
    } finally {
      _isChecking = false;
    }
  }
}
