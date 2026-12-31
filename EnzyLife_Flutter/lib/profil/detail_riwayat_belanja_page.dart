import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../config/app_config.dart';
import '../app_color.dart';
import '../widgets/sub_page_appbar.dart';
import '../models/order.dart';
import '../services/api_service.dart';
import '../services/midtrans_helper.dart';
import '../services/format_helper.dart';
import '../widgets/purchase_bottom_sheet.dart';
import '../services/invoice_helper.dart';
import 'ulasan_page.dart';
import 'riwayat_belanja_page.dart';
import '../tracker/tracker_detail_page.dart';

class DetailRiwayatBelanjaPage extends StatefulWidget {
  final OrderModel order;

  const DetailRiwayatBelanjaPage({super.key, required this.order});

  @override
  State<DetailRiwayatBelanjaPage> createState() =>
      _DetailRiwayatBelanjaPageState();
}

class _DetailRiwayatBelanjaPageState extends State<DetailRiwayatBelanjaPage> {
  late OrderModel _order;
  bool _isLoading = false;
  bool _hasPaid = false;

  @override
  void initState() {
    super.initState();
    _order = widget.order;
    if (_order.metodePembayaran == 'ONLINE' &&
        _order.statusPemesanan == 'MENUNGGU_PEMBAYARAN') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _reloadOrder();
      });
    }
  }

  static String _fmt(int price) => formatPrice(price);

  Future<void> _startTrackerForProduct(int productId, String productName) async {
    setState(() => _isLoading = true);
    final res = await ApiService.startTracker(
      pemesananId: _order.id,
      productId: productId,
    );
    setState(() => _isLoading = false);

    if (res != null) {
      final trackerData = res['data'];
      final trackerId = trackerData != null ? trackerData['id'] : null;

      if (trackerId != null) {
        if (mounted) {
          final isAlreadyTracked = res['already_tracked'] == true;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isAlreadyTracked
                    ? 'Anda sudah memiliki tracker untuk produk ini. Mengalihkan... 🧪'
                    : (res['message'] ?? 'Tracker pemakaian dimulai! 🧪'),
              ),
              backgroundColor: AppColors.green700,
            ),
          );
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TrackerDetailPage(trackerId: trackerId),
            ),
          ).then((_) => _reloadOrder());
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(res['message'] ?? 'Gagal memulai tracker'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    }
  }

  void _handleOpenOrStartTracker(BuildContext context) {
    if (_order.items.length == 1) {
      final item = _order.items.first;
      final existingTrackerId = _order.getTrackerIdForProduct(item.product?.id ?? 0) ?? _order.firstTrackerId;
      if (existingTrackerId != null) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => TrackerDetailPage(trackerId: existingTrackerId),
          ),
        ).then((_) => _reloadOrder());
      } else if (item.product != null) {
        _startTrackerForProduct(item.product!.id, item.product!.name);
      }
    } else {
      // Jika pesanan memiliki lebih dari 1 produk, selalu tampilkan sheet pemilihan produk
      _showTrackerProductSelection(context);
    }
  }

  void _showTrackerProductSelection(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.75,
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4.5,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.green50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.track_changes_rounded,
                    color: AppColors.green500,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Text(
                  'Pilih Produk untuk Tracker',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text1,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close, color: AppColors.text3, size: 20),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Setiap produk memiliki pemantauan tersendiri. Silakan pilih produk yang ingin Anda mulai atau buka trackernya:',
              style: TextStyle(fontSize: 12, color: Colors.grey[600], height: 1.4),
            ),
            const SizedBox(height: 16),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                physics: const BouncingScrollPhysics(),
                itemCount: _order.items.length,
                separatorBuilder: (_, __) => const Divider(color: AppColors.divider),
                itemBuilder: (subCtx, idx) {
                  final item = _order.items[idx];
                  final prod = item.product;
                  if (prod == null) return const SizedBox.shrink();

                  // Cek apakah produk ini sudah memiliki tracker di pesanan ini
                  final trackerMap = _order.trackers.firstWhere(
                    (t) => (t['produk_id'] as num?)?.toInt() == prod.id,
                    orElse: () => null,
                  );
                  final trackerId = (trackerMap?['id'] as num?)?.toInt() ?? _order.getTrackerIdForProduct(prod.id);
                  final status = trackerMap?['status'] as String?;
                  final bool hasTracker = trackerId != null;

                  String statusText;
                  Color statusColor;
                  Color statusBg;
                  if (hasTracker) {
                    if (status == 'DIBATALKAN') {
                      statusText = 'Tracking Dibatalkan';
                      statusColor = Colors.red[700]!;
                      statusBg = const Color(0xFFFFEBEE);
                    } else if (status == 'SELESAI') {
                      statusText = 'Tracking Selesai ✅';
                      statusColor = const Color(0xFF2E7D32);
                      statusBg = const Color(0xFFE8F5E9);
                    } else if (status == 'PERPANJANGAN') {
                      statusText = 'Diperpanjang (Hari ke-${trackerMap?['hari_ke'] ?? 1})';
                      statusColor = const Color(0xFF1976D2);
                      statusBg = const Color(0xFFE3F2FD);
                    } else {
                      statusText = 'Sedang Aktif (Hari ke-${trackerMap?['hari_ke'] ?? 1})';
                      statusColor = AppColors.green700;
                      statusBg = AppColors.green50;
                    }
                  } else {
                    statusText = 'Belum Ditracking';
                    statusColor = Colors.orange[800]!;
                    statusBg = Colors.orange[50]!;
                  }

                  final imageUrl = prod.image.isNotEmpty
                      ? '${AppConfig.webBaseUrl}/gambar/produk/${prod.image.split('/').last}'
                      : null;

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: 56,
                            height: 56,
                            color: AppColors.green50,
                            child: imageUrl != null
                                ? Image.network(
                                    imageUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.image_outlined,
                                      color: AppColors.green500,
                                    ),
                                  )
                                : const Icon(
                                    Icons.image_outlined,
                                    color: AppColors.green500,
                                  ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                prod.name,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.text1,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 5),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: statusBg,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  statusText,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: statusColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        hasTracker
                            ? OutlinedButton(
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => TrackerDetailPage(trackerId: trackerId),
                                    ),
                                  ).then((_) => _reloadOrder());
                                },
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: AppColors.green500),
                                  foregroundColor: AppColors.green500,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: const Text(
                                  'Buka',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                ),
                              )
                            : ElevatedButton(
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  _startTrackerForProduct(prod.id, prod.name);
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.green500,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: const Text(
                                  'Mulai',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                ),
                              ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showPaymentSuccessDialog() {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: AppColors.green50,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_outline_rounded,
                size: 40,
                color: AppColors.green500,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Pembayaran Berhasil!',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.text1,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Pembayaran untuk pesanan #${_order.id} berhasil dikonfirmasi. Pesanan Anda akan segera diproses.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey[600],
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(dialogCtx).pop();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.green500,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'OK',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleOnlinePayment({bool forceNewToken = false}) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isLoading = true);

    try {
      final prep = await ApiService.resumeOrderPayment(
        _order.id,
        forceNewToken: forceNewToken,
      );

      if (!mounted) return;

      if (prep == null || prep['success'] != true) {
        setState(() => _isLoading = false);
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              prep?['message'] ??
                  'Gagal menyiapkan pembayaran. Silakan coba lagi.',
            ),
            backgroundColor: Colors.red[400],
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
        return;
      }

      // 1. Jika VA/QRIS sudah terbayar di Midtrans, langsung konfirmasi tanpa buka Snap!
      if (prep['already_paid'] == true) {
        _hasPaid = true;
        await _reloadOrder();
        if (!mounted) return;
        setState(() => _isLoading = false);
        _showPaymentSuccessDialog();
        return;
      }

      // 2. Jika sudah ada VA / kode pembayaran aktif (pending) dan belum minta ganti metode
      if (prep['has_pending_payment'] == true && !forceNewToken) {
        setState(() => _isLoading = false);
        _showPendingPaymentSheet(prep);
        return;
      }

      // 3. Buka Snap Midtrans dengan snap_token baru yang valid
      final snapToken = (prep['snap_token'] as String?) ?? _order.snapToken;
      if (snapToken == null || snapToken.isEmpty) {
        setState(() => _isLoading = false);
        messenger.showSnackBar(
          SnackBar(
            content: const Text('Token pembayaran tidak tersedia.'),
            backgroundColor: Colors.red[400],
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
        return;
      }

      await MidtransPayHelper.pay(snapToken, context: context);

      final verifyRes = await ApiService.payOrder(_order.id, simulate: false);
      if (!mounted) return;

      if (verifyRes != null && verifyRes['success'] == true) {
        _hasPaid = true;
        await _reloadOrder();
        if (!mounted) return;
        setState(() => _isLoading = false);
        _showPaymentSuccessDialog();
      } else {
        await _reloadOrder();
        if (!mounted) return;
        setState(() => _isLoading = false);
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              verifyRes?['message'] ??
                  'Pembayaran belum diselesaikan atau masih menunggu transfer.',
            ),
            backgroundColor: Colors.orange[800],
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text('Terjadi kesalahan: $e'),
          backgroundColor: Colors.red[400],
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  void _showPendingPaymentSheet(Map<String, dynamic> prep) {
    final bank = (prep['bank'] as String?) ??
        ((prep['payment_type'] as String?)?.toUpperCase() ?? 'PEMBAYARAN ONLINE');
    final vaNumber = prep['va_number'] as String?;
    final billerCode = prep['biller_code'] as String?;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const Text(
              'Menunggu Penyelesaian Pembayaran',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.text1,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              vaNumber != null
                  ? 'Anda sudah memiliki nomor pembayaran aktif di Midtrans. Selesaikan pembayaran lalu tekan "Saya Sudah Bayar", atau pilih ulang metode pembayaran.'
                  : 'Transaksi pembayaran sebelumnya masih berstatus menunggu di Midtrans. Tekan "Saya Sudah Bayar" untuk mengecek status, atau pilih ulang metode pembayaran.',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.text2,
                height: 1.45,
              ),
            ),
            if (vaNumber != null) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.green50,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.green200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Virtual Account / Kode Bayar ($bank)',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.green700,
                      ),
                    ),
                    if (billerCode != null && billerCode.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Kode Perusahaan: $billerCode',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.text2,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: SelectableText(
                            vaNumber,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: AppColors.text1,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: vaNumber));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text('Nomor pembayaran disalin'),
                                backgroundColor: AppColors.green700,
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.copy_rounded, size: 16),
                          label: const Text('Salin'),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.green700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () async {
                  Navigator.of(sheetCtx).pop();
                  await _processPayment();
                },
                icon: const Icon(Icons.verified_outlined, size: 18),
                label: const Text(
                  'Saya Sudah Bayar (Cek Status)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.green500,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  Navigator.of(sheetCtx).pop();
                  await _handleOnlinePayment(forceNewToken: true);
                },
                icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                label: const Text(
                  'Pilih Ulang Metode Pembayaran',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.green700,
                  side: const BorderSide(color: AppColors.green500),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _processPayment() async {
    setState(() => _isLoading = true);
    try {
      final res = await ApiService.payOrder(_order.id);
      setState(() => _isLoading = false);

      if (!mounted) return;

      if (res != null && res['success'] == true) {
        _hasPaid = true;
        await _reloadOrder();
        if (!mounted) return;
        _showPaymentSuccessDialog();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res?['message'] ??
                  'Gagal memproses pembayaran. Silakan coba lagi.',
            ),
            backgroundColor: Colors.red[400],
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Terjadi kesalahan: $e'),
          backgroundColor: Colors.red[400],
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  Future<void> _reloadOrder() async {
    setState(() => _isLoading = true);
    try {
      final orders = await ApiService.getOrderHistory();
      final updatedOrder = orders.firstWhere((o) => o.id == _order.id);
      setState(() {
        _order = updatedOrder;
        _isLoading = false;
        if (_order.statusPemesanan != 'MENUNGGU_PEMBAYARAN') {
          _hasPaid = true;
        }
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _cancelOrder() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Batalkan Pesanan?',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        content: const Text(
          'Apakah Anda yakin ingin membatalkan pesanan ini? Tindakan ini tidak dapat dibatalkan.',
          style: TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Ya, Batalkan',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);

    try {
      final res = await ApiService.cancelOrder(_order.id);
      setState(() => _isLoading = false);

      if (!mounted) return;

      if (res != null && res['success'] == true) {
        _hasPaid = true; // triggers refresh in parent screen
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res['message'] ?? 'Pesanan berhasil dibatalkan'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );

        setState(() {
          _order = OrderModel(
            id: _order.id,
            totalHarga: _order.totalHarga,
            metodePembayaran: _order.metodePembayaran,
            jenisCod: _order.jenisCod,
            statusPemesanan: 'DIBATALKAN',
            createdAt: _order.createdAt,
            items: _order.items,
            isReviewed: _order.isReviewed,
            existingRating: _order.existingRating,
            existingComment: _order.existingComment,
            existingTags: _order.existingTags,
          );
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res?['message'] ??
                  'Gagal membatalkan pesanan. Silakan coba lagi.',
            ),
            backgroundColor: Colors.red[400],
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Terjadi kesalahan: $e'),
          backgroundColor: Colors.red[400],
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  bool get _hasActions {
    if (_order.orderStatus == OrderStatus.selesai) return true;
    if (_order.orderStatus == OrderStatus.dipesan) {
      final bool canPay =
          _order.statusPemesanan == 'MENUNGGU_PEMBAYARAN' &&
          _order.metodePembayaran == 'ONLINE';
      final bool canCancel =
          (_order.metodePembayaran != 'ONLINE' ||
          _order.statusPemesanan == 'MENUNGGU_PEMBAYARAN');
      return canPay || canCancel;
    }
    return false;
  }

  Widget _buildActions(BuildContext context) {
    final isCancelled = _order.statusPemesanan == 'DIBATALKAN';

    switch (_order.orderStatus) {
      case OrderStatus.selesai:
        if (isCancelled) {
          return SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () {
                _showBuyAgainSheet(context, _order);
              },
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.green500),
                foregroundColor: AppColors.green500,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Beli lagi',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          );
        }

        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      _showBuyAgainSheet(context, _order);
                    },
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.green500),
                      foregroundColor: AppColors.green500,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Beli lagi',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () async {
                      if (_order.items.length == 1) {
                        final item = _order.items.first;
                        final refresh = await Navigator.of(context).push<bool>(
                          MaterialPageRoute(
                            builder: (_) => UlasanScreen(
                              productName: item.product?.name ?? 'Eco Enzim',
                              orderId: _order.id.toString(),
                              productId: item.product?.id ?? 0,
                              productImage: item.product?.image,
                              existingRating: item.existingRating,
                              existingComment: item.existingComment,
                              existingTags: item.existingTags,
                              isPickup: _order.jenisCod == 'AMBIL_TEMPAT',
                            ),
                          ),
                        );
                        if (refresh == true) {
                          setState(() => _hasPaid = true);
                          _reloadOrder();
                        }
                      } else {
                        _showProductSelectionSheet(context, _order, () {
                          setState(() => _hasPaid = true);
                          _reloadOrder();
                        });
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.green500,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      _order.items.every((item) => item.isReviewed)
                          ? 'Lihat Ulasan'
                          : 'Beri Ulasan',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isLoading
                    ? null
                    : () async {
                        setState(() => _isLoading = true);
                        try {
                          await InvoiceHelper.printInvoice(_order);
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Gagal mencetak invoice: $e'),
                                backgroundColor: Colors.red[800],
                              ),
                            );
                          }
                        } finally {
                          if (mounted) {
                            setState(() => _isLoading = false);
                          }
                        }
                      },
                icon: const Icon(Icons.print_rounded, size: 16),
                label: const Text(
                  'Cetak Invoice',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.green500,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _handleOpenOrStartTracker(context),
                icon: const Icon(Icons.track_changes_rounded, size: 18),
                label: Text(
                  _order.hasTrackers
                      ? 'Cek Tracker Penggunaan'
                      : 'Mulai Tracker Pemakaian (3 Minggu)',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.green500,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        );

      case OrderStatus.dikirim:
        return const SizedBox.shrink();

      case OrderStatus.dipesan:
        final bool canPay =
            _order.statusPemesanan == 'MENUNGGU_PEMBAYARAN' &&
            _order.metodePembayaran == 'ONLINE';
        final bool canCancel =
            (_order.metodePembayaran != 'ONLINE' ||
            _order.statusPemesanan == 'MENUNGGU_PEMBAYARAN');

        if (canPay || canCancel) {
          return Row(
            children: [
              if (canCancel)
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isLoading ? null : _cancelOrder,
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Colors.red[300]!),
                      foregroundColor: Colors.red[400],
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Batalkan Pesanan',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              if (canCancel && canPay) const SizedBox(width: 10),
              if (canPay)
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : () => _handleOnlinePayment(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.green500,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Bayar Sekarang',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
            ],
          );
        }
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateStr = formatDate(_order.createdAt);

    String paymentText = _order.metodePembayaran;
    if (_order.metodePembayaran == 'COD') {
      if (_order.jenisCod == 'BAYAR_DI_RUMAH') {
        paymentText = 'COD (Diantar ke Rumah)';
      } else if (_order.jenisCod == 'AMBIL_TEMPAT') {
        paymentText = 'COD (Ambil Sendiri di Lab)';
      } else {
        paymentText = 'COD';
      }
    } else {
      if (_order.jenisCod == 'BAYAR_DI_RUMAH') {
        paymentText = 'Transfer / Online (Diantar ke Rumah)';
      } else if (_order.jenisCod == 'AMBIL_TEMPAT') {
        paymentText = 'Transfer / Online (Ambil Sendiri di Lab)';
      } else {
        paymentText = 'Transfer / Online';
      }
    }

    return PopScope(
      canPop: !_isLoading,
      child: Stack(
        children: [
          Scaffold(
            backgroundColor: AppColors.bgPage,
            appBar: SubPageAppBar(
              title: 'Detail Pesanan',
              onBack: () => Navigator.of(context).pop(_hasPaid),
            ),
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.bgCard,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: AppColors.cardShadow,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Pesanan #${_order.id}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppColors.text1,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _order.statusBgColor,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                _order.statusDescription,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _order.statusColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Divider(color: AppColors.divider),
                        const SizedBox(height: 8),
                        _InfoRow(label: 'Tanggal Pemesanan', value: dateStr),
                        const SizedBox(height: 8),
                        _InfoRow(
                          label: 'Metode Pembayaran',
                          value: paymentText,
                        ),
                        if (_hasActions) ...[
                          const SizedBox(height: 12),
                          const Divider(color: AppColors.divider),
                          const SizedBox(height: 12),
                          _buildActions(context),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // WhatsApp Alert (hanya jika DIKIRIM)
                  if (_order.statusPemesanan == 'DIKIRIM') ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFF81C784)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.chat_bubble_outline_rounded,
                            color: Color(0xFF2E7D32),
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Informasi Pengiriman',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF1B5E20),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Pesanan Anda sedang dalam proses pengiriman. Petugas kurir kami akan segera menghubungi Anda via WhatsApp melalui nomor telepon Anda yang terdaftar.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF1B5E20),
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Produk Dipesan Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.bgCard,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: AppColors.cardShadow,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Produk Dipesan',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppColors.text1,
                          ),
                        ),
                        const SizedBox(height: 14),
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _order.items.length,
                          separatorBuilder: (_, __) => const Padding(
                            padding: EdgeInsets.symmetric(vertical: 4),
                            child: Divider(color: AppColors.divider),
                          ),
                          itemBuilder: (context, idx) {
                            final item = _order.items[idx];
                            final prod = item.product;
                            final imageUrl =
                                (prod?.image != null && prod!.image.isNotEmpty)
                                ? '${AppConfig.webBaseUrl}/gambar/produk/${prod.image.split('/').last}'
                                : null;
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 6.0,
                              ),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Container(
                                      width: 56,
                                      height: 56,
                                      color: AppColors.green50,
                                      child: imageUrl != null
                                          ? Image.network(
                                              imageUrl,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  const Icon(
                                                    Icons.image_outlined,
                                                    color: AppColors.green500,
                                                  ),
                                            )
                                          : const Icon(
                                              Icons.image_outlined,
                                              color: AppColors.green500,
                                            ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          prod?.name ?? 'Produk',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.text1,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${item.quantity} x ${_fmt(item.price)}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey[500],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    _fmt(item.subtotal),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.text1,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Rincian Pembayaran Card
                  Builder(
                    builder: (context) {
                      final int subtotal = _order.items.fold(
                        0,
                        (sum, item) => sum + item.subtotal,
                      );
                      final int ongkir = _order.jenisCod == 'BAYAR_DI_RUMAH'
                          ? 15000
                          : 0;
                      const int biayaAdmin = 2000;
                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.bgCard,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: AppColors.cardShadow,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Rincian Pembayaran',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.text1,
                              ),
                            ),
                            const SizedBox(height: 14),
                            _InfoRow(
                              label: 'Subtotal Belanja',
                              value: _fmt(subtotal),
                            ),
                            const SizedBox(height: 8),
                            _InfoRow(
                              label: 'Ongkos Kirim',
                              value: ongkir > 0 ? _fmt(ongkir) : 'Gratis',
                              valueColor: ongkir == 0
                                  ? AppColors.green500
                                  : null,
                            ),
                            const SizedBox(height: 8),
                            _InfoRow(
                              label: 'Biaya Admin',
                              value: _fmt(biayaAdmin),
                            ),
                            const SizedBox(height: 8),
                            const Divider(color: AppColors.divider),
                            const SizedBox(height: 8),
                            _InfoRow(
                              label: 'Total Pembayaran',
                              value: _fmt(_order.totalHarga),
                              isBold: true,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          if (_isLoading)
            Positioned.fill(
              child: Container(
                color: Colors.black.withOpacity(0.4),
                child: Center(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 32),
                    child: Material(
                      color: AppColors.bgCard,
                      borderRadius: BorderRadius.circular(16),
                      elevation: 8,
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 40,
                              height: 40,
                              child: CircularProgressIndicator(
                                color: AppColors.green500,
                                strokeWidth: 3,
                              ),
                            ),
                            const SizedBox(height: 20),
                            const Text(
                              'Memproses...',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.text1,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Mohon tunggu sebentar, jangan menutup atau kembali dari halaman ini.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w400,
                                color: Colors.grey[500],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showProductSelectionSheet(
    BuildContext context,
    OrderModel order,
    VoidCallback onRefresh,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (subCtx) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4.5,
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const Text(
                'Pilih Produk untuk Diulas',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text1,
                ),
              ),
              const SizedBox(height: 16),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  itemCount: order.items.length,
                  separatorBuilder: (_, __) =>
                      const Divider(color: AppColors.divider),
                  itemBuilder: (ctx, idx) {
                    final item = order.items[idx];
                    final prod = item.product;
                    if (prod == null) return const SizedBox.shrink();
                    final imageUrl = prod.image.isNotEmpty
                        ? '${AppConfig.webBaseUrl}/gambar/produk/${prod.image.split('/').last}'
                        : null;

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              width: 60,
                              height: 60,
                              color: AppColors.green50,
                              child: imageUrl != null
                                  ? Image.network(
                                      imageUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => const Icon(
                                        Icons.image_outlined,
                                        color: AppColors.green500,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.image_outlined,
                                      color: AppColors.green500,
                                    ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  prod.name,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.text1,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  item.isReviewed
                                      ? 'Sudah Diulas'
                                      : 'Belum Diulas',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: item.isReviewed
                                        ? AppColors.green700
                                        : Colors.orange[800],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          item.isReviewed
                              ? OutlinedButton(
                                  onPressed: () async {
                                    Navigator.of(subCtx).pop();
                                    final refresh = await Navigator.of(context)
                                        .push<bool>(
                                          MaterialPageRoute(
                                            builder: (_) => UlasanScreen(
                                              productName: prod.name,
                                              orderId: order.id.toString(),
                                              productId: prod.id,
                                              productImage: prod.image,
                                              existingRating:
                                                  item.existingRating,
                                              existingComment:
                                                  item.existingComment,
                                              existingTags: item.existingTags,
                                              isPickup:
                                                  order.jenisCod ==
                                                      'AMBIL_TEMPAT',
                                            ),
                                          ),
                                        );
                                    if (refresh == true) {
                                      onRefresh();
                                    }
                                  },
                                  style: OutlinedButton.styleFrom(
                                    side: const BorderSide(
                                      color: AppColors.green500,
                                    ),
                                    foregroundColor: AppColors.green500,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: const Text(
                                    'Lihat',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                )
                              : ElevatedButton(
                                  onPressed: () async {
                                    Navigator.of(subCtx).pop();
                                    final refresh = await Navigator.of(context)
                                        .push<bool>(
                                          MaterialPageRoute(
                                            builder: (_) => UlasanScreen(
                                              productName: prod.name,
                                              orderId: order.id.toString(),
                                              productId: prod.id,
                                              productImage: prod.image,
                                              isPickup:
                                                  order.jenisCod ==
                                                      'AMBIL_TEMPAT',
                                            ),
                                          ),
                                        );
                                    if (refresh == true) {
                                      onRefresh();
                                    }
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.green500,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: const Text(
                                    'Beri',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

void _showBuyAgainSheet(BuildContext context, OrderModel order) {
  if (order.items.length == 1) {
    final product = order.items.first.product;
    if (product != null) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => PurchaseBottomSheet(
          product: product,
          initialQty: order.items.first.quantity,
        ),
      );
    }
    return;
  }

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (subCtx) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4.5,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const Text(
              'Pilih Produk untuk Dibeli Lagi',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.text1,
              ),
            ),
            const SizedBox(height: 16),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                physics: const BouncingScrollPhysics(),
                itemCount: order.items.length,
                separatorBuilder: (_, __) =>
                    const Divider(color: AppColors.divider),
                itemBuilder: (ctx, idx) {
                  final item = order.items[idx];
                  final prod = item.product;
                  if (prod == null) return const SizedBox.shrink();
                  final imageUrl = prod.image.isNotEmpty
                      ? '${AppConfig.webBaseUrl}/gambar/produk/${prod.image.split('/').last}'
                      : null;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: 60,
                            height: 60,
                            color: AppColors.green50,
                            child: imageUrl != null
                                ? Image.network(
                                    imageUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.image_outlined,
                                      color: AppColors.green500,
                                    ),
                                  )
                                : const Icon(
                                    Icons.image_outlined,
                                    color: AppColors.green500,
                                  ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                prod.name,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.text1,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${item.quantity} x ${formatPrice(item.price)}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey[500],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: () {
                            Navigator.of(subCtx).pop();
                            showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              shape: const RoundedRectangleBorder(
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(24),
                                ),
                              ),
                              builder: (_) => PurchaseBottomSheet(
                                product: prod,
                                initialQty: item.quantity,
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.green500,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text(
                            'Beli',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isBold;
  final Color? valueColor;

  const _InfoRow({
    required this.label,
    required this.value,
    this.isBold = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: isBold ? 14 : 13,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
              color: isBold ? AppColors.text1 : Colors.grey[600],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: isBold ? 15 : 13,
              fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
              color:
                  valueColor ?? (isBold ? AppColors.green500 : AppColors.text1),
            ),
          ),
        ),
      ],
    );
  }
}
