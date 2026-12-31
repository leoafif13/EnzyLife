import 'package:flutter/material.dart';
import '../app_color.dart';
import '../config/app_config.dart';
import '../widgets/sub_page_appbar.dart';
import '../services/api_service.dart';

typedef UlasanPage = UlasanScreen;

class UlasanScreen extends StatefulWidget {
  final String productName;
  final dynamic orderId;
  final int productId;
  final String? productImage;
  final int? existingRating;
  final String? existingComment;
  final String? existingTags;
  final bool isPickup;
  final int? trackerId;
  final bool isSimulation;

  const UlasanScreen({
    super.key,
    required this.productName,
    required this.orderId,
    required this.productId,
    this.productImage,
    this.existingRating,
    this.existingComment,
    this.existingTags,
    this.isPickup = false,
    this.trackerId,
    this.isSimulation = false,
  });

  @override
  State<UlasanScreen> createState() => _UlasanScreenState();
}

class _UlasanScreenState extends State<UlasanScreen> {
  int _rating          = 0;
  bool _isLoading      = false;
  bool _isEditing      = false;
  final _komentarAromaCtrl = TextEditingController();
  final _komentarPengirimanCtrl = TextEditingController();
  final List<String>   _selectedAromaTags = [];
  final List<String>   _selectedPengirimanTags = [];

  bool get _isReadOnly => widget.existingRating != null && !_isEditing && !widget.isSimulation;

  static final RegExp _forbiddenWordsRegex = RegExp(
    r'\b(?:'
    r'ujaran\s+kebencian|agama\s+sesat|aliran\s+sesat|kristen\s+sesat|islam\s+sesat|'
    r'anti\s+islam|anti\s+kristen|anti\s+katolik|anti\s+hindu|anti\s+budha|anti\s+cina|'
    r'dasar\s+cina|cina\s+babi|cina\s+bangsat|yahudi\s+laknat|haram\s+jadah|anak\s+haram|bakar\s+hidup|'
    r'sara|rasis|rasisme|kafir|kapir|negro|nigger|chink|'
    r'anjing|anjir|anjrit|anying|anjg|ajg|babi|bangsat|bgst|bajingan|keparat|brengsek|kampret|kunyuk|'
    r'monyet|bedebah|celeng|asu|jancok|jancuk|dancok|cuk|cok|kontol|kntl|memek|mmk|ngentot|entot|'
    r'peju|perek|pelacur|lonte|jablay|sundal|bego|bodoh|goblok|goblog|tolol|idiot|dungu|sinting|geblek|'
    r'taik|sialan|fuck|shit|bitch|asshole|bastard|'
    r'pelecehan|perkosa|pemerkosa|mesum|cabul|sange|bokep|porno|bugil|telanjang|nenen|toket|pentil|titit|peler|jembut'
    r')\b',
    caseSensitive: false,
  );

  static bool _containsForbiddenContent(String text) {
    if (text.trim().isEmpty) return false;
    final lower = text.toLowerCase();
    final collapsed = lower.replaceAllMapped(RegExp(r'(.)\1{2,}'), (m) => m.group(1)!);
    final leet = lower
        .replaceAll('0', 'o')
        .replaceAll('1', 'i')
        .replaceAll('3', 'e')
        .replaceAll('4', 'a')
        .replaceAll('5', 's')
        .replaceAll('@', 'a')
        .replaceAll('\$', 's');
    final leetCollapsed = leet.replaceAllMapped(RegExp(r'(.)\1{2,}'), (m) => m.group(1)!);

    return _forbiddenWordsRegex.hasMatch(lower) ||
        _forbiddenWordsRegex.hasMatch(collapsed) ||
        _forbiddenWordsRegex.hasMatch(leet) ||
        _forbiddenWordsRegex.hasMatch(leetCollapsed);
  }

  // Tag cepat
  static const _quickTagsAroma = [
    'Produk sesuai deskripsi',
    'Kualitas bagus',
    'Akan beli lagi',
    'Aroma segar',
  ];

