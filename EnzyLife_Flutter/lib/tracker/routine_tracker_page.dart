import 'package:flutter/material.dart';
import '../app_color.dart';
import '../models/user_routine.dart';
import '../services/api_service.dart';
import '../services/format_helper.dart';
import '../services/notification_service.dart';
import '../widgets/enzy_time_picker.dart';
import '../widgets/sub_page_appbar.dart';
import 'routine_setup_sheet.dart';
import 'weekly_recap_dialog.dart';
import 'panduan_penggunaan_page.dart';
import '../profil/riwayat_belanja_page.dart';

class RoutineTrackerPage extends StatefulWidget {
  final int? pemesananId;
  final int? produkId;

  const RoutineTrackerPage({
    super.key,
    this.pemesananId,
    this.produkId,
  });

  @override
  State<RoutineTrackerPage> createState() => _RoutineTrackerPageState();
}

class _RoutineTrackerPageState extends State<RoutineTrackerPage> {
  RoutineDashboardData? _dashboard;
  bool _isLoading = true;
  bool _isRestartingCycle = false;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
    NotificationService.requestPermission();
  }

  Future<void> _loadDashboard() async {
    setState(() => _isLoading = true);
    final data = await ApiService.getRoutineDashboard();
    if (mounted) {
      setState(() {
        _dashboard = data;
        _isLoading = false;
      });
      if (data != null && data.routines.isNotEmpty) {
        if (data.isCycleExpired) {
          NotificationService.cancelRoutineReminders(data.routines);
        } else {
          NotificationService.scheduleRoutineReminders(
            data.routines,
            jamPengingat: data.jamPengingat,
          );
        }
      }
    }
  }

  Future<void> _handleRestartCycle() async {
    if (_isRestartingCycle || _dashboard == null) return;
    final siklus = _dashboard!.siklusKe;
    final trackerId = _dashboard!.routines.isNotEmpty
        ? _dashboard!.routines.first.trackerId
        : null;

    setState(() => _isRestartingCycle = true);
    final res = await ApiService.restartRoutineCycle(trackerId: trackerId);
    if (!mounted) return;
    setState(() => _isRestartingCycle = false);

    if (res != null && res['success'] == true) {
      await _loadDashboard();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['message'] ?? 'Minggu ke-$siklus dimulai ulang dari Hari 1/7!',
            ),
            backgroundColor: AppColors.green700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res?['message'] ?? 'Gagal mengulang minggu berjalan'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Widget _buildCycleExpiredBanner() {
    final siklus = _dashboard!.siklusKe;
    final message = _dashboard!.expiredMessage ??
        'Minggu ke-$siklus sudah lewat 7 hari tanpa catatan pemakaian. Progres minggu sebelumnya tetap aman. Tekan "Ulangi Minggu ke-$siklus" saat Anda siap mulai lagi dari Hari 1/7.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFB74D), width: 1.3),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFE0B2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.pause_circle_filled_rounded,
                  color: Color(0xFFE65100),
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Minggu ke-$siklus Perlu Diulang',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFE65100),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            message,
            style: const TextStyle(
              fontSize: 12.5,
              color: Color(0xFF6D4C41),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton.icon(
              onPressed: _isRestartingCycle ? null : _handleRestartCycle,
              icon: _isRestartingCycle
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.replay_rounded, size: 19, color: Colors.white),
              label: Text(
                _isRestartingCycle
                    ? 'Memulai Ulang...'
                    : 'Ulangi Minggu ke-$siklus',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE65100),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLastDayEmptyBanner() {
    final siklus = _dashboard!.siklusKe;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFFCC80)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: Color(0xFFEF6C00),
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Hari terakhir Minggu ke-$siklus dan belum ada catatan pemakaian. Catat minimal 1 pemakaian hari ini agar bisa rekap, atau besok minggu ini akan dijeda untuk diulang.',
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF6D4C41),
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openSetupSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RoutineSetupSheet(
        pemesananId: widget.pemesananId,
        produkId: widget.produkId,
        currentJamPengingat: _dashboard?.jamPengingat,
        onSuccess: _loadDashboard,
      ),
    );
  }

  Future<void> _pickReminderTime() async {
    final currentJam = _dashboard?.jamPengingat ?? '19:00';
    int initialHour = 19;
    int initialMinute = 0;
    if (currentJam.contains(':')) {
      final parts = currentJam.split(':');
      initialHour = int.tryParse(parts[0]) ?? 19;
      initialMinute = int.tryParse(parts[1]) ?? 0;
    }

    final picked = await showEnzyTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initialHour, minute: initialMinute),
    );

    if (picked != null) {
      final h = picked.hour.toString().padLeft(2, '0');
      final m = picked.minute.toString().padLeft(2, '0');
      final newTime = '$h:$m';

      final res = await ApiService.updateRoutineReminderTime(
        newTime,
        trackerId: _dashboard?.routines.isNotEmpty == true
            ? _dashboard!.routines.first.trackerId
            : null,
      );

      if (res != null && res['success'] == true) {
        ScheduleReminderSummary? summary;
        if (_dashboard != null && _dashboard!.routines.isNotEmpty) {
          summary = await NotificationService.scheduleRoutineReminders(
            _dashboard!.routines,
            jamPengingat: newTime,
          );
        }
        await _loadDashboard();

        final now = DateTime.now();
        String feedbackText;
        if (summary != null &&
            summary.scheduledCount > 0 &&
            summary.nextScheduledTime != null) {
          final next = summary.nextScheduledTime!;
          final isToday = next.year == now.year &&
              next.month == now.month &&
              next.day == now.day;
          if (isToday) {
            feedbackText =
                'Pengingat disetel ke $newTime WIB (aktif hari ini pukul $newTime)';
          } else {
            final d = next.day.toString().padLeft(2, '0');
            final mo = next.month.toString().padLeft(2, '0');
            feedbackText =
                'Pengingat disetel ke $newTime WIB (jadwal berikutnya: $d/$mo pukul $newTime)';
          }
        } else {
          feedbackText =
              'Jam pengingat diubah ke $newTime WIB. Tambahkan/aktifkan rutinitas agar pengingat terjadwal.';
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.alarm_on_rounded, color: Colors.white, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      feedbackText,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              backgroundColor: AppColors.green700,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(res?['message'] ?? 'Gagal mengubah jam pengingat'),
              backgroundColor: Colors.redAccent,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    }
  }

  void _openWeeklyRecap() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => WeeklyRecapDialog(
        onCompleted: _loadDashboard,
      ),
    );
  }

  Future<void> _handleCheckin(UserRoutineItem item) async {
    if (item.isOffDay) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(item.offDayReason ?? 'Hari ini adalah hari istirahat untuk rutinitas ini.'),
          backgroundColor: Colors.amber.shade800,
        ),
      );
      return;
    }

    if (item.hasCheckedToday) {
      // Opsi untuk batalkan
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Batalkan Catatan Hari Ini?', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          content: Text('Anda sudah mencatat pemakaian ${item.kategoriNama} hari ini. Ingin membatalkannya?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Kembali', style: TextStyle(color: AppColors.text3)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red[400],
                foregroundColor: Colors.white,
                elevation: 0,
              ),
              child: const Text('Batalkan'),
            ),
          ],
        ),
      );

      if (confirm == true) {
        final res = await ApiService.routineUncheckin(item.id);
        if (res != null && res['success'] == true) {
          _loadDashboard();
        }
      }
      return;
    }

    // Eksekusi Check-in
    final res = await ApiService.routineCheckin(item.id);
    if (res != null && res['success'] == true) {
      _loadDashboard();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res['message'] ?? 'Catatan pemakaian disimpan! ✨'),
            backgroundColor: AppColors.green700,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } else if (res != null && res['message'] != null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res['message']),
            backgroundColor: Colors.amber.shade800,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res?['message'] ?? 'Gagal mencatat pemakaian'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgPage,
      appBar: SubPageAppBar(
        title: 'Tracker Rutinitas',
        actions: [
          IconButton(
            icon: const Icon(Icons.access_time_rounded, color: AppColors.green700),
            tooltip: 'Atur Jam Pengingat',
            onPressed: _pickReminderTime,
          ),
          IconButton(
            icon: const Icon(Icons.notifications_active_outlined, color: AppColors.green700),
            tooltip: 'Tes Pengingat',
            onPressed: () async {
              final granted = await NotificationService.showInstantTestNotification();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      granted
                          ? 'Notifikasi tes terkirim! Cek bilah status di atas layar HP Anda. 🔔'
                          : 'Izin notifikasi belum aktif. Silakan izinkan notifikasi EnzyLife di Pengaturan HP Anda.',
                    ),
                    backgroundColor: granted ? AppColors.green700 : Colors.amber.shade800,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.tune_rounded, color: AppColors.text1),
            tooltip: 'Atur Rutinitas',
            onPressed: _openSetupSheet,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.green500),
            )
          : (_dashboard == null || !_dashboard!.hasRoutines)
              ? _buildEmptyState()
              : RefreshIndicator(
                  color: AppColors.green500,
                  onRefresh: _loadDashboard,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeroCycleCard(),
                        const SizedBox(height: 14),
                        _buildReminderCard(),
                        const SizedBox(height: 14),
                        if (_dashboard!.isCycleExpired) ...[
                          _buildCycleExpiredBanner(),
                          const SizedBox(height: 16),
                        ] else if (_dashboard!.isLastDayEmpty) ...[
                          _buildLastDayEmptyBanner(),
                          const SizedBox(height: 16),
                        ],
                        if (_dashboard!.isRecapReady) ...[
                          _buildRecapReadyBanner(),
                          const SizedBox(height: 16),
                        ],
                        _buildVolumeForecastCard(),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Rutinitas Hari Ini',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppColors.text1,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const PanduanPenggunaanPage(),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.menu_book_rounded, size: 16),
                              label: const Text('Panduan Rasio', style: TextStyle(fontSize: 12)),
                              style: TextButton.styleFrom(foregroundColor: AppColors.green700),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ..._dashboard!.routines.map((item) => _buildRoutineCard(item)),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: AppColors.green50,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.track_changes_rounded, size: 54, color: AppColors.green500),
            ),
            const SizedBox(height: 20),
            const Text(
              'Belum Ada Rutinitas Aktif',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.text1),
            ),
            const SizedBox(height: 8),
            const Text(
              'Bangun kebiasaan ramah lingkungan dengan memantau pemakaian Eco Enzyme per siklus 7 hari.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppColors.text2, height: 1.4),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _openSetupSheet,
              icon: const Icon(Icons.add_task_rounded, size: 18),
              label: const Text('Mulai Setup Rutinitas'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.green500,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroCycleCard() {
    final d = _dashboard!;
    final progress = (d.hariKe / 7.0).clamp(0.0, 1.0);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.green50,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Siklus ${d.siklusKe} Mingguan',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.green700,
                  ),
                ),
              ),
              if (d.canUnlockVerifiedReview)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8E1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFFFD54F)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified_rounded, size: 14, color: Color(0xFFF57F17)),
                      SizedBox(width: 4),
                      Text(
                        'Minggu ke-3 Tercapai ✅',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFFF57F17)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Hari ke-${d.hariKe} dari 7 Hari',
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.text1,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Check-in pemakaian secara rutin untuk menjaga kebersihan rumah & kesehatan lingkungan.',
            style: TextStyle(fontSize: 12.5, color: AppColors.text3),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: AppColors.bgPage,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.green500),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReminderCard() {
    final jam = _dashboard?.jamPengingat ?? '19:00';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: AppColors.cardShadow,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: AppColors.green50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.alarm_rounded, color: AppColors.green700, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    text: 'Pengingat Harian: ',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.text1,
                    ),
                    children: [
                      TextSpan(
                        text: '$jam WIB',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.green700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Notifikasi otomatis di hari jadwal pemakaian',
                  style: TextStyle(fontSize: 11.5, color: AppColors.text3),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: _pickReminderTime,
            icon: const Icon(Icons.edit_rounded, size: 14),
            label: const Text('Ubah Jam', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.green700,
              side: const BorderSide(color: AppColors.green500, width: 1.2),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecapReadyBanner() {
    final d = _dashboard!;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.green50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.green500, width: 1.2),
      ),
      child: Row(
        children: [
          const Text('🎁', style: TextStyle(fontSize: 26)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Rekap Siklus ${d.siklusKe} Sudah Siap!',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.green700),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Lihat estimasi volume terpakai dan prediksi sisa botol.',
                  style: TextStyle(fontSize: 11.5, color: Color(0xFF2E7D32)),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: _openWeeklyRecap,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.green500,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
            child: const Text('Buka Rekap', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildVolumeForecastCard() {
    final d = _dashboard!;
    final sisaMinggu = d.prediksiSisaMinggu != null
        ? '${d.prediksiSisaMinggu!.toStringAsFixed(1)} minggu'
        : '-';

    final isStokMenipis = d.prediksiSisaMinggu != null && d.prediksiSisaMinggu! <= 1.5;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.opacity_rounded, color: AppColors.green500, size: 20),
              const SizedBox(width: 8),
              const Text(
                'Estimasi Pemakaian & Stok',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.text1),
              ),
              const Spacer(),
              if (isStokMenipis)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFEBEE),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'Stok Menipis',
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.red),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Terpakai Siklus Ini', style: TextStyle(fontSize: 11, color: AppColors.text3)),
                    const SizedBox(height: 2),
                    Text(
                      '±${d.totalTerpakaiSiklusMl.toStringAsFixed(0)} ml',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.green700),
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 30, color: AppColors.divider),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Sisa Stok Botol', style: TextStyle(fontSize: 11, color: AppColors.text3)),
                    const SizedBox(height: 2),
                    Text(
                      '±${d.stokSisaMl.toStringAsFixed(0)} ml (~$sisaMinggu)',
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: AppColors.text1),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (isStokMenipis) ...[
            const SizedBox(height: 12),
            const Divider(color: AppColors.divider),
            const SizedBox(height: 8),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Stok Anda diprediksi habis dalam 1 minggu.',
                    style: TextStyle(fontSize: 11.5, color: AppColors.text2),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const RiwayatBelanjaScreen()),
                    );
                  },
                  child: const Text('Beli Botol Lagi', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRoutineCard(UserRoutineItem item) {
    IconData icon;
    if (item.kategoriNama.contains('Dapur')) {
      icon = Icons.kitchen_rounded;
    } else if (item.kategoriNama.contains('Pel')) {
      icon = Icons.cleaning_services_rounded;
    } else if (item.kategoriNama.contains('Tanaman')) {
      icon = Icons.yard_rounded;
    } else if (item.kategoriNama.contains('Piring')) {
      icon = Icons.water_drop_rounded;
    } else {
      icon = Icons.plumbing_rounded;
    }

    final double progressRatio = item.targetMax > 0
        ? (item.totalCheckin / item.targetMax).clamp(0.0, 1.0)
        : 0.5;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: item.hasCheckedToday ? AppColors.green500.withValues(alpha: 0.4) : AppColors.border,
        ),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: item.hasCheckedToday ? AppColors.green50 : AppColors.bgPage,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: item.hasCheckedToday ? AppColors.green700 : AppColors.text2,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.kategoriNama,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.text1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.tipeTarget} • ±${item.takaranMlPerPakai.toStringAsFixed(0)} ml/pakai',
                      style: const TextStyle(fontSize: 11.5, color: AppColors.text3),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: item.isOffDay
                      ? const Color(0xFFFFF8E1)
                      : (item.hasCheckedToday ? AppColors.green50 : AppColors.bgPage),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  item.isOffDay
                      ? 'Off Day'
                      : (item.hasCheckedToday ? 'Selesai Hari Ini' : item.statusLabel),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: item.isOffDay
                        ? const Color(0xFFE65100)
                        : (item.hasCheckedToday ? AppColors.green700 : AppColors.text3),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                item.targetProgressText,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.text2),
              ),
              if (item.daysSinceLast != null && item.daysSinceLast! > 1)
                Text(
                  'Terakhir ${item.daysSinceLast} hari lalu',
                  style: const TextStyle(fontSize: 11, color: Colors.orange, fontWeight: FontWeight.w600),
                ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progressRatio,
              minHeight: 6,
              backgroundColor: AppColors.bgPage,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.green500),
            ),
          ),

          if (item.isOffDay) ...[
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFFE082)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.coffee_rounded, size: 16, color: Color(0xFFF57F17)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.offDayReason ?? 'Hari istirahat (Off Day).',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFE65100),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 42,
              child: OutlinedButton.icon(
                onPressed: null,
                icon: const Icon(Icons.nightlight_round, size: 16, color: Colors.grey),
                label: Text(
                  'Hari Istirahat • Jadwal ${item.nextScheduledDate != null ? formatDate(item.nextScheduledDate!) : "Berikutnya"}',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.grey[600]),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: Colors.grey.shade300),
                  backgroundColor: const Color(0xFFF9F9F9),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ] else ...[
            const SizedBox(height: 14),
            // Tombol 1-tap Checkin
            SizedBox(
              width: double.infinity,
              height: 42,
              child: ElevatedButton.icon(
                onPressed: (_dashboard?.isCycleExpired == true)
                    ? null
                    : () => _handleCheckin(item),
                icon: Icon(
                  (_dashboard?.isCycleExpired == true)
                      ? Icons.pause_circle_outline_rounded
                      : (item.hasCheckedToday ? Icons.check_circle_rounded : Icons.check_rounded),
                  size: 18,
                  color: (_dashboard?.isCycleExpired == true)
                      ? Colors.grey[500]
                      : (item.hasCheckedToday ? AppColors.green700 : Colors.white),
                ),
                label: Text(
                  (_dashboard?.isCycleExpired == true)
                      ? 'Tekan "Ulangi Minggu ke-${item.siklusKe}" Dulu'
                      : (item.hasCheckedToday
                          ? 'Sudah Selesai Hari Ini (Batal?)'
                          : 'Catat Pemakaian Hari Ini'),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: (_dashboard?.isCycleExpired == true)
                        ? Colors.grey[600]
                        : (item.hasCheckedToday ? AppColors.green700 : Colors.white),
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: item.hasCheckedToday ? AppColors.green50 : AppColors.green500,
                  foregroundColor: item.hasCheckedToday ? AppColors.green700 : Colors.white,
                  disabledBackgroundColor: const Color(0xFFEEEEEE),
                  disabledForegroundColor: Colors.grey[600],
                  elevation: 0,
                  side: item.hasCheckedToday
                      ? BorderSide(color: AppColors.green500.withValues(alpha: 0.3))
                      : BorderSide.none,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
