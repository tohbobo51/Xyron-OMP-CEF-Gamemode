# Xyron Roleplay — Open.MP Gamemode (CEF Ready)

Gamemode **open.mp** yang disesuaikan dengan fitur **Samp-Launcher-Projek-Akhir**:
- Dukungan **SAMPMobileCef.inc** (packet ID `253`) + bridge langsung **ID_CUSTOM_CEF `252`** yang dipakai APK.
- Otomatis build **`gamemodes/gm.amx`** lewat **GitHub Actions** setiap ada update ke branch `main` (tersedia di tab **Actions** dan **Releases → latest**).

## Fitur Utama
- **Akun & Persistence**: Registrasi/login dengan `SHA256_PassHash`, tersimpan di `scriptfiles/accounts/*.ini`.
- **HUD & Status**: Uang (`Rp`), Bank, HP, Armour, Lapar, Haus, Energi/Tidur, Stres (sinkron JSON ke APK).
- **Inventory 30-Slot & Ground Drop**: `/m`, `/inv`, `/comer`, `/beber`, `/radio`, `/id`, `/algemar`, `/repair`, `/lockpick`, `/pickupitem`.
- **Smartphone RP**: `/c`, `/hp`, `/bank`, `/gps`, `/cleargps`, `/call`, `/sms`, `/wa`, `/contacts`, `/taxi`, `/iklan`, `/twt`, `/shop`, `/airdrop`, `/cam`.
- **Radial Menu & Dokumen**: `/fashion`, `/doc`, `/invoice`, `/lihatkta`, `/showkta`, `/lihatbpjs`, `/showbpjs`, `/lihatsks`, `/showsks`.
- **Kendaraan**: `/mv`, `/lock`, `/engine`, `/lights`, `/hood`, `/trunk`, `/bagasi`, `/veh`.

## Plugin Server open.mp yang Dibutuhkan
Letakkan di folder `plugins/`:
1. `Pawn.RakNet` (`1.6.0-omp`)
2. `pawn-json` (`json.so` / `json.dll`)
3. `samp-gvar-plugin` (`gvar.so` / `gvar.dll`)

> **Opsional PC CEF (`omp-cef`)**: Jika kamu juga ingin pemain PC memakai CEF Chromium, pasang komponen `aurora-mp/omp-cef` di folder `components/`. Gamemode ini tetap berjalan normal untuk pemain SA-MP Mobile dengan `SAMPMobileCef` dan bridge paket `252`.

## Menjalankan
1. Unduh `gm.amx` dari tab **Releases → latest** atau **Actions**.
2. Taruh di `gamemodes/gm.amx` server open.mp kamu dan gunakan `config.json`.
3. Ganti `CEF_HUD_URL` di `gamemodes/gm.pwn` ke URL hosting `server_assets/ui/index.html` jika menggunakan browser CEF eksternal.

## Mengaktifkan Auto-Build `gm.amx` (GitHub Actions)
Karena token GitHub saat push tidak memiliki scope `workflow`, file workflow disimpan siap pakai di **`workflow_templates/build-gm.yml`**.
Untuk mengaktifkannya sekali saja di GitHub:
1. Buka repo ini → **Add file → Create new file**
2. Isi nama file: `.github/workflows/build-gm.yml`
3. Salin isi dari `workflow_templates/build-gm.yml` lalu **Commit changes**
4. Setiap push/update berikutnya ke `main` akan otomatis mengompilasi **`gamemodes/gm.amx`** dan mengunggahnya ke tab **Actions** & **Releases → latest**.
