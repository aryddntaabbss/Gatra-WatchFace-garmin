# Gatra Watch Face untuk Garmin

Watch face digital bertema Gatra untuk jam Garmin, ditulis dengan Monkey C (Connect IQ). Mendukung 149 model, dari layar bulat AMOLED sampai Instinct monokrom.

![Tampilan di berbagai bentuk layar](docs/preview.png)

## Yang ditampilkan

- Jam dan menit (12/24 jam mengikuti setelan jam tangan), AM/PM, dan detik
- Hari dan tanggal
- Baterai jam
- Detak jantung, dibandingkan dengan batas atas zona 5 Anda
- Body Battery
- VO2 Max (nilai lari, atau sepeda kalau nilai lari tidak ada)
- Langkah, dibandingkan dengan target harian
- Ketinggian, dalam meter atau kaki sesuai setelan

Data yang tidak disediakan jam tampil sebagai `--`. Contohnya Body Battery dan VO2 Max di Fenix 5 dan Forerunner 235.

## Jam yang didukung

Fenix, Forerunner, Venu, Vivoactive, Epix, Instinct, Enduro, MARQ, Descent, D2, dan Approach yang mendukung watch face Connect IQ (API 1.2.0 ke atas). Daftar lengkapnya ada di [manifest.xml](manifest.xml).

Edge, GPSMAP, eTrex, Montana, Oregon, dan Rino tidak didukung karena tidak menyediakan fitur watch face.

Tampilan menyesuaikan layar:

| Layar | Penyesuaian |
|---|---|
| Bulat | Bar baterai melengkung |
| Persegi dan setengah bulat | Bar baterai lurus |
| Instinct monokrom | Hitam putih; lambang Gatra masuk ke jendela kecil kalau ada |
| Forerunner 45/55, Swim 2 | Merah, karena layarnya tidak punya oranye |
| AMOLED | Latar garis kontur, dan jam redup yang bergeser saat always-on |

Build sudah dicoba untuk semua model, dan 19 model dijalankan di simulator. Watch face ini belum diuji di jam asli.

## Build dan pasang

Yang dibutuhkan: [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) (dikembangkan dengan versi 9.3.1), Java, dan data device dari SDK Manager.

1. Buat developer key sendiri. Simpan di luar repo dan jangan dibagikan.

   ```sh
   openssl genrsa -out key.pem 4096
   openssl pkcs8 -topk8 -inform PEM -outform DER -in key.pem -out ~/garmin_developer_key -nocrypt
   ```

2. Build untuk jam Anda. Ganti `fr265` dengan id jam dari `manifest.xml`.

   ```sh
   monkeyc -f monkey.jungle -d fr265 -o bin/gatra.prg -y ~/garmin_developer_key
   ```

3. Coba di simulator.

   ```sh
   connectiq
   monkeydo bin/gatra.prg fr265
   ```

4. Untuk memasangnya di jam, sambungkan jam lewat USB dan salin `bin/gatra.prg` ke folder `GARMIN/APPS`.

## Izin

| Izin | Dipakai untuk |
|---|---|
| `SensorHistory` | Body Battery dan ketinggian |
| `UserProfile` | VO2 Max dan zona detak jantung |

Watch face ini tidak mengirim data ke mana pun.

## Mengubah tampilan

- `source/MyWatchFaceView.mc`: tata letak dan data.
- `tools/generate_assets.py`: membuat font, ikon, logo, dan latar untuk tiap ukuran layar.

Setelah mengubah ukuran font, ikon, atau logo, buat ulang asetnya, lalu build lagi:

```sh
pip install pillow numpy
python3 tools/generate_assets.py
```

Skrip ini memakai `RobotoCondensed-Bold.ttf` dari folder font Connect IQ di macOS. Di sistem lain, ubah variabel `TTF` di awal skrip.

Untuk jam baru, tambahkan id-nya ke `manifest.xml`. Kalau ukuran layarnya belum ada, tambahkan juga satu baris di `TARGETS`.

## Lisensi

Kode berlisensi [MIT](LICENSE), dengan pengecualian:

- **Nama dan logo Gatra** tidak termasuk lisensi MIT dan tetap milik pemiliknya. Ganti logonya kalau Anda membuat versi sendiri.
- **Font** di folder `fonts` dibuat dari Roboto Condensed Bold (Copyright Google 2014), berlisensi [Apache 2.0](https://www.apache.org/licenses/LICENSE-2.0). Glyph-nya diubah menjadi bitmap.

Proyek ini tidak berafiliasi dengan Garmin. Garmin dan Connect IQ adalah merek dagang Garmin Ltd. atau anak perusahaannya.
