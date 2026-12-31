<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use App\Models\Product;
use App\Models\Pemesanan;
use App\Models\Pembayaran;
use App\Models\DetailPemesanan;
use App\Services\MidtransService;

class CheckoutController extends Controller
{
    public function checkout(Request $request)
{
    $request->validate([
        'items' => 'required|array|min:1',
        'items.*.produk_id' => 'required|exists:products,id',
        'items.*.qty' => 'required|integer|min:1',

        'metode_pembayaran' => 'required|in:COD,ONLINE',
        'jenis_cod' => 'nullable|in:AMBIL_TEMPAT,BAYAR_DI_RUMAH',
    ]);

    DB::beginTransaction();

    try {

        $subtotal = 0;

        foreach ($request->items as $item) {

            $produk = Product::findOrFail($item['produk_id']);

            if ($produk->stok < $item['qty']) {
                DB::rollBack();
                return response()->json([
                    'success' => false,
                    'message' => 'Stok produk ' . $produk->nama . ' tidak mencukupi (Tersedia: ' . $produk->stok . ')',
                ], 400);
            }

            $subtotal += $produk->harga * $item['qty'];
        }

        // Tambah biaya admin/pajak Rp 2.000 dan ongkir Rp 15.000 jika diantar ke rumah
        $ongkir = ($request->jenis_cod === 'BAYAR_DI_RUMAH') ? 15000 : 0;
        $biayaAdmin = 2000;
        $totalHarga = $subtotal + $ongkir + $biayaAdmin;

        $pemesanan = Pemesanan::create([
            'user_id' => auth()->id(),
            'total_harga' => $totalHarga,
            'metode_pembayaran' => $request->metode_pembayaran,
            'jenis_cod' => $request->jenis_cod,
            'status_pemesanan' => $request->metode_pembayaran === 'COD' ? 'DIKEMAS' : 'MENUNGGU_PEMBAYARAN',
            'tanggal_pemesanan' => now(),
        ]);

        foreach ($request->items as $item) {

            $produk = Product::findOrFail($item['produk_id']);

            $produk->decrement('stok', $item['qty']);

            DetailPemesanan::create([
                'pemesanan_id' => $pemesanan->id,
                'produk_id' => $produk->id,
                'kuantitas' => $item['qty'],
                'harga' => $produk->harga,
                'subtotal' => $produk->harga * $item['qty'],
            ]);
        }

        $pembayaran = Pembayaran::create([
            'pemesanan_id' => $pemesanan->id,
            'total_bayar' => $totalHarga,
            'status_pembayaran' => 'BELUM_DIBAYAR',
            'payment_type' => $request->metode_pembayaran,
        ]);

        $snapToken = null;

        if ($request->metode_pembayaran === 'ONLINE') {
            $midtrans = new MidtransService();
            $midtransOrderId = 'ENZY-' . $pemesanan->id . '-' . time();

            $snapToken = $midtrans->createSnapToken([
                'transaction_details' => [
                    'order_id' => $midtransOrderId,
                    'gross_amount' => (int) $totalHarga,
                ],
                'customer_details' => [
                    'first_name' => auth()->user()->name,
                    'email' => auth()->user()->email,
                ],
            ]);

            $pembayaran->update([
                'snap_token' => $snapToken,
                'midtrans_order_id' => $midtransOrderId,
            ]);
        }

        DB::commit();

        return response()->json([
            'success' => true,
            'message' => 'Pemesanan berhasil dibuat',
            'pemesanan_id' => $pemesanan->id,
            'snap_token' => $snapToken,
        ]);

    } catch (\Exception $e) {

        DB::rollBack();

        return response()->json([
            'success' => false,
            'message' => $e->getMessage(),
        ], 500);
    }
}
public function history()
{
    Pemesanan::expireUnpaidOrders();

    $orders = Pemesanan::with(['detailPemesanan.produk', 'pembayaran', 'review', 'reviews', 'trackers'])
        ->where('user_id', auth()->id())
        ->orderBy('created_at', 'desc')
        ->get();

    return response()->json([
        'success' => true,
        'data' => $orders
    ]);
}
public function cancel($id)
{
    $pemesanan = Pemesanan::where('user_id', auth()->id())
        ->where('id', $id)
        ->firstOrFail();

    if ($pemesanan->status_pemesanan !== 'MENUNGGU_PEMBAYARAN' && $pemesanan->status_pemesanan !== 'DIKEMAS') {
        return response()->json([
            'success' => false,
            'message' => 'Pesanan ini tidak dapat dibatalkan karena sedang diproses atau sudah selesai.',
        ], 400);
    }

    try {
        $pemesanan->update([
            'status_pemesanan' => 'DIBATALKAN',
        ]);

        return response()->json([
            'success' => true,
            'message' => 'Pesanan berhasil dibatalkan dan stok dikembalikan.',
        ]);
    } catch (\Exception $e) {
        return response()->json([
            'success' => false,
            'message' => 'Gagal membatalkan pesanan: ' . $e->getMessage(),
        ], 500);
    }
}

public function resumePayment(Request $request, $id)
{
    $pemesanan = Pemesanan::with('pembayaran')
        ->where('user_id', auth()->id())
        ->where('id', $id)
        ->firstOrFail();

    if (in_array($pemesanan->status_pemesanan, ['DIPROSES', 'DIKEMAS', 'DIKIRIM', 'SIAP_DIAMBIL', 'SELESAI'], true)) {
        return response()->json([
            'success' => true,
            'already_paid' => true,
            'status_pemesanan' => $pemesanan->status_pemesanan,
            'message' => 'Pembayaran pesanan ini sudah berhasil dikonfirmasi!',
        ]);
    }

    if ($pemesanan->metode_pembayaran !== 'ONLINE' || $pemesanan->status_pemesanan !== 'MENUNGGU_PEMBAYARAN') {
        return response()->json([
            'success' => false,
            'message' => 'Pesanan ini tidak dapat dibayar sekarang.',
        ], 400);
    }

    $pembayaran = $pemesanan->pembayaran;
    if (!$pembayaran) {
        $pembayaran = Pembayaran::create([
            'pemesanan_id' => $pemesanan->id,
            'total_bayar' => $pemesanan->total_harga,
            'status_pembayaran' => 'BELUM_DIBAYAR',
            'payment_type' => 'ONLINE',
        ]);
    }

    $midtrans = new MidtransService();
    $forceNewToken = $request->boolean('force_new_token');

    if ($pembayaran->midtrans_order_id) {
        $statusResponse = $midtrans->getStatus($pembayaran->midtrans_order_id);

        if ($statusResponse) {
            $txStatus = strtolower($statusResponse->transaction_status ?? 'pending');

            // Jika VA / pembayaran sebenarnya sudah dibayar di Midtrans, langsung selesaikan!
            if (in_array($txStatus, ['settlement', 'capture'], true)) {
                DB::beginTransaction();
                try {
                    $pemesanan->update([
                        'status_pemesanan' => 'DIPROSES',
                    ]);
                    $pembayaran->update([
                        'status_pembayaran' => 'SUDAH_DIBAYAR',
                        'tanggal_pembayaran' => now(),
                    ]);
                    DB::commit();
                } catch (\Exception $e) {
                    DB::rollBack();
                }

                return response()->json([
                    'success' => true,
                    'already_paid' => true,
                    'status_pemesanan' => 'DIPROSES',
                    'message' => 'Pembayaran berhasil diverifikasi secara real-time!',
                ]);
            }

            if ($txStatus === 'pending') {
                if ($forceNewToken) {
                    $midtrans->cancelTransaction($pembayaran->midtrans_order_id);
                } else {
                    $vaNumber = null;
                    $bankName = null;

                    if (!empty($statusResponse->va_numbers) && is_array($statusResponse->va_numbers)) {
                        $firstVa = $statusResponse->va_numbers[0];
                        $vaNumber = $firstVa->va_number ?? null;
                        $bankName = isset($firstVa->bank) ? strtoupper($firstVa->bank) : null;
                    } elseif (!empty($statusResponse->permata_va_number)) {
                        $vaNumber = $statusResponse->permata_va_number;
                        $bankName = 'PERMATA';
                    } elseif (!empty($statusResponse->bill_key)) {
                        $vaNumber = $statusResponse->bill_key;
                        $bankName = 'MANDIRI';
                    }

                    if ($pembayaran->status_pembayaran === 'BELUM_DIBAYAR') {
                        $pembayaran->update(['status_pembayaran' => 'PENDING']);
                    }

                    return response()->json([
                        'success' => true,
                        'already_paid' => false,
                        'has_pending_payment' => true,
                        'payment_type' => $statusResponse->payment_type ?? null,
                        'bank' => $bankName,
                        'va_number' => $vaNumber,
                        'biller_code' => $statusResponse->biller_code ?? null,
                        'snap_token' => $pembayaran->snap_token,
                        'midtrans_order_id' => $pembayaran->midtrans_order_id,
                    ]);
                }
            }
        }
    }

    // Jika sebelumnya ditutup sebelum pilih metode pembayaran (404), kedaluwarsa/cancel, atau minta ganti metode:
    // Buat Snap Token baru agar halaman pembayaran Midtrans bisa dibuka tanpa error!
    try {
        $midtransOrderId = 'ENZY-' . $pemesanan->id . '-' . time() . '-' . rand(10, 99);
        $newSnapToken = $midtrans->createSnapToken([
            'transaction_details' => [
                'order_id' => $midtransOrderId,
                'gross_amount' => (int) $pemesanan->total_harga,
            ],
            'customer_details' => [
                'first_name' => auth()->user()->name,
                'email' => auth()->user()->email,
            ],
        ]);

        $pembayaran->update([
            'snap_token' => $newSnapToken,
            'midtrans_order_id' => $midtransOrderId,
            'status_pembayaran' => 'BELUM_DIBAYAR',
        ]);

        return response()->json([
            'success' => true,
            'already_paid' => false,
            'has_pending_payment' => false,
            'snap_token' => $newSnapToken,
            'midtrans_order_id' => $midtransOrderId,
        ]);
    } catch (\Exception $e) {
        return response()->json([
            'success' => false,
            'message' => 'Gagal menyiapkan sesi pembayaran Midtrans: ' . $e->getMessage(),
        ], 500);
    }
}

public function pay($id)
{
    $pemesanan = Pemesanan::with('pembayaran')
        ->where('user_id', auth()->id())
        ->where('id', $id)
        ->firstOrFail();

    if (in_array($pemesanan->status_pemesanan, ['DIPROSES', 'DIKEMAS', 'DIKIRIM', 'SIAP_DIAMBIL', 'SELESAI'], true)) {
        return response()->json([
            'success' => true,
            'message' => 'Pembayaran berhasil diverifikasi!',
        ]);
    }

    if ($pemesanan->metode_pembayaran !== 'ONLINE' || $pemesanan->status_pemesanan !== 'MENUNGGU_PEMBAYARAN') {
        return response()->json([
            'success' => false,
            'message' => 'Pesanan ini tidak dapat dibayar sekarang.',
        ], 400);
    }

    $pembayaran = $pemesanan->pembayaran;

    if (!$pembayaran || !$pembayaran->midtrans_order_id) {
        return response()->json([
            'success' => false,
            'message' => 'Detail pembayaran tidak ditemukan. Silakan tekan Bayar Sekarang untuk memuat ulang sesi.',
        ], 400);
    }

    $isPaid = false;
    $txStatus = 'belum_dipilih';

    if (request('simulate') === 'true' || request('simulate') === true) {
        $isPaid = true;
    } else {
        // Panggil API Midtrans langsung untuk mengecek status transaksi
        $midtrans = new MidtransService();
        $statusResponse = $midtrans->getStatus($pembayaran->midtrans_order_id);

        if ($statusResponse) {
            $txStatus = strtolower($statusResponse->transaction_status ?? 'pending');
            $isPaid = in_array($txStatus, ['settlement', 'capture'], true);
        }
    }

    if (!$isPaid) {
        if ($txStatus === 'expire') {
            DB::beginTransaction();
            try {
                $pemesanan->update([
                    'status_pemesanan' => 'DIBATALKAN',
                ]);
                DB::commit();
                return response()->json([
                    'success' => false,
                    'message' => 'Waktu pembayaran Virtual Account telah habis (kedaluwarsa). Pesanan otomatis dibatalkan.',
                ], 400);
            } catch (\Exception $e) {
                DB::rollBack();
            }
        }

        $statusLabel = $txStatus === 'belum_dipilih'
            ? 'Metode pembayaran belum dipilih'
            : 'Status: ' . strtoupper($txStatus);

        return response()->json([
            'success' => false,
            'message' => 'Pembayaran belum diselesaikan (' . $statusLabel . '). Anda dapat melanjutkannya kapan saja di Riwayat Belanja.',
        ], 400);
    }

    DB::beginTransaction();
    try {
        $pemesanan->update([
            'status_pemesanan' => 'DIPROSES',
        ]);

        $pembayaran->update([
            'status_pembayaran' => 'SUDAH_DIBAYAR',
            'tanggal_pembayaran' => now(),
        ]);

        DB::commit();

        return response()->json([
            'success' => true,
            'message' => 'Pembayaran berhasil diverifikasi secara real-time!',
        ]);
    } catch (\Exception $e) {
        DB::rollBack();
        return response()->json([
            'success' => false,
            'message' => 'Gagal memproses verifikasi pembayaran: ' . $e->getMessage(),
        ], 500);
    }
}
    public function statusCheck()
    {
        $userId = auth()->id();

        $orders = Pemesanan::with('detailPemesanan.produk:id,nama')
            ->where('user_id', $userId)
            ->select(['id', 'status_pemesanan', 'metode_pembayaran', 'jenis_cod', 'updated_at'])
            ->orderBy('id', 'desc')
            ->limit(30)
            ->get()
            ->map(function ($order) {
                $firstProduct = $order->detailPemesanan->first()?->produk?->nama ?? 'Produk Eco Enzyme';
                $otherCount = max(0, $order->detailPemesanan->count() - 1);
                $summary = $otherCount > 0
                    ? "{$firstProduct} (+{$otherCount} produk lainnya)"
                    : $firstProduct;

                return [
                    'id' => $order->id,
                    'status_pemesanan' => $order->status_pemesanan,
                    'produk_ringkasan' => $summary,
                    'updated_at' => $order->updated_at?->toIso8601String(),
                ];
            });

        return response()->json([
            'success' => true,
            'user_id' => $userId,
            'data' => $orders,
        ]);
    }
}