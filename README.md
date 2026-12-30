# Guardia

Desktop Mac ini adalah satu ruangan yang digambar seperti **komik yang dicetak di kertas tua** (lihat [DESIGN.md](DESIGN.md)): papan gabus berisi sticky notes, foto, alarm, dan kalender, kotak-kotak GitHub, jarum CPU dan RAM, layar ping, dan dua kucing yang tinggal di lantainya, Maestro yang oren dan Maestra yang tuxedo. Di atasnya ada island hitam untuk mencari, membuka, dan mengatur semuanya.

## Isinya

| Bagian | Apa | Di mana |
|---|---|---|
| Kamar | Satu gambar datar dengan empat suasana yang mengikuti jam: pagi, siang, sore, malam. Di atasnya app menggambar sticky, GitHub, CPU, RAM, dan ping dengan tinta dan cetakan yang sama. Diam total saat tertutup jendela | `wallpaper/`, `guardia-app/Sources/Room/`, `Wallpaper.swift` |
| Sticky notes | Ditulis langsung di desktop atau dari island | `guardia-app/Sources/Board/` |
| Maestro dan Maestra | Dua kucing chibi bergaya tinta: Maestro oren yang sibuk, Maestra tuxedo yang pemalas. Tinggal di lantai kamar, di belakang jendela | `pet/`, `guardia-app/Sources/Pet.swift`, `Household.swift` |
| Kursor | Set Maestro: panah oren belang, kaki kucing untuk tautan, tapak yang membuka dan mengepal saat menyeret, bola benang saat menunggu. Ketik *kursor* di island untuk mematikan atau menyalakan | `cursor/`, `guardia-app/Sources/Pointer.swift` |
| Island | Kapsul hitam di tengah atas: jam, dengan lagu atau timer di sampingnya. **⌘Space** membukanya untuk mencari aplikasi, file, folder, dan perintah (menggantikan Spotlight), plus Catatan, Laci, Claude Code, VS Code, timer dan alarm, transkrip, catur, dan mode fokus. Gayanya ditulis di [docs/DESIGN-UI.md](docs/DESIGN-UI.md) | `guardia-app/Sources/Island/`, `Search/`, `Launcher.swift` |
| Tema app | **Guardia Hitam** untuk VS Code, Ghostty, dan Chrome (Chrome dipasang sendiri, lihat di bawah). Spotify dibiarkan asli, karena memang sudah gelap | `dotfiles/` |
| Ikon app | 29 app (WhatsApp, LINE, Telegram, Discord, Office, VS Code, Chrome, Unity, Blender, Spotify, Roblox, dan lainnya) digambar ulang sebagai kartu kertas bertinta; Dock dikelompokkan: sistem · sosial · kerja · hiburan | `icons/`, `scripts/app-icons.sh` |

Semua warna berasal dari satu daftar material: [`design/tokens.json`](design/tokens.json).

## Cara pakai

**Island** (⌘Space)
- Tekan **⌘Space** dari mana saja, juga di atas app layar penuh, atau klik islandnya. Tekan lagi atau Esc untuk menutup. Spotlight pindah ke **⌃Space**.
- **Langsung ketik** untuk mencari. Aplikasi, file, folder, dan perintah muncul dalam satu daftar:

  | Aksi | Tombol | Dengan mouse |
  |---|---|---|
  | Buka | ↵ | klik |
  | Buka dengan… | ⌘↵ | klik kanan |
  | Salin path | ⌘C | klik kanan |
  | Taruh di Laci | ⌘L | klik kanan |
  | Tampilkan di Finder | ⌘R | klik kanan |
  | Masukkan ke app lain | | seret barisnya (island mengecil supaya tidak menghalangi) |
  | Tempel ketikan di papan | ⌘N | klik *Catat “…”* |

  - Yang dicari adalah nama, bukan isi file. Dua kata juga bisa: `laporan ta` menemukan `Laporan bab 3` di dalam folder `TA`. Yang sering kamu buka naik ke atas.
  - Folder langsung di `~/Koding` terbuka di VS Code; ⌘↵ menawarkan Claude Code dan app lain.
  - Yang dilewati: `Library`, file tersembunyi, `node_modules`, cache, dan folder hasil build di dalam project. Daftar namanya hanya ada di memori Mac ini.
  - macOS bertanya sekali untuk Desktop, Documents, dan Downloads. Folder yang ditolak tidak ikut dicari, dan daftar hasil memberi tahu.
  - Perintah yang bisa diketik langsung: `timer 10 masak`, `alarm 7.30 bangun`, `fokus 25`, `claude <nama project>`, `putar <judul lagu>`, atau tempel link playlist Spotify untuk menyimpannya sebagai favorit.
