# Saku Lokal

Asisten pengeluaran Android. Ketik `kopi 18 ribu, ojek 12k`, `rekap minggu ini`, atau `ubah grafik jadi pie`. Perintah dan perhitungan dijalankan langsung tanpa model. Awali dengan `AI:` untuk memastikan pesan hanya menjadi pertanyaan, misalnya `AI: bagaimana mengatur uang makan 500 ribu?`.

Chat memakai [Qwen3 0.6B versi Q4_K_M dari Unsloth](https://huggingface.co/unsloth/Qwen3-0.6B-GGUF) (Apache 2.0) lewat llama.cpp di CPU. Pilih **Unduh AI** untuk mengunduh 397 MB sekali lewat internet. Sisakan 405 MB. Unduhan bisa dijeda dan dilanjutkan; setelah verifikasi SHA-256, chat berjalan offline. Model privat versi 1.3 bisa dipakai kembali. Rekap dan saran kategori dihitung dari catatan. Model hanya menerima pertanyaan dan satu percakapan AI sebelumnya selama masih di memori, tanpa akses ke catatan. Jawaban dapat keliru; cek angka di Laporan. Ketuk tombol berhenti untuk membatalkan jawaban.

## Mulai

Saku mengikuti tema HP, termasuk latar hitam AMOLED dalam mode gelap. Ketuk Lipat untuk menyapa atau geser jari di atasnya. Animasi mengikuti pengaturan pengurangan gerakan Android.

1. Hanya folder lokal yang bisa ditulis yang wajib untuk menyimpan catatan. Pilih **Jelajahi tanpa folder** untuk melihat aplikasi dulu, lalu **Setelan → Pilih folder** saat siap. Catatan dan laporan tidak memerlukan unduhan AI, kartu, atau akses notifikasi. File JSON di folder tersebut tidak dienkripsi. Jangan izinkan dua aplikasi menulis ke folder yang sama.
2. Saat penyiapan pertama, Saku mencentang aplikasi keuangan yang dikenali di HP. Tinjau atau kosongkan pilihan sebelum mulai. Setelah pembaruan, pilihan lama tetap berlaku. Buka **Setelan → Aplikasi pilihan** untuk menambahkan aplikasi yang terdeteksi atau memilih manual. Pilihan kosong berarti tidak ada notifikasi yang dibaca. **Semua aplikasi** juga memeriksa pesan pribadi dan aplikasi baru, selalu sebagai draf. Hanya pengeluaran Rp atau IDR yang dikenali yang diproses. Format tersembunyi atau ambigu dapat terlewat.
3. Buka **Pembaca notifikasi** dan berikan izin Android bila ingin menggunakan fitur ini. Gunakan **Uji notifikasi** untuk memeriksa akses. Simulasi tidak menambah pengeluaran.
4. Buka **Cek**, koreksi nama atau kategori, lalu konfirmasi atau abaikan. Hanya transaksi yang dikonfirmasi masuk ringkasan, kecuali jika **Catat tanpa konfirmasi** diaktifkan. Android dapat membatasi layanan di latar belakang; periksa mutasi untuk memastikan tidak ada transaksi terlewat.

Ketuk **Laporan sekarang** atau tanyakan `AI: buatkan laporan hari ini`. Saku menghitung pengeluaran yang tersimpan tanpa perlu mengunduh model. Draf tidak ikut dijumlahkan. Saat penyiapan, tombol suara Lipat memutar celoteh lokal tanpa memakai mikrofon.

**Notifikasi transaksi** menampilkan nominal, aplikasi dan kategori setelah tersimpan. Ketuk **Perlu dicek** untuk meninjau draf atau **Tercatat** untuk membuka laporan. Atur privasi layar kunci di Android. Notifikasi yang belum diproses dapat menunggu di penyimpanan privat hingga 48 jam (maksimal 128). **Tampilkan notifikasi tetap** dan **Tambahkan widget** menyediakan pintasan Catat. Menyembunyikan status tidak mematikan pembacaan. Jika sering terputus, periksa **Aktivitas latar belakang**.
Tombol tambah membuka catatan cepat dan input suara. Pengenalan suara mengikuti layanan dan pengaturan perangkat. Pemindai menggunakan ML Kit lokal. Periksa pilihan baris struk dan jumlah sebelum menyimpan. Baris total, tunai, dan kembalian tidak dicentang otomatis.

**Ekspor CSV** memperbarui `money_agent_export.csv` di folder data. Salin berkas lama terlebih dahulu jika ingin menyimpan versi sebelumnya.

## Dompet

Pilih folder data lalu buka **Dompet → Kartu Baru**. Isi saldo saat ini, bukan nomor rekening lengkap. Gunakan saldo negatif untuk utang. Pilih aplikasi terpasang untuk memakai ikonnya atau pilih logo dan latar sendiri. Jangan gunakan foto kartu yang memuat nomor lengkap, CVV atau PIN. Gambar dan saldo tersimpan privat di HP, terpisah per folder; tidak ikut ekspor CSV dan hilang jika data aplikasi dihapus.

Saldo bukan hasil koneksi ke bank. Izinkan pembacaan aplikasi terkait di **Setelan**. Pengeluaran yang sudah tercatat dari aplikasi itu mengurangi saldo sejak saldo diatur. Satu aplikasi hanya terhubung otomatis ke satu kartu. Geser tumpukan atau ketuk kartu belakang untuk memilih. Ketuk kartu depan untuk melihat riwayat, menautkan pengeluaran manual, atau melepas tautan. Transaksi lebih lama hanya tampil di riwayat. Nonaktifkan perhitungan kartu untuk mengecualikannya dari total.

## Instalasi dan build

`id.zwart.saku.local` bisa dipasang berdampingan dengan versi lama. Kunci versi lama pernah tersedia publik dan tidak boleh digunakan lagi. Cadangkan data sebelum pindah. Gunakan salinan folder lama bila ingin membawa riwayat ke versi baru.

Gunakan Flutter 3.50.4, Android SDK dan JDK 17. Jalankan `flutter pub get`, `flutter test`, `flutter analyze --no-fatal-infos` dan `flutter build apk --debug --target-platform android-arm64`. Untuk `flutter build apk --release --target-platform android-arm64 --split-per-abi`, tetapkan `SAKU_KEYSTORE` ke jalur absolut keystore privat dengan alias `saku` dan `SAKU_STORE_PASSWORD` ke kata sandi keystore sekaligus kunci. Jangan simpan keduanya di Git.
