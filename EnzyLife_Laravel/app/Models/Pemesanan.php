<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Factories\HasFactory;

class Pemesanan extends Model
{
    use HasFactory;
    protected $table = 'pemesanan';

    protected $fillable = [
        'user_id',
        'total_harga',
        'metode_pembayaran',
        'jenis_cod',
        'status_pemesanan',
        'tanggal_pemesanan',
    ];

    protected static function booted()
    {
        static::updated(function ($pemesanan) {
            if ($pemesanan->wasChanged('status_pemesanan') && $pemesanan->status_pemesanan === 'DIBATALKAN') {
                // 1. Cancel payment if exists
                if ($pemesanan->pembayaran && $pemesanan->pembayaran->status_pembayaran !== 'CANCEL') {
                    $pemesanan->pembayaran->update([
                        'status_pembayaran' => 'CANCEL',
                    ]);
                }

                // 2. Return product stock
                foreach ($pemesanan->detailPemesanan as $detail) {
                    $produk = $detail->produk;
                    if ($produk) {
                        $produk->increment('stok', $detail->kuantitas);
                    }
                }
            }
        });
    }

    public static function expireUnpaidOrders()
    {
        try {
            $pendingOrders = self::where('metode_pembayaran', 'ONLINE')
                ->where('status_pemesanan', 'MENUNGGU_PEMBAYARAN')
                ->with('pembayaran')
                ->get();

            $midtrans = new \App\Services\MidtransService();

            foreach ($pendingOrders as $pemesanan) {
                $pembayaran = $pemesanan->pembayaran;

                // 1. Cek status real-time di Midtrans terlebih dahulu (termasuk jika VA sudah dibayar!)
                if ($pembayaran && $pembayaran->midtrans_order_id) {
                    $statusResponse = $midtrans->getStatus($pembayaran->midtrans_order_id);
                    if ($statusResponse) {
                        $txStatus = strtolower($statusResponse->transaction_status ?? 'pending');

                        if (in_array($txStatus, ['settlement', 'capture'], true)) {
                            $pemesanan->update([
                                'status_pemesanan' => 'DIPROSES',
                            ]);
                            $pembayaran->update([
                                'status_pembayaran' => 'SUDAH_DIBAYAR',
                                'tanggal_pembayaran' => now(),
                            ]);
                            continue;
                        }

                        if ($txStatus === 'pending' && $pembayaran->status_pembayaran === 'BELUM_DIBAYAR') {
                            $pembayaran->update([
                                'status_pembayaran' => 'PENDING',
                            ]);
                        }

                        if ($txStatus === 'expire') {
                            $pemesanan->update([
                                'status_pemesanan' => 'DIBATALKAN',
                            ]);
                            continue;
                        }
                    }
                }

                // 2. Jika sudah lewat 24 jam dan belum dibayar, batalkan otomatis
                if ($pemesanan->created_at && $pemesanan->created_at->lt(now()->subDay())) {
                    $pemesanan->update([
                        'status_pemesanan' => 'DIBATALKAN',
                    ]);
                }
            }
        } catch (\Exception $e) {
            // Silence DB exceptions during migration/setup
        }
    }

    public function user()
    {
        return $this->belongsTo(User::class);
    }

    public function detailPemesanan()
    {
        return $this->hasMany(DetailPemesanan::class);
    }

    public function pembayaran()
    {
        return $this->hasOne(Pembayaran::class);
    }

    public function review()
    {
        return $this->hasOne(Review::class);
    }

    public function reviews()
    {
        return $this->hasMany(Review::class);
    }

    public function trackers()
    {
        return $this->hasMany(ProductTracker::class, 'pemesanan_id');
    }
}