- **Delapan ubin** untuk yang sering dipakai: *Catatan, Laci, Claude Code, VS Code, Timer & alarm, Transkrip, Fokus, Catur*. Selama app transkrip atau app catur belum terpasang, tempatnya diisi *Alarm* dan *Spotify*. Pilih dengan klik atau tombol panah. Lagu dan timer yang sedang berjalan tampil di atasnya, lengkap dengan tombolnya.
  - **Catatan:** semua sticky dalam satu daftar, untuk saat papannya tertutup jendela. ⌘N membuat yang baru.
  - **Laci:** tempat transit file. Seret file ke island, pindah ke desktop atau app lain, buka *Laci*, lalu seret keluar. Laci hanya mengingat letak file, tidak menyalinnya.
  - **VS Code** dan **Claude Code:** pilih folder di `~/Koding`. *Folder baru…* di daftar VS Code membuat foldernya sekalian.
  - **Transkrip:** tombol merah untuk merekam suara Mac dan mikrofon jadi teks (⌃⌥T dari mana saja). Di bawahnya: mikrofon, teks di layar, app mana yang didengarkan, bahasa, terjemahan, *Tandai momen ini* (⌃⌥B), dan *Transkrip terakhir* (⌃⌥E). Selama merekam, island yang terlipat menampilkan titik merah dan lamanya; arahkan kursor ke sana untuk menandai atau berhenti. Gaya teks, ringkasan, dan daftar rekaman ada di *Buka jendela*.
  - **Catur:** semua yang dulu ada di ikon menu bar app catur. Appnya menyala sendiri saat halaman ini dibuka, lalu menunggu tombol *Mulai* (atau ⌃⌥Z); baru sejak itu layar dibaca dan Stockfish jalan. Sakelar *Baca papan* menghentikan keduanya. Appnya mati sendiri setelah 10 menit tanpa papan di layar (tidak dihitung selama island atau jendela caturnya terbuka). *Matikan catur* menutupnya saat itu juga dan mengembalikan memorinya. Di antaranya: nilai posisi dan langkah terbaik, *Petunjuk* (⌃⌥S), *Langkah berikutnya* (⌃⌥W), dan apa saja yang digambar di papan. Selama island terbuka, papan tidak dibaca. Untuk analisis, puzzle, dan review, bukan untuk main rated.
- Yang jarang dipakai ditemukan dengan mengetik namanya: *Maestro*, *Maestra*, *Pasang ulang ikon app*, *Keluar dari Guardia*.
- **Terlipat**, island menampilkan jam, ditambah paling banyak dua hal yang sedang berjalan (rekaman, timer, catur, lagu), jumlah file di Laci, atau baterai (hanya saat tinggal 20% atau kurang). Arahkan kursor ke sana untuk mengatur lagu atau menghentikan timer.
- Kalau ada jendela yang menutupi tengah atas layar, island yang diam turun ke belakangnya. **Dorong kursor ke tepi atas tengah** untuk memunculkannya.

