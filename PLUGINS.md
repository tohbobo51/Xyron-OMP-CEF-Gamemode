# Panduan Plugin & Database MySQL untuk Lemehost (Open.MP)

Semua file yang dibutuhkan untuk menjalankan **`Xyron-OMP-CEF-Gamemode`** di server Linux **open.mp** (seperti **Lemehost**):

## 1. Server Open.MP (dari `github.com/openmultiplayer`)
- **Open.MP Server (`v1.6.7.3218` — Linux)**:
  https://github.com/openmultiplayer/open.mp/releases/download/v1.6.7.3218/open.mp-linux-x86.tar.gz
  *(Di Lemehost biasanya server open.mp sudah bisa dipilih langsung dari panel; gunakan link di atas jika upload manual.)*
- **Open.MP Pawn Includes (`omp-stdlib`)**:
  https://github.com/openmultiplayer/omp-stdlib
- **Open.MP Pawn Compiler (`pawncc v3.10.11`)**:
  https://github.com/openmultiplayer/compiler/releases/download/v3.10.11/pawnc-3.10.11-linux.tar.gz

## 2. Plugin & Komponen yang Wajib Dipasang
Perhatikan **perbedaan folder** antara `components/` dan `plugins/` di open.mp!

| Nama | Versi | Download Linux | Taruh di Folder |
|---|---|---|---|
| **Pawn.RakNet (open.mp)** | `1.6.0-omp` | [pawnraknet-1.6.0-omp-linux.tar.gz](https://github.com/katursis/Pawn.RakNet/releases/download/1.6.0-omp/pawnraknet-1.6.0-omp-linux.tar.gz) | **`components/pawnraknet.so`** *(bukan `plugins/`!)* |
| **SA-MP MySQL (Static)** | `R41-4` | [mysql-R41-4-Debian-static.tar.gz](https://github.com/pBlueG/SA-MP-MySQL/releases/download/R41-4/mysql-R41-4-Debian-static.tar.gz) | **`plugins/mysql.so`** + **`log-core.so`** *(di root server, sebelah `omp-server`!)* |
| **pawn-json** | `1.4.1` | [json.so](https://github.com/Southclaws/pawn-json/releases/download/1.4.1/json.so) | **`plugins/json.so`** |
| **samp-gvar-plugin** | `v1.3` | [samp-gvar-plugin-1.3.zip](https://github.com/samp-incognito/samp-gvar-plugin/releases/download/v1.3/samp-gvar-plugin-1.3.zip) | **`plugins/gvar.so`** *(ambil dari dalam folder `plugins/` di zip)* |

> **Catatan `config.json`**: `pawn.legacy_plugins` hanya berisi `["mysql", "json", "gvar"]`. **`pawnraknet.so`** otomatis dimuat open.mp dari folder **`components/`**.

## 3. Cara Pasang Database MySQL di Lemehost
1. Di panel **Lemehost**, buka menu **Databases → Create Database** untuk mendapatkan:
   - `Hostname` (biasanya `127.0.0.1` atau host MySQL panel)
   - `Username`
   - `Password`
   - `Database name`
2. Klik **phpMyAdmin** di panel Lemehost → pilih database yang baru dibuat → tab **Import** → unggah file **`database/xyron_rp.sql`** dari repo ini → klik **Go / Kirim**.
   Tabel yang otomatis dibuat:
   - `accounts` (data akun, uang, bank, skin, posisi, nomor HP, status lapar/haus/tidur/stres, KTA/BPJS/SKS, kendaraan pribadi)
   - `player_inventory` (30 slot hotbar & backpack)
   - `player_contacts` (buku kontak HP)
   - `player_invoices` (daftar & status bayar tagihan)
   - `phone_messages` (riwayat SMS, WhatsApp, Iklan, dan X/Twitter)
3. Buka file **`mysql.ini`** di folder root server (sejajar dengan `omp-server`), lalu isi sesuai kredensial MySQL Lemehost kamu (contoh format ada di `mysql.ini.example`):
   ```ini
   hostname = 127.0.0.1
   username = USERNAME_LEMEHOST
   password = PASSWORD_LEMEHOST
   database = NAMA_DB_LEMEHOST
   port = 3306
   auto_reconnect = true
   multi_statements = false
   pool_size = 2
   server_port = 3306
   ```
4. Pastikan file **`gamemodes/gm.amx`** dan **`config.json`** sudah terunggah, lalu **Start / Restart** server.
   Jika sukses, di console akan muncul:
   `[MYSQL] Berhasil terkoneksi ke database MySQL via mysql.ini!`
