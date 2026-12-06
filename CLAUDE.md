# Smart Parcel Box — aplikasi Flutter (penghuni + admin)

Aplikasi mobile **Android saja** untuk penghuni kos dan admin. Kotak paket ESP32; kurir input lewat web;
penghuni mengambil paket dengan PIN sekali pakai yang diminta lewat aplikasi ini.
Backend (Express + Firebase) ada di repo terpisah. Dokumen di `docs/` adalah **kontrak resmi**.

## Aturan keras
- Ikuti kontrak di `docs/` (`api.md`, `firestore-schema.md`, `flutter-guide.md`). **Jangan mengarang**
  endpoint, field, atau perilaku. Jika kurang jelas: berhenti dan tanya pengguna (dibawa ke sesi backend).
- PIN hanya ditampilkan sekali, **tidak boleh disimpan** di penyimpanan lokal. Tidak ada rahasia
  (HMAC, kunci, service account) di aplikasi.
- Hanya penghuni `status == active` yang boleh meminta PIN. Tangani 401/403/429 dengan pesan ramah.
- Klien **tidak boleh menulis** ke Firestore kecuali field `fcmTokens` di profil sendiri.
- Percobaan PIN gagal (`failed`) tidak ditampilkan ke penghuni.

## Keputusan yang sudah disepakati
- State management: Riverpod. Navigasi: go_router (redirect berdasarkan auth, peran, status akun).
- Pendekatan **mock-first**: antarmuka repository dengan implementasi Mock (bawaan, tanpa
  `Firebase.initializeApp`) dan Firebase (diisi nanti saat `google-services.json` tersedia).
  Beralih lewat satu tempat (`lib/core/config/app_config.dart`), tanpa mengubah layar.
- PIN mendukung dua sumber lewat satu pengaturan: mock (bawaan) atau server demo
  (`POST /api/pins/redeem`, `Authorization: Bearer demo:demo-001`). Base URL dapat diubah
  (emulator Android: `http://10.0.2.2:3000`). Tampilkan penanda jelas **"Mode demo"**.
- Durasi PIN dinamis (kontrak final backend): `GET /api/pin-settings` → `{ttlMinutes, minMinutes: 5,
  maxMinutes: 1440}` (penghuni aktif/admin; demo didukung) dan `PATCH /api/admin/pin-settings`
  `{ttlMinutes}` (admin; bilangan bulat JSON; 400/403/429 dengan pesan Indonesia di `{error}`).
  **Bukan** Firestore snapshots: baca saat layar dibuka dan setelah menyimpan. Slider mengikuti
  min/maks dari server. Layar PIN selalu memakai durasi dari `expiresAt`, tidak pernah angka tetap.
  Batas 6 PIN per jam tetap.
- Implementasi Firebase ada di `lib/data/firebase/` (aktif dengan `--dart-define=DATA_SOURCE=firebase`
  dan `API_BASE=<url server>`); belum diuji di perangkat. `google-services.json` di `android/app/`
  (plugin Google Services hanya aktif bila berkasnya ada). FCM memakai `getToken()` sesuai kontrak
  meski deprecated di firebase_messaging 17 (backend mengirim ke token FCM biasa; ID baru dari
  `register()`/`onRegistered` TIDAK didukung; bila `getToken()` tak menghasilkan token valid, laporkan,
  jangan ganti skema). Kontrak terbaru ada di `docs/kontrak/`, `firestore.rules`, `firestore.indexes.json`.
- URL foto dari `GET /packages/{id}/photo` bisa relatif (`/api/photos/<id>?exp=&sig=`): gabungkan dengan
  ORIGIN server (skema+host+port), tanpa `/api` tambahan; sudah bertanda tangan, tanpa header
  Authorization; berlaku 15 menit, minta ulang bila gagal/403. URL http(s) dipakai apa adanya.
- Label penghuni dibentuk server ("Yoga A. · Kamar 01"); tampilkan apa adanya. Cleartext HTTP hanya
  untuk debug (`src/debug/AndroidManifest.xml`); rilis wajib HTTPS. SHA-1/256 belum wajib
  (Email/Password, Firestore, FCM).
- Akun contoh mock: `demo-001` (penghuni, label "Rina A. · Kamar 01") dan `demo-admin` (admin).
- Foto paket di mock memakai gambar placeholder lokal. Aslinya: `photoPath != null` = ada foto, URL
  lewat `GET /api/packages/{id}/photo` (404 bila tidak ada).
- `expiresAt` dari `/pins/redeem` = epoch milidetik (int). Field waktu Firestore = `Timestamp` → `.toDate()`.
- Admin boleh membaca semua `users` (`where('role', isEqualTo: 'resident')`, lalu pisahkan
  pending/active/inactive di klien). Penghuni hanya membaca `accessLogs` miliknya dan `packages`
  dengan `residentId == uid`.
- Transparansi pembuka kotak: koleksi `boxActivity` (baca saja; `boxId`, `type` = `opened` |
  `opened_admin`, `actorLabel`, `at`), query `orderBy('at', desc).limit(50)`. Hanya nama/label yang
  tampil, tanpa PIN/ID/hash. Layar "Aktivitas kotak" untuk penghuni aktif dan admin. Notifikasi:
  "Kotak paket dibuka" / "<label> telah membuka kotak paket." dengan data `{boxId}`.

## Desain
Modern, minimalis, tanpa gradien/bayangan mencolok. Tema terang dan gelap (ikut perangkat + tombol
ganti manual). Satu aksen teal: terang `#0f766e`, gelap `#2dd4bf`; latar `#f7f7f5` / `#0e0f11`;
kartu `#ffffff` / `#16181b`; garis `#e3e3de` / `#2a2d32`. Tombol besar dan jelas. Teks bahasa Indonesia.

## Cara kerja
- Jawab dan beri komentar kode dalam **bahasa Indonesia**.
- Diskusikan struktur/rencana sebelum menulis kode layar.
- Jangan menjalankan `flutter build` / perintah berat berulang-ulang; beri tahu perintah yang
  harus dijalankan pengguna.
- Commit hanya saat diminta, **tanpa** baris `Co-Authored-By` atau nama Claude sebagai kontributor.
