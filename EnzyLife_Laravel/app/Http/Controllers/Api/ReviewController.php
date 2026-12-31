<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Http;
use App\Models\Pemesanan;
use App\Models\Review;
use App\Models\ProductTracker;

class ReviewController extends Controller
{
    /**
     * Daftar kata & frasa terlarang (SARA, ujaran kebencian, kata kasar, pelecehan).
     */
    private const FORBIDDEN_PATTERNS = [
        // Frasa ujaran kebencian & SARA
        'ujaran\s+kebencian',
        'agama\s+sesat',
        'aliran\s+sesat',
        'kristen\s+sesat',
        'islam\s+sesat',
        'anti\s+islam',
        'anti\s+kristen',
        'anti\s+katolik',
        'anti\s+hindu',
        'anti\s+budha',
        'anti\s+cina',
        'dasar\s+cina',
        'cina\s+babi',
        'cina\s+bangsat',
        'yahudi\s+laknat',
        'haram\s+jadah',
        'anak\s+haram',
        'bakar\s+hidup',
        // Kata tunggal SARA & kebencian
        'sara',
        'rasis',
        'rasisme',
        'kafir',
        'kapir',
        'negro',
        'nigger',
        'chink',
        // Kata kasar & umpatan
        'anjing',
        'anjir',
        'anjrit',
        'anying',
        'anjg',
        'ajg',
        'babi',
        'bangsat',
        'bgst',
        'bajingan',
        'keparat',
        'brengsek',
        'kampret',
        'kunyuk',
        'monyet',
        'bedebah',
        'celeng',
        'asu',
        'jancok',
        'jancuk',
        'dancok',
        'cuk',
        'cok',
        'kontol',
        'kntl',
        'memek',
        'mmk',
        'ngentot',
        'entot',
        'peju',
        'perek',
        'pelacur',
        'lonte',
        'jablay',
        'sundal',
        'bego',
        'bodoh',
        'goblok',
        'goblog',
        'tolol',
        'idiot',
        'dungu',
        'sinting',
        'geblek',
        'taik',
        'sialan',
        'fuck',
        'shit',
        'bitch',
        'asshole',
        'bastard',
        // Pelecehan & cabul
        'pelecehan',
        'perkosa',
        'pemerkosa',
        'mesum',
        'cabul',
        'sange',
        'bokep',
        'porno',
        'bugil',
        'telanjang',
        'nenen',
        'toket',
        'pentil',
        'titit',
        'peler',
        'jembut',
    ];

    private function containsForbiddenContent(?string $text): bool
    {
        if ($text === null || trim($text) === '') {
            return false;
        }

        $lower = mb_strtolower($text, 'UTF-8');
        // Normalisasi leet-speak umum & huruf berulang (>= 3x menjadi 1x)
        $leetNormalized = strtr($lower, [
            '0' => 'o',
            '1' => 'i',
            '3' => 'e',
            '4' => 'a',
            '5' => 's',
            '@' => 'a',
            '$' => 's',
        ]);

        $candidates = [
            $lower,
            preg_replace('/(.)\1{2,}/u', '$1', $lower),
            $leetNormalized,
            preg_replace('/(.)\1{2,}/u', '$1', $leetNormalized),
        ];

        $pattern = '/\b(?:' . implode('|', self::FORBIDDEN_PATTERNS) . ')\b/iu';

        foreach ($candidates as $candidate) {
            if (is_string($candidate) && preg_match($pattern, $candidate)) {
                return true;
            }
        }

        return false;
    }

    private function resolveSentiment(?string $sentimentLabel, int $rating): string
    {
        if (in_array($sentimentLabel, ['positif', 'netral', 'negatif'], true)) {
            return $sentimentLabel;
        }

        if ($rating >= 4) {
            return 'positif';
        }
        if ($rating === 3) {
            return 'netral';
        }
        return 'negatif';
    }

