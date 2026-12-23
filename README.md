# Saku Lokal

Asisten pengeluaran Android. Beranda berisi chat dan ringkasan hari ini serta bulan ini. Ketik `kopi 18 ribu, ojek 12k`, `rekap minggu ini`, atau `ubah grafik jadi pie`. Chat mengenali perintah keuangan, bukan percakapan umum. Klasifikasi kategori memanfaatkan hingga 200 catatan terbaru di perangkat, tanpa unduhan model atau API AI.

## Mulai

1. Pilih folder lokal yang bisa ditulis. File JSON di folder tersebut tidak dienkripsi. Jangan izinkan dua aplikasi menulis ke folder yang sama.
2. Di **Setelan → Aplikasi pilihan**, pilih aplikasi bank atau dompet digital. Pilihan kosong berarti tidak ada notifikasi yang dibaca.
3. Buka **Pembaca notifikasi** dan berikan izin Android bila ingin menggunakan fitur ini. Gunakan **Uji notifikasi** untuk memeriksa akses. Simulasi tidak menambah pengeluaran.
4. Buka **Cek**, koreksi nama atau kategori, lalu konfirmasi atau abaikan. Hanya transaksi yang dikonfirmasi masuk ringkasan, kecuali jika **Catat tanpa konfirmasi** diaktifkan. Android dapat membatasi layanan di latar belakang; periksa mutasi untuk memastikan tidak ada transaksi terlewat.

Tombol tambah membuka catatan cepat dan input suara. Pengenalan suara mengikuti layanan dan pengaturan perangkat. Pemindai menggunakan ML Kit lokal. Pilih baris struk yang ingin dicatat tanpa menghitung total dua kali.

## Instalasi dan build

`id.zwart.saku.local` bisa dipasang berdampingan dengan versi lama. Kunci versi lama pernah tersedia publik dan tidak boleh digunakan lagi. Cadangkan data sebelum pindah. Gunakan salinan folder lama bila ingin membawa riwayat ke versi baru.

Gunakan Flutter 3.50.4, Android SDK dan JDK 17. Jalankan `flutter pub get`, `flutter test`, `flutter analyze --no-fatal-infos` dan `flutter build apk --debug`. Untuk `flutter build apk --release`, tetapkan `SAKU_KEYSTORE` ke jalur absolut keystore privat dengan alias `saku` dan `SAKU_STORE_PASSWORD` ke kata sandi keystore sekaligus kunci. Jangan simpan keduanya di Git. CI hanya membuat artefak debug, kecuali tag rilis dengan kredensial penandatanganan terkonfigurasi.