**Papan catatan** (di wallpaper)
- **Klik** kotak putus-putus *+ sticky baru* untuk yang baru, paling banyak 6. Klik sticky mana pun untuk menulis di situ. Esc, ⌘↵, atau klik di tempat lain untuk selesai.
- **Baris pertama adalah judul.** Sticky yang isinya satu baris jadi kertas kecil. Setelah judul, Return membuat poin dengan kotak centang; Return di poin kosong mengakhiri daftar; Backspace di awal poin membuang kotaknya. Awali baris dengan `- ` untuk poin.
- **Klik kotaknya** untuk mencentang. **Seret** untuk memindah. **×** di pojok (muncul saat kursor di atasnya) untuk membuang; *urungkan* muncul beberapa detik. Klik kanan untuk mengganti warna.
- Saat menulis, di bawah kertas ada warna kertas, warna tinta, besar, tebal, garis bawah, lingkaran, coret, dan tempat sampah. Pilih kata dulu untuk mengubah kata itu saja; tanpa pilihan, gayanya berlaku untuk satu baris. ⌘B, ⌘U, dan ⌘Z juga jalan.
- Yang tidak muat ditulis *+3 lagi*; hurufnya tidak pernah dikecilkan. Klik untuk melihat semuanya.
- **Di sebelahnya tergantung** tiga foto, kartu alarm, dan kalender bulan ini. Klik foto untuk mengganti atau melepasnya, atau seret gambar ke atasnya; dari island: ketik *foto*. Sebelum ada fotomu, isinya foto si kucing. Klik kartu alarm untuk memasang atau menghapus alarm (timer yang berjalan tampil dengan jam selesainya). Klik kalender untuk membuka Kalender.
- Tersimpan di `~/.guardia/notes/`, satu berkas teks per sticky. Yang dibuang pindah ke `~/.guardia/notes/dibuang/` (50 terakhir).

**Panel di dinding**
- **GitHub:** kontribusi 17 minggu terakhir (akun yang login di `gh`), berapa hari beruntun, dan hari ini dilingkari. Diperbarui tiap 30 menit. Commit ke **repo privat** hanya terhitung kalau di GitHub kamu menyalakan Settings → Public profile → **Include private contributions on my profile**.
- **CPU:** seberapa sibuk prosesor, diperbarui tiap 5 detik.
- **RAM:** angkanya memori yang terpakai (sama dengan *Memory Used* di Activity Monitor). Jarumnya menunjukkan seberapa sesak menurut macOS: merah berarti Mac mulai menukar memori ke disk, walaupun angkanya sama.
- **PING** ke `1.1.1.1` tiap 5 detik: hijau di bawah 80 ms, kuning di bawah 200 ms, merah di atasnya, dan keterangan *lancar*, *agak lambat*, *n% hilang*, atau *putus*.
- Semuanya berhenti saat desktop tertutup jendela.

**Maestro dan Maestra**
- Maestro oren dan sibuk. Maestra tuxedo, sedikit lebih kecil, dan pemalas: jarang jalan, dan suka tidur siang di kasurnya di samping pot.
- Mereka tinggal di lantai kamar, **di belakang jendela**, jadi tidak pernah menutupi pekerjaan. Mereka keluar ke depan hanya saat alarm atau timer berbunyi, dan Maestro juga saat mode fokus.
- Klik untuk mengelus (mendengkur). Seret untuk mengangkat, lalu lepas dan dia jatuh ke lantai.
- Masing-masing bisa dimatikan atau dinyalakan sendiri dari pencarian island: ketik *Maestro* atau *Maestra*.

Mereka ikut yang sedang terjadi di Mac:
- **Claude bekerja:** Maestro duduk mengawasi. Begitu sebuah sesi Claude Code yang sudah bekerja 30 detik lebih mengembalikan giliran, dia mengeong dengan balon *"meong! NAMA: giliranmu"* (terlihat kalau desktopnya sedang terlihat).
- **Kamu mengetik:** Maestro menepuk-nepuk. Kalau Mac tidak disentuh (Maestra 1 menit, Maestro 2 menit), mereka tidur.
- **Musik** diputar: kepala mengangguk-angguk, ada not balok melayang.
- **Baterai ≤20% tanpa charger:** rebahan lemas. Dicolok charger: bangun dan meregang.
- **Mac kepanasan:** lidah melet, uap panas di atas kepala.
- **Alarm atau timer berbunyi:** keduanya lari ke tengah layar dan mengeong (*"MEONG!"*) sampai kamu klik salah satu atau matikan di island.
- **Jam makan** (sekitar jam 12 dan jam 19): mereka duduk di samping mangkuk dan bilang *"lapar…"*. Klik kucingnya untuk memberi makan. Kalau 25 menit tidak diberi, mereka menyerah sampai jam makan berikutnya.