  static const _quickTagsPengiriman = [
    'Pengiriman cepat',
    'Kemasan aman',
    'Harga worth it',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.existingRating != null) {
      _rating = widget.existingRating!;
    }
    if (widget.existingComment != null) {
      _komentarAromaCtrl.text = widget.existingComment!;
      for (final tag in _quickTagsAroma) {
        if (widget.existingComment!.contains(tag)) {
          _selectedAromaTags.add(tag);
        }
      }
    }
    if (!widget.isPickup && widget.existingTags != null) {
      _komentarPengirimanCtrl.text = widget.existingTags!;
      for (final tag in _quickTagsPengiriman) {
        if (widget.existingTags!.contains(tag)) {
          _selectedPengirimanTags.add(tag);
        }
      }
    }
  }

  static const _ratingLabels = ['', 'Sangat Buruk', 'Buruk', 'Cukup', 'Bagus', 'Sangat Bagus'];

  @override
  void dispose() {
    _komentarAromaCtrl.dispose();
    _komentarPengirimanCtrl.dispose();
    super.dispose();
  }

  Future<void> _kirim() async {
    if (_rating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Pilih rating terlebih dahulu'),
          backgroundColor: Colors.red[400],
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    final komentarAromaText = _komentarAromaCtrl.text.trim();
    String finalAroma = komentarAromaText;
    if (_selectedAromaTags.isNotEmpty) {
      final missingTags = _selectedAromaTags
          .where((t) => !finalAroma.contains(t))
          .toList();
      if (missingTags.isNotEmpty) {
        final tagsStr = missingTags.join(', ');
        finalAroma = finalAroma.isNotEmpty ? '$finalAroma ($tagsStr)' : tagsStr;
      }
    }

    if (finalAroma.isEmpty || finalAroma.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Tulis komentar aroma minimal 3 karakter'),
          backgroundColor: Colors.red[400],
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    String finalPengiriman = '';
    if (!widget.isPickup) {
      finalPengiriman = _komentarPengirimanCtrl.text.trim();
      if (_selectedPengirimanTags.isNotEmpty) {
        final missingTags = _selectedPengirimanTags
            .where((t) => !finalPengiriman.contains(t))
            .toList();
        if (missingTags.isNotEmpty) {
          final tagsStr = missingTags.join(', ');
          finalPengiriman = finalPengiriman.isNotEmpty ? '$finalPengiriman ($tagsStr)' : tagsStr;
        }
      }
    }

    if (_containsForbiddenContent(komentarAromaText) ||
        _containsForbiddenContent(finalPengiriman)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Komentar tidak boleh mengandung unsur SARA, ujaran kebencian, kata kasar, atau pelecehan.',
          ),
          backgroundColor: Colors.red[600],
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    // Mode Simulasi Tracker: jangan kirim atau simpan ke database sama sekali!
    if (widget.isSimulation) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(color: AppColors.green50, shape: BoxShape.circle),
                child: const Icon(Icons.science_rounded, size: 38, color: AppColors.green500),
              ),
              const SizedBox(height: 16),
              const Text(
                'Simulasi Ulasan Berhasil!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.text1),
              ),
              const SizedBox(height: 8),
              Text(
                'Ini adalah preview mode simulasi. Ulasan tidak dikirim ke database sehingga pesanan asli Anda tetap bisa diulas secara nyata.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.grey[600], height: 1.5),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    Navigator.of(context).pop(false);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.green500,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Selesai Preview', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    final orderIdInt = int.tryParse(widget.orderId.toString());
    if (orderIdInt == null) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('ID Pesanan tidak valid'),
          backgroundColor: Colors.red[400],
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    final response = await ApiService.submitReview(
      orderId: orderIdInt,
      productId: widget.productId,
      rating: _rating,
      komentarAroma: finalAroma,
      komentarPengiriman: finalPengiriman.isNotEmpty ? finalPengiriman : null,
      trackerId: widget.trackerId,
    );

    setState(() => _isLoading = false);

    if (!mounted) return;

    if (response != null && response['success'] == true) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72, height: 72,
                decoration: const BoxDecoration(color: AppColors.green50, shape: BoxShape.circle),
                child: const Icon(Icons.check_circle_outline_rounded,
                    size: 40, color: AppColors.green500),
              ),
              const SizedBox(height: 16),
              const Text('Ulasan Terkirim!',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800,
                      color: AppColors.text1)),
              const SizedBox(height: 8),
              Text('Terima kasih atas ulasanmu. Ulasanmu sangat membantu pembeli lain.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Colors.grey[600], height: 1.5)),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    Navigator.of(context).pop(true); // Kembali ke riwayat belanja dengan refresh
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.green500,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Kembali', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      final errorMessage = response?['message'] ?? 'Gagal mengirim ulasan. Silakan coba lagi.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: Colors.red[400],
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgPage,
      appBar: SubPageAppBar(title: _isReadOnly ? 'Detail Ulasan' : 'Tulis Ulasan'),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  if (widget.isSimulation)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.amber.shade400),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.science_rounded, color: Colors.amber.shade800, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Mode Simulasi (Demo) — Ulasan tidak disimpan ke database.',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: Colors.amber.shade900,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  if (widget.trackerId != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.green200),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.verified_rounded, color: AppColors.green900, size: 20),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Ulasan Terverifikasi Tracker Selesai ✅',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.green900,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // ── Info produk ─────────────────────
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.bgCard,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: AppColors.cardShadow,
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: 56, height: 56,
                            color: AppColors.green50,
                            child: widget.productImage != null && widget.productImage!.isNotEmpty
                                ? Image.network(
                                    '${AppConfig.webBaseUrl}/gambar/produk/${widget.productImage!.split('/').last}',
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Icon(
                                      Icons.image_outlined,
                                      size: 24,
                                      color: AppColors.green500.withOpacity(0.3),
                                    ),
                                  )
                                : Icon(Icons.image_outlined, size: 24,
                                    color: AppColors.green500.withOpacity(0.3)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(widget.productName,
                                  style: const TextStyle(fontSize: 14,
                                      fontWeight: FontWeight.w700, color: AppColors.text1)),
                              const SizedBox(height: 4),
                              Text('Order #${widget.orderId}',
                                  style: TextStyle(fontSize: 12, color: Colors.grey[500])),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ── Rating bintang ──────────────────
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.bgCard,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: AppColors.cardShadow,
                    ),
                    child: Column(
                      children: [
                        const Text('Seberapa puas kamu dengan produk ini?',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600,
                                color: AppColors.text1)),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(5, (i) {
                            final star = i + 1;
                            return GestureDetector(
                              onTap: _isReadOnly ? null : () => setState(() => _rating = star),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4),
                                child: AnimatedScale(
                                  scale: _rating >= star ? 1.2 : 1.0,
                                  duration: const Duration(milliseconds: 150),
                                  child: Icon(
                                    _rating >= star
                                        ? Icons.star_rounded
                                        : Icons.star_outline_rounded,
                                    size: 40,
                                    color: _rating >= star
                                        ? const Color(0xFFFFC107)
                                        : Colors.grey[300],
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 10),
                        AnimatedOpacity(
                          opacity: _rating > 0 ? 1.0 : 0.0,
                          duration: const Duration(milliseconds: 200),
                          child: Text(
                            _rating > 0 ? _ratingLabels[_rating] : '',
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600,
                                color: AppColors.green500),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ── SEKSI 1: AROMA ─────────────────────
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
                        const Row(
                          children: [
                            Icon(Icons.bubble_chart_outlined, color: AppColors.green500, size: 20),
                            SizedBox(width: 8),
                            Text('Produk',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700,
                                    color: AppColors.text1)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text('Pilih yang sesuai (opsional)',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                                color: AppColors.text2)),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8, runSpacing: 8,
                          children: _quickTagsAroma.map((tag) {
                            final selected = _selectedAromaTags.contains(tag);
                            return GestureDetector(
                              onTap: _isReadOnly ? null : () => setState(() {
                                if (selected) {
                                  _selectedAromaTags.remove(tag);
                                } else {
                                  _selectedAromaTags.add(tag);
                                }
                              }),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 7),
                                decoration: BoxDecoration(
                                  color: selected ? AppColors.green500 : AppColors.bgPage,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: selected ? AppColors.green500 : AppColors.border,
                                    width: selected ? 1.5 : 1,
                                  ),
                                ),
                                child: Text(tag,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: selected
                                          ? FontWeight.w600 : FontWeight.w400,
                                      color: selected ? Colors.white : AppColors.text2,
                                    )),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
                        const Text('Komentar Produk',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                                color: AppColors.text1)),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _komentarAromaCtrl,
                          maxLines: 3,
                          maxLength: 300,
                          readOnly: _isReadOnly,
                          enabled: !_isReadOnly,
                          style: const TextStyle(fontSize: 13, color: AppColors.text1),
                          decoration: InputDecoration(
                            hintText: 'Bagaimana produk eco enzyme menurutmu?\n(Contoh: Produk memiliki aroma yang sangat segar dan alami)',
                            hintStyle: TextStyle(color: Colors.grey[400],
                                fontSize: 12, height: 1.5),
                            filled: true,
                            fillColor: AppColors.bgPage,
                            contentPadding: const EdgeInsets.all(12),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none),
                            focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(
                                    color: AppColors.green500, width: 1.5)),
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (!widget.isPickup) ...[
                    const SizedBox(height: 16),

                    // ── SEKSI 2: PENGIRIMAN ─────────────────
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
                          const Row(
                            children: [
                              Icon(Icons.local_shipping_outlined, color: AppColors.green500, size: 20),
                              SizedBox(width: 8),
                              Text('Pengiriman & Pelayanan',
                                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700,
                                      color: AppColors.text1)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const Text('Pilih yang sesuai (opsional)',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                                  color: AppColors.text2)),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8, runSpacing: 8,
                            children: _quickTagsPengiriman.map((tag) {
                              final selected = _selectedPengirimanTags.contains(tag);
                              return GestureDetector(
                                onTap: _isReadOnly ? null : () => setState(() {
                                  if (selected) {
                                    _selectedPengirimanTags.remove(tag);
                                  } else {
                                    _selectedPengirimanTags.add(tag);
                                  }
                                }),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 150),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: selected ? AppColors.green500 : AppColors.bgPage,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: selected ? AppColors.green500 : AppColors.border,
                                      width: selected ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Text(tag,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: selected
                                            ? FontWeight.w600 : FontWeight.w400,
                                        color: selected ? Colors.white : AppColors.text2,
                                      )),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 16),
                          const Text('Komentar Pengiriman & Pelayanan',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
                                  color: AppColors.text1)),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _komentarPengirimanCtrl,
                            maxLines: 3,
                            maxLength: 300,
                            readOnly: _isReadOnly,
                            enabled: !_isReadOnly,
                            style: const TextStyle(fontSize: 13, color: AppColors.text1),
                            decoration: InputDecoration(
                              hintText: 'Bagaimana kecepatan pengiriman, kemasan, atau respon seller?\n(Contoh: Kemasan sangat aman dengan bubble wrap, pengiriman cepat)',
                              hintStyle: TextStyle(color: Colors.grey[400],
                                  fontSize: 12, height: 1.5),
                              filled: true,
                              fillColor: AppColors.bgPage,
                              contentPadding: const EdgeInsets.all(12),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none),
                              focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                      color: AppColors.green500, width: 1.5)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],


                ],
              ),
            ),
          ),

          // ── Tombol kirim / ubah ─────────────────────
          Container(
            decoration: BoxDecoration(
              color: AppColors.bgCard,
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08),
                  blurRadius: 12, offset: const Offset(0, -2))],
            ),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: _isReadOnly
                  ? OutlinedButton.icon(
                      onPressed: () => setState(() => _isEditing = true),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text(
                        'Ubah Ulasan',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.green700,
                        side: const BorderSide(color: AppColors.green500, width: 1.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    )
                  : ElevatedButton(
                      onPressed: _isLoading ? null : _kirim,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.green500,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: AppColors.green500.withOpacity(0.5),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      child: _isLoading
                          ? const SizedBox(width: 22, height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.5,
                                  color: Colors.white))
                          : Text(
                              widget.isSimulation
                                  ? 'Simulasikan Kirim Ulasan'
                                  : (_isEditing ? 'Simpan Perubahan Ulasan' : 'Kirim Ulasan'),
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}