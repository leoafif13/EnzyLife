<?php
use Illuminate\Support\Facades\Route;
use App\Http\Controllers\Api\ProductController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\ArtikelController;
use App\Http\Controllers\Api\InfografikController;
use App\Http\Controllers\Api\ProfileController;
use App\Http\Controllers\Api\CheckoutController;
use App\Http\Controllers\Api\ReviewController;
use App\Http\Controllers\Api\TrackerController;
use App\Http\Controllers\Api\RoutineTrackerController;
use App\Http\Controllers\Api\AiPercakapanController;

Route::post('/login', [AuthController::class, 'login']);
Route::post('/login/google', [AuthController::class, 'loginGoogle']);
Route::post('/register', [AuthController::class, 'register']);
Route::post('/password/forgot', [AuthController::class, 'forgotPassword']);
Route::post('/password/reset', [AuthController::class, 'resetPassword']);

Route::middleware('auth:sanctum')->group(function () {
    Route::post('/logout', [AuthController::class, 'logout']);
    Route::get('/user', [AuthController::class, 'user']);
    Route::post('/email/verify', [AuthController::class, 'verifyEmail']);
    Route::post('/email/resend', [AuthController::class, 'resendVerificationOtp']);

    Route::middleware('verified.api')->group(function () {

        Route::get('/percakapan', [AiPercakapanController::class, 'index']);
        Route::get('/percakapan/{id}', [AiPercakapanController::class, 'show']);
        Route::post('/percakapan', [AiPercakapanController::class, 'store']);
        Route::post('/percakapan/{id}/pesan', [AiPercakapanController::class, 'sendMessage']);
        Route::post('/percakapan/{id}/simpan', [AiPercakapanController::class, 'save']);
        Route::delete('/percakapan/{id}', [AiPercakapanController::class, 'destroy']);
        Route::put('/percakapan/{id}/feedback', [AiPercakapanController::class, 'feedback']);
        
        Route::apiResource('products', ProductController::class);

        Route::get('/artikel', [ArtikelController::class, 'index']);
        Route::get('/artikel/{id}', [ArtikelController::class, 'show']);

        Route::get('/infografik', [InfografikController::class, 'index']);
        Route::get('/infografik/{id}', [InfografikController::class, 'show']);

        Route::get('/profile', [ProfileController::class, 'show']);
        Route::put('/profile', [ProfileController::class, 'update']);
        Route::put('/profile/password', [ProfileController::class, 'updatePassword']);

        Route::post('/checkout', [CheckoutController::class, 'checkout']);
        Route::get('/orders', [CheckoutController::class, 'history']);
        Route::get('/orders/status-check', [CheckoutController::class, 'statusCheck']);
        Route::post('/orders/{id}/pay', [CheckoutController::class, 'pay']);
        Route::post('/orders/{id}/resume-payment', [CheckoutController::class, 'resumePayment']);
        Route::post('/orders/{id}/cancel', [CheckoutController::class, 'cancel']);

        Route::post('/review', [ReviewController::class, 'store']);
        Route::get('/produk/{produk}/sentiment', [ReviewController::class, 'sentimentByProduct']);
        Route::get('/produk/{produk}/review-summary', [ReviewController::class, 'reviewSummary']);
        Route::post('/reviews/reanalyze', [ReviewController::class, 'reanalyze']);

        // Tracker Produk
        Route::post('/tracker', [TrackerController::class, 'store']);
        Route::get('/tracker', [TrackerController::class, 'index']);
        Route::get('/tracker/{id}', [TrackerController::class, 'show']);
        Route::put('/tracker/{id}/perpanjang', [TrackerController::class, 'perpanjang']);
        Route::put('/tracker/{id}/selesai', [TrackerController::class, 'selesai']);
        Route::put('/tracker/{id}/batalkan', [TrackerController::class, 'batalkan']);
        Route::post('/tracker/{id}/log', [TrackerController::class, 'storeLog']);
        Route::get('/tracker/{id}/logs', [TrackerController::class, 'getLogs']);
        Route::delete('/tracker/{id}/log/{logId}', [TrackerController::class, 'deleteLog']);
        Route::get('/tracker/{id}/stats', [TrackerController::class, 'stats']);

        // Routine Tracker (Siklus 7 Hari)
        Route::get('/routines/categories', [RoutineTrackerController::class, 'getCategories']);
        Route::post('/routines/setup', [RoutineTrackerController::class, 'setup']);
        Route::get('/routines/dashboard', [RoutineTrackerController::class, 'dashboard']);
        Route::post('/routines/{id}/checkin', [RoutineTrackerController::class, 'checkin']);
        Route::delete('/routines/{id}/checkin', [RoutineTrackerController::class, 'uncheckin']);
        Route::get('/routines/weekly-recap', [RoutineTrackerController::class, 'weeklyRecap']);
        Route::post('/routines/weekly-recap/submit', [RoutineTrackerController::class, 'submitRecap']);
        Route::put('/routines/reminder-time', [RoutineTrackerController::class, 'updateReminderTime']);
        Route::post('/routines/restart-cycle', [RoutineTrackerController::class, 'restartCycle']);
        Route::post('/routines/simulate-progress', [RoutineTrackerController::class, 'simulateProgress']);
    });
});



    