Main denganmu:
- **Laser:** gerakkan kursor di lantai kamar, dekat mereka, dan mereka menoleh ke kursor. Goyangkan ke kiri-kanan (tiga kali bolak-balik) dan mereka mengintai sambil menggoyangkan pantat, lalu menerkam dengan kaki mendarat di kursor. Selama kursor terus bergoyang, mereka terus menerkam. Kucing yang jauh berlari mendekat dulu. Maestra ikut main, sedikit lebih lambat, dan laser membangunkannya dari tidur siang.
- **Elus:** usap kursor pelan di atas badannya (tanpa klik) dan dia mendengkur. Kelamaan (Maestro ±7 detik, Maestra ±12 detik), dia menggigit pelan lalu kabur.

Main berdua (kalau keduanya sedang santai):
- kejar-kejaran;
- yang satu menjilati kepala yang lain sementara yang dijilat mendengkur;
- Maestro memukul-mukul ekor Maestra yang sedang tidur siang, lalu Maestra kaget dan balas mengejarnya.

**Mode fokus:** begitu tab Chrome yang sedang kamu lihat adalah Instagram, TikTok, YouTube, atau X, Maestro melompat ke tab itu dan langsung mencakarnya sampai tertutup, kira-kira sedetik. Island memberi tahu situs apa yang ditutup. Kalau Maestro sedang tidak terlihat (dimatikan, atau tersembunyi karena ada app layar penuh lain di depan), tabnya langsung ditutup tanpa lompatan.

**Semua dari island**: Guardia tidak punya ikon di menu bar. Buka island (⌘Space) lalu ketik: *Mode fokus*, *Timer*, *Maestro* / *Maestra* untuk menyalakan atau mematikan kucing, atau *Keluar dari Guardia*.

**Dari Terminal, Raycast, atau Shortcuts**:
```sh
open -g guardia://search          # buka island (guardia://search/laporan langsung mencari)
open -g guardia://island/close    # tutup lagi (island/notes membuka catatan)
open -g guardia://catur           # halaman catur (catur/nyala, catur/mati)
open -g guardia://transkrip       # halaman transkrip (transkrip/rekam, transkrip/stop)
open -g guardia://focus/25        # mode fokus 25 menit
open -g guardia://stop            # hentikan timer dan mode fokus
open -g guardia://pet/on          # nyalakan Maestro (pet/off untuk mematikan)
open -g guardia://maestra/on      # nyalakan Maestra (maestra/off untuk mematikan)
open -g guardia://pet/try/laser   # coba sekarang: laser, claude, meal, feed, chase, groom, swat, plug, nap
open -g guardia://kursor/off       # kursor macOS kembali (kursor/on untuk Maestro)
open -g guardia://catatan/baru    # sticky baru di papan (catatan/tutup untuk selesai)
open -g guardia://kamar/malam     # lihat suasana lain (pagi, siang, sore, malam; guardia://kamar kembali ikut jam)
open -g guardia://playpause       # play / pause musik
open -g guardia://status          # tulis keadaan app ke ~/.guardia/status.json
```

## Mengubah sesuatu

