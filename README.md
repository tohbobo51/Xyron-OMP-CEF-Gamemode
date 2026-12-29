# Xyron Roleplay — Open.MP Gamemode (CEF + MySQL)

Gamemode **open.mp** dengan **MySQL R41-4** & dukungan **CEF** yang disesuaikan dengan fitur **Samp-Launcher-Projek-Akhir**:
- Database MySQL siap import di **`database/xyron_rp.sql`** (untuk phpMyAdmin **Lemehost**).
- Koneksi database dibaca dari **`mysql.ini`** di root server (tidak perlu recompile `gm.amx`).
- Dukungan **SAMPMobileCef.inc** (packet ID `253`) + bridge langsung **ID_CUSTOM_CEF `252`** yang dipakai APK.
- Daftar lengkap link download plugin Linux & panduan deploy Lemehost: baca **[`PLUGINS.md`](PLUGINS.md)**.

## Fitur Utama
- **Akun & Persistence MySQL**: Registrasi/login dengan `SHA256_PassHash`, tersimpan di tabel `accounts`, `player_inventory`, `player_contacts`, `player_invoices`, dan `phone_messages`.
- **HUD & Status**: Uang (`Rp`), Bank, HP, Armour, Lapar, Haus, Energi/Tidur, Stres (sinkron JSON ke APK).
- **Inventory 30-Slot & Ground Drop**: `/m`, `/inv`, `/comer`, `/beber`, `/radio`, `/id`, `/algemar`, `/repair`, `/lockpick`, `/pickupitem`.
- **Smartphone RP**: `/c`, `/hp`, `/bank`, `/gps`, `/cleargps`, `/call`, `/sms`, `/wa`, `/contacts`, `/taxi`, `/iklan`, `/twt`, `/shop`, `/airdrop`, `/cam`.
- **Radial Menu & Dokumen**: `/fashion`, `/doc`, `/invoice`, `/lihatkta`, `/showkta`, `/lihatbpjs`, `/showbpjs`, `/lihatsks`, `/showsks`.
- **Kendaraan**: `/mv`, `/lock`, `/engine`, `/lights`, `/hood`, `/trunk`, `/bagasi`, `/veh`.

## Setup Cepat di Lemehost
1. Lihat daftar & lokasi taruh plugin (`components/pawnraknet.so`, `plugins/mysql.so`, `log-core.so`, `plugins/json.so`, `plugins/gvar.so`) di **[`PLUGINS.md`](PLUGINS.md)**.
2. Import **`database/xyron_rp.sql`** lewat phpMyAdmin Lemehost.
3. Edit **`mysql.ini`** sesuai kredensial database Lemehost kamu.
4. Aktifkan auto-build **`gm.amx`**: buat file **`.github/workflows/build-gm.yml`** di GitHub lalu salin isi dari **`workflow_templates/build-gm.yml`**.