    public function store(Request $request)
    {
        $request->validate([
            'pemesanan_id' => 'required|exists:pemesanan,id',
            'produk_id' => 'required|exists:products,id',
            'rating' => 'required|integer|min:1|max:5',
            'komentar_aroma' => 'required|string|min:3',
            'komentar_pengiriman' => 'nullable|string',
            'tracker_id' => 'nullable|exists:product_trackers,id',
        ]);

        if (
            $this->containsForbiddenContent($request->komentar_aroma) ||
            $this->containsForbiddenContent($request->komentar_pengiriman)
        ) {
            return response()->json([
                'success' => false,
                'message' => 'Komentar tidak boleh mengandung unsur SARA, ujaran kebencian, kata kasar, atau pelecehan.',
            ], 422);
        }

        $pemesanan = Pemesanan::findOrFail(
            $request->pemesanan_id
        );

        // harus milik user login
        if ($pemesanan->user_id != auth()->id()) {
            return response()->json([
                'success' => false,
                'message' => 'Pesanan tidak ditemukan'
            ], 403);
        }

        // harus selesai
        if ($pemesanan->status_pemesanan !== 'SELESAI') {
            return response()->json([
                'success' => false,
                'message' => 'Pesanan belum selesai'
            ], 400);
        }

        // verifikasi produk adalah bagian dari pesanan
        $hasProduct = $pemesanan->detailPemesanan()->where('produk_id', $request->produk_id)->exists();
        if (!$hasProduct) {
            return response()->json([
                'success' => false,
                'message' => 'Produk tidak ditemukan dalam pesanan ini'
            ], 400);
        }

        try {
            $response = Http::timeout(3)->post(
                'http://127.0.0.1:8001/predict',
                [
                    'komentar' => $request->komentar_aroma
                ]
            );

            if ($response->successful()) {
                $sentiment = $response->json();
                $sentimentLabel = $sentiment['label'];
                $sentimentScore = $sentiment['score'];
            } else {
                $sentimentLabel = null;
                $sentimentScore = null;
            }
        } catch (\Exception $e) {
            $sentimentLabel = null;
            $sentimentScore = null;
        }

        $isVerified = false;
        $trackerId = null;

        if ($request->filled('tracker_id')) {
            $tracker = ProductTracker::where('id', $request->tracker_id)
                ->where('user_id', auth()->id())
                ->where('produk_id', $request->produk_id)
                ->first();

            if ($tracker && $tracker->status === 'SELESAI') {
                $isVerified = true;
                $trackerId = $tracker->id;
            }
        }

        $review = Review::where('pemesanan_id', $pemesanan->id)
            ->where('produk_id', $request->produk_id)
            ->first();

        if ($review) {
            $updateData = [
                'rating' => $request->rating,
                'komentar_aroma' => $request->komentar_aroma,
                'komentar_pengiriman' => $request->komentar_pengiriman,
                'sentiment_score' => $sentimentScore,
                'sentiment_label' => $sentimentLabel,
            ];
            if ($isVerified) {
                $updateData['is_verified'] = true;
                $updateData['tracker_id'] = $trackerId;
            }
            $review->update($updateData);
        } else {
            $review = Review::create([
                'user_id' => auth()->id(),
                'pemesanan_id' => $pemesanan->id,
                'produk_id' => $request->produk_id,
                'rating' => $request->rating,
                'komentar_aroma' => $request->komentar_aroma,
                'komentar_pengiriman' => $request->komentar_pengiriman,
                'sentiment_score' => $sentimentScore,
                'sentiment_label' => $sentimentLabel,
                'is_verified' => $isVerified,
                'tracker_id' => $trackerId,
            ]);
        }

        return response()->json([
            'success' => true,
            'message' => 'Review berhasil disimpan',
            'data' => $review,
        ]);
    }

    private function formatReviewComment(Review $review): array
    {
        return [
            'nama_user' => $review->user->name ?? 'Anonim',
            'rating' => $review->rating,
            'komentar' => $review->komentar_aroma,
            'komentar_pengiriman' => $review->komentar_pengiriman,
            'tanggal' => $review->created_at ? $review->created_at->format('d-m-Y') : '',
            'is_verified' => (bool) $review->is_verified,
        ];
    }

    public function sentimentByProduct($produkId)
    {
        $reviews = Review::with('user')
            ->where('produk_id', $produkId)
            ->orderBy('created_at', 'desc')
            ->get();

        $total = $reviews->count();

        if ($total == 0) {
            return response()->json([
                'total' => 0,
                'positif' => 0,
                'netral' => 0,
                'negatif' => 0,

                'comments' => [
                    'positif' => [],
                    'netral' => [],
                    'negatif' => [],
                ]
            ]);
        }

        $grouped = [
            'positif' => [],
            'netral' => [],
            'negatif' => [],
        ];

        foreach ($reviews as $review) {
            $bucket = $this->resolveSentiment($review->sentiment_label, (int) $review->rating);
            $grouped[$bucket][] = $this->formatReviewComment($review);
        }

        $positif = count($grouped['positif']);
        $netral = count($grouped['netral']);
        $negatif = count($grouped['negatif']);

        return response()->json([
            'total' => $total,

            'positif' => round(($positif / $total) * 100, 1),
            'netral' => round(($netral / $total) * 100, 1),
            'negatif' => round(($negatif / $total) * 100, 1),

            'comments' => $grouped,
        ]);
    }

    public function reviewSummary($produkId)
    {
        $reviews = Review::with('user')
            ->where('produk_id', $produkId)
            ->orderBy('created_at', 'desc')
            ->get();

        $total = $reviews->count();

        if ($total == 0) {
            return response()->json([
                'average_rating' => 0,
                'total_review' => 0,

                'positif' => 0,
                'netral' => 0,
                'negatif' => 0,

                'comments' => [
                    'positif' => [],
                    'netral' => [],
                    'negatif' => [],
                ]
            ]);
        }

        $grouped = [
            'positif' => [],
            'netral' => [],
            'negatif' => [],
        ];

        foreach ($reviews as $review) {
            $bucket = $this->resolveSentiment($review->sentiment_label, (int) $review->rating);
            $grouped[$bucket][] = $this->formatReviewComment($review);
        }

        $positif = count($grouped['positif']);
        $netral = count($grouped['netral']);
        $negatif = count($grouped['negatif']);

        return response()->json([
            'average_rating' => round(
                $reviews->avg('rating'),
                1
            ),

            'total_review' => $total,

            'positif' => round(($positif / $total) * 100, 1),
            'netral' => round(($netral / $total) * 100, 1),
            'negatif' => round(($negatif / $total) * 100, 1),

            'comments' => $grouped,
        ]);
    }

    public function reanalyze()
    {
        $reviews = Review::whereNull('sentiment_label')
            ->get();

        $processed = 0;

        foreach ($reviews as $review) {

            try {

                $response = Http::timeout(5)->post(
                    'http://127.0.0.1:8001/predict',
                    [
                        'komentar' => $review->komentar_aroma
                    ]
                );

                if ($response->successful()) {

                    $sentiment = $response->json();

                    $review->update([
                        'sentiment_label' => $sentiment['label'],
                        'sentiment_score' => $sentiment['score'],
                    ]);

                    $processed++;
                }

            } catch (\Exception $e) {
                continue;
            }
        }

        return response()->json([
            'success' => true,
            'processed' => $processed
        ]);
    }
}