- **Warna dan font**: edit `design/tokens.json`, lalu jalankan `node scripts/build-themes.mjs && ./install.sh`.
- **Kamar**: digambar di `wallpaper/src/room.js` (letak barang di `GEOMETRY`, cahaya tiap suasana di `MOODS`). Setelah mengubahnya, `node scripts/render-room.mjs` menulis keempat gambar dan `room.json` yang dipakai app (tambahkan `--preview` untuk hanya melihatnya di `build/preview/`).
- **Kamar 3D yang lama** (Blender) masih ada di git dengan tag `kamar-3d`.
- **Kursor**: digambar di `cursor/cursors.js`, lalu `node scripts/render-cursors.mjs maestro` (atau `maestra`, `kertas`) dan pasang Guardia lagi.
- **Maestro dan Maestra**: pose di `pet/poses.js`, bulu di `pet/cat.js` (`COATS`), lalu `node scripts/render-assets.mjs` (menulis `guardia-app/Resources/pet` dan `.../maestra`).

## Ikon app

```sh
./scripts/app-icons.sh apply     # gambar dan pasang ikon, rapikan Dock per kelompok
./scripts/app-icons.sh restore   # ikon asli dan urutan Dock lama kembali
```
- Jalankan dari Ghostty. App milik sistem (dari App Store: WhatsApp, LINE, Telegram, Office, CapCut, Jump Desktop, plus Tailscale dan Zoom) meminta password Mac sekali.
- Kalau macOS bilang Ghostty *"was prevented from modifying apps"*, nyalakan Ghostty di System Settings → Privacy & Security → App Management (jendelanya dibuka otomatis), lalu jalankan lagi.
- App yang update sendiri kehilangan ikon kertasnya dan malah tampil sebagai folder. Untuk app milikmu (Chrome, Discord, VS Code, dll.), Guardia memasangnya lagi sendiri sekitar 25 detik setelah update selesai dan memberi tahu lewat island (app yang sedang terbuka perlu ditutup ⌘Q dan dibuka lagi). Syaratnya Guardia dinyalakan sekali di System Settings → Privacy & Security → App Management.
- App milik sistem butuh password, jadi untuk itu island hanya mengingatkan; baris *Pasang ulang ikon app* di pencarian island menjalankan perintah di atas lagi.
- Supaya izin macOS (App Management, Desktop) tidak hilang tiap Guardia di-build ulang, jalankan `./scripts/signing-cert.sh` sekali: ini membuat sertifikat penandatangan "Guardia" di keychain login Mac ini saja, dan `build.sh` memakainya. Untuk berhenti, hapus "Guardia" di Keychain Access.
- Folder ikut berganti jadi map kertas manila:
  - folder bawaan (Desktop, Documents, Downloads, Pictures, Movies, Music, Public, Applications, bin, Koding) diberi cap tinta;
  - folder lain di Koding, di Desktop, dan di folder rumah diberi stiker warna berisi inisialnya.

  Ikon folder tersimpan sebagai file tersembunyi `Icon\r` di dalam folder. File itu sudah dimasukkan ke gitignore global, jadi tidak muncul di `git status`. Folder baru di Koding, Desktop, dan folder rumah langsung mendapat ikonnya sendiri (Guardia mengawasinya), termasuk saat namanya diganti. Untuk Desktop, Guardia perlu izin sekali: *Guardia ingin mengakses folder Desktop* → **Izinkan**.
- Gambarnya ada di `icons/emblems.js` (satu fungsi per app) dan `icons/folders.js`. Ubah, lalu jalankan `apply` lagi.

## Tema Chrome (sekali, manual)

Chrome hanya mau memuat tema buatan sendiri lewat tangan pemiliknya:
1. Buka `chrome://extensions` dan nyalakan *Developer mode* di kanan atas.
2. Klik *Load unpacked*, tekan ⌘⇧G, isi `~/Koding/desktop-customization/dotfiles/chrome/guardia-hitam`, lalu pilih foldernya.
3. *Developer mode* boleh dimatikan lagi. Foldernya jangan dipindah atau dihapus.

Untuk kembali: Settings → Appearance → *Reset to default*. Yang berubah hanya bingkai, tab, dan tab baru; isi situs dan kotak pencarian putih di tab baru tetap milik situsnya dan Google.

## Izin

