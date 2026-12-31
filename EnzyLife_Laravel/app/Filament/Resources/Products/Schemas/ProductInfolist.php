<?php

namespace App\Filament\Resources\Products\Schemas;

use Filament\Infolists\Components\ImageEntry;
use Filament\Infolists\Components\TextEntry;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Schema;

class ProductInfolist
{
    public static function configure(Schema $schema): Schema
    {
        return $schema
            ->components([
                Section::make('Informasi Produk')
                    ->schema([
                        ImageEntry::make('gambar')
                            ->label('Gambar Produk')
                            ->disk('public')
                            ->imageHeight(200)
                            ->columnSpanFull(),

                        TextEntry::make('nama')
                            ->label('Nama Produk')
                            ->weight('bold'),

                        TextEntry::make('harga')
                            ->label('Harga')
                            ->money('IDR'),

                        TextEntry::make('stok')
                            ->label('Jumlah Stok')
                            ->suffix(' pcs'),

                        TextEntry::make('kategori')
                            ->label('Kategori Penggunaan')
                            ->badge()
                            ->color('success')
                            ->placeholder('-'),

                        TextEntry::make('deskripsi')
                            ->label('Deskripsi Produk')
                            ->placeholder('-')
                            ->columnSpanFull(),
                    ])
                    ->columns(2),

                Section::make('Spesifikasi Detail Produk')
                    ->schema([
                        TextEntry::make('spesifikasi.Volume')
                            ->label('Volume')
                            ->placeholder('-'),

                        TextEntry::make('spesifikasi.Bahan')
                            ->label('Bahan Utama')
                            ->placeholder('-'),

                        TextEntry::make('spesifikasi.Lama Fermentasi')
                            ->label('Lama Fermentasi')
                            ->placeholder('-'),

                        TextEntry::make('spesifikasi.Masa Simpan')
                            ->label('Masa Simpan')
                            ->placeholder('-'),
                    ])
                    ->columns(2),

                Section::make('Informasi Waktu')
                    ->schema([
                        TextEntry::make('created_at')
                            ->label('Dibuat Pada')
                            ->dateTime('d M Y, H:i')
                            ->placeholder('-'),

                        TextEntry::make('updated_at')
                            ->label('Terakhir Diubah')
                            ->dateTime('d M Y, H:i')
                            ->placeholder('-'),
                    ])
                    ->columns(2),
            ]);
    }
}