- **Tidak** butuh Accessibility, Input Monitoring, atau Screen Recording. Reaksi mengetik Maestro cukup membaca "berapa detik sejak tombol terakhir ditekan"; laser dan elusan cukup membaca posisi kursor.
- macOS akan bertanya sekali untuk tiap app yang dikendalikan island. Pilih **OK**:
  - *Perekaman layar untuk Guardia*: saat catur pertama kali dinyalakan dari island, karena app yang dinyalakan Guardia memakai izin Guardia. Sesudah diizinkan, tekan *Mulai ulang* di halaman Catur.
  - *"Guardia ingin mengontrol Spotify"*: saat island pertama kali membaca lagu atau menekan play/pause.
  - *"Guardia ingin mengontrol Ghostty"*: saat pertama kali membuka Claude Code.
  - *"Guardia ingin mengontrol Google Chrome"*: saat pertama kali mode fokus melihat tab Chrome. Chrome hanya dibaca selama mode fokus dan saat Chrome ada di depan.
- Untuk pencarian, macOS bertanya sekali untuk folder **Desktop**, **Documents**, dan **Downloads**. Pilih **Izinkan** supaya isinya ikut dicari. Kalau ditolak, sisanya tetap bisa dicari.

## Membatalkan semuanya

```sh
./uninstall.sh
```
Perintah ini mengembalikan ⌘Space ke Spotlight, menu bar, warna aksen, wallpaper lama, kursor, dan setelan VS Code, serta menghapus app Guardia. Catatanmu dipindah ke folder `Catatan Guardia` di folder rumah, tidak ikut dihapus. Config lamamu disimpan di `~/.guardia/backup` selama Guardia terpasang. Paket Homebrew (Ghostty dan tiga font) tetap ada; perintah untuk menghapusnya ditampilkan di akhir. Jangan memakai `brew bundle cleanup`: itu menghapus semua paket yang *tidak* ada di `Brewfile`, termasuk milikmu yang lain.

## Catatan teknis

- **⌘Space** ditukar oleh `scripts/spotlight-key.sh swap` (`restore` untuk mengembalikan, `show` untuk melihat). Kalau Spotlight masih memegang ⌘Space, Guardia memakai ⌃Space dan memberi tahu sekali.
- Tes bagian yang tidak butuh layar (pencarian, tombol, catatan, tata letak papan, warna cetak): `./guardia-app/test.sh`. Gambar setiap keadaan island: `GUARDIA_SNAPSHOT=island build/app/Guardia.app/Contents/MacOS/Guardia --snapshot <folder>` (`room` untuk kamar dan papannya; tanpa itu, semuanya).
- Command Line Tools di Mac ini menyimpan `usr/include/swift/module.modulemap` lama yang membuat `swiftc` gagal. `guardia-app/build.sh` menyembunyikannya lewat VFS overlay, jadi tidak perlu sudo. Perbaikan permanennya adalah memasang ulang Command Line Tools.
- Border jendela (JankyBorders), SketchyBar, dan tema kertas yang lama untuk Spotify dan Chrome sudah tidak dipakai; `scripts/retired.sh` melepasnya dan ikut dijalankan oleh `install.sh`. Paketnya boleh dihapus: `brew uninstall borders sketchybar spicetify-cli`.
- Kursor diganti lewat fungsi internal macOS yang tidak didokumentasikan. Kalau suatu update macOS mematikannya, kursornya kembali ke bawaan. App yang menggambar kursornya sendiri (misalnya game) tidak ikut berubah.
- Kalau menu bar macOS masih terlihat: System Settings → Control Center → *Automatically hide and show the menu bar* → **Always**.
- Kamar adalah gambar diam; app hanya mencetak ulang bagian yang berubah (jarum, ping, sticky) dengan rumus warna yang sama di `Room/Grade.swift` dan `wallpaper/src/grade.js`. Tidak ada halaman web yang berjalan.
- Sesi Claude (untuk reaksi Maestro saat Claude selesai bekerja) dibaca dari `~/.claude/sessions/`, catatan internal Claude Code, bukan format yang dijanjikan. Kalau versi Claude Code berikutnya mengubahnya, reaksi itu berhenti.
