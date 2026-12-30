# Guardia

Desktop Mac ini sekarang adalah satu ruangan yang digambar seperti **komik yang dicetak di kertas tua** (lihat [DESIGN.md](DESIGN.md)). Cahaya di ruangan mengikuti matahari dan cuaca sungguhan di tempatmu. Kamarnya kecil dan dilihat dari dekat, supaya yang penting terbaca dari seberang layar. Barang-barangnya ikut hidup: catatanmu dan kotak-kotak hijau GitHub di papan tulis, kalender sobek, koneksi internet di layar iMac, jarum baterai, lampu lalu lintas yang menunjukkan seberapa sibuk Mac, foto-fotomu di rak, piringan hitam yang sedang diputar, dan dua kucing yang tinggal di lantai: Maestro yang oren dan Maestra yang tuxedo.

## Isinya

| Bagian | Apa | Di mana |
|---|---|---|
| Wallpaper hidup | Ruangan 3D yang dirender di **Blender** dengan shading cel (5 tingkat cahaya), garis tinta Freestyle yang dicetak paling akhir (tidak tertutup kabut berkas cahaya), dan grade cetak pudar. Ada 42 gambar sepanjang hari: pagi cahaya dingin dari jendela timur, sore berkas sinar matahari masuk lewat jendela sampai ke karpet dengan debu berkilau di dalamnya, malam lampu belajar yang berpendar dan lampu tumblr. Ditambah 6 gambar mendung untuk hari berawan atau hujan: tanpa berkas cahaya, ruangan sejuk. Kalender sobek (lengkap dengan pasaran Jawa), sampul lagu Spotify, foto-foto di rak, dan widget-widget kamar dicetak live di atasnya (lihat **Kamar** di bawah) | `blender/`, `wallpaper/` |
| Maestro dan Maestra | Dua kucing chibi bergaya tinta: Maestro oren yang sibuk, Maestra tuxedo yang pemalas. Jalan-jalan di lantai di setiap desktop (disembunyikan saat ada app layar penuh di depan), ikut suasana (hujan, musik, baterai, Mac panas, Claude bekerja), main berdua, naik ke atas jendela. Saat mode fokus, Maestro menjaga Chrome | `pet/`, `guardia-app/Sources/Pet.swift`, `Household.swift` |
| Island | Kapsul hitam di tengah atas: jam, dengan lagu atau timer di sampingnya. **⌘Space** membukanya untuk mencari aplikasi, file, folder, dan perintah (menggantikan Spotlight), plus Catatan, Laci, Claude Code, VS Code, Timer, Alarm, Fokus. Gayanya ditulis di [docs/DESIGN-UI.md](docs/DESIGN-UI.md) | `guardia-app/Sources/Island/`, `Search/`, `Launcher.swift` |
| Border jendela | Garis tinta di jendela aktif, garis pudar di jendela lain (JankyBorders) | `dotfiles/borders/` |
| Tema app | **Guardia Hitam** untuk VS Code dan Ghostty; tema kertas untuk Spotify (Spicetify) dan Chrome | `dotfiles/` |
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
  | Simpan ketikan sebagai catatan | ⌘N | klik *Catat “…”* |

  - Yang dicari adalah nama, bukan isi file. Dua kata juga bisa: `laporan ta` menemukan `Laporan bab 3` di dalam folder `TA`. Yang sering kamu buka naik ke atas.
  - Folder langsung di `~/Koding` terbuka di VS Code; ⌘↵ menawarkan Claude Code dan app lain.
  - Yang dilewati: `Library`, file tersembunyi, `node_modules`, cache, dan folder hasil build di dalam project. Daftar namanya hanya ada di memori Mac ini.
  - macOS bertanya sekali untuk Desktop, Documents, dan Downloads. Folder yang ditolak tidak ikut dicari, dan daftar hasil memberi tahu.
  - Perintah yang bisa diketik langsung: `timer 10 masak`, `alarm 7.30 bangun`, `fokus 25`, `claude <nama project>`, `putar <judul lagu>`, atau tempel link playlist Spotify untuk menyimpannya sebagai favorit.
- **Delapan ubin** untuk yang sering dipakai: *Catatan, Laci, Claude Code, VS Code, Timer, Alarm, Fokus, Spotify*. Pilih dengan klik atau tombol panah. Lagu dan timer yang sedang berjalan tampil di atasnya, lengkap dengan tombolnya.
  - **Catatan:** satu baris satu poin. Awali dengan `- ` untuk butir, `x ` untuk yang selesai, `# ` untuk judul. Tombol di atasnya mengatur warna, ukuran, dan gaya; tanpa pilihan, gayanya berlaku untuk satu baris. Isinya tertulis dengan kapur di papan tulis kamar dan disimpan di `~/.guardia/notes.txt`. Gaya juga bisa diketik: `{kuning tebal}kata{/}`. Kalau halamannya dikosongkan, isi terakhirnya disimpan di `~/.guardia/notes-sebelumnya.txt`.
  - **Laci:** tempat transit file. Seret file ke island, pindah ke desktop atau app lain, buka *Laci*, lalu seret keluar. Laci hanya mengingat letak file, tidak menyalinnya.
  - **VS Code** dan **Claude Code:** pilih folder di `~/Koding`. *Folder baru…* di daftar VS Code membuat foldernya sekalian.
- Yang jarang dipakai ditemukan dengan mengetik namanya: *Maestro*, *Maestra*, *Wallpaper hidup*, *Rak foto*, *Pasang ulang ikon app*, *Keluar dari Guardia*.
- **Terlipat**, island menampilkan jam, ditambah lagu, timer, jumlah file di Laci, atau baterai (hanya saat tinggal 20% atau kurang). Arahkan kursor ke sana untuk mengatur lagu atau menghentikan timer.
- Kalau ada jendela yang menutupi tengah atas layar, island yang diam turun ke belakangnya. **Dorong kursor ke tepi atas tengah** untuk memunculkannya.

**Maestro dan Maestra**
- Maestro oren dan sibuk. Maestra tuxedo (hitam, putih di tempat yang sama dengan krem Maestro, plus garis putih di dahi), sedikit lebih kecil, dan pemalas: lebih cepat tidur, suka tidur siang (mengetik tidak membangunkannya), jarang jalan, dan tidak ikut menepuk-nepuk.
- Di aplikasi layar penuh mereka disembunyikan, kecuali di Chrome: di sana mereka tetap menemani (Maestro menjaga tab saat mode fokus) sambil berjalan di dasar layar, karena Dock sedang tersembunyi.
- Klik untuk mengelus (mendengkur). Seret untuk mengangkat, lalu lepas dan dia jatuh ke lantai.
- Saat kamu mengetik, Maestro menepuk-nepuk. Kalau Mac tidak disentuh (Maestra 1 menit, Maestro 2 menit), mereka tidur, lalu bangun sambil meregang.
- Masing-masing bisa dimatikan atau dinyalakan sendiri dari pencarian island: ketik *Maestro* atau *Maestra*.

Mereka ikut yang sedang terjadi di Mac:
- **Claude bekerja:** Maestro duduk mengawasi layar. Begitu sebuah sesi Claude Code yang sudah bekerja 30 detik lebih mengembalikan giliran, dia mengeong dengan balon *"meong! NAMA: giliranmu"*.
- **Hujan:** keduanya duduk meringkuk dan malas jalan. **Petir:** setiap kilat di jendela kamar membuat mereka melompat kaget.
- **Musik** (Spotify/Music diputar): kepala mengangguk-angguk, ada not balok melayang.
- **Baterai ≤20% tanpa charger:** rebahan lemas dengan baterai kosong di atas kepala. Dicolok charger: bangun dan meregang.
- **Mac kepanasan** (lampu lalu lintas merah): lidah melet, uap panas di atas kepala.
- **Alarm atau timer berbunyi:** keduanya lari ke tengah layar dan mengeong (*"MEONG!"*) sampai kamu klik salah satu atau matikan di island.
- **Jam makan** (sekitar jam 12 dan jam 19, saat kamu di depan Mac): mereka duduk di samping mangkuk enamel dan bilang *"lapar…"*. Klik kucingnya untuk memberi makan. Kalau 25 menit tidak diberi, mereka menyerah sampai jam makan berikutnya.

Main denganmu:
- **Laser:** bagian bawah layar adalah lantainya, dari tepi paling bawah (di atas Dock juga boleh) sampai kira-kira 160 pt di atas Dock. Gerakkan kursor di situ dekat mereka dan mereka menoleh ke kursor. Goyangkan ke kiri-kanan (tiga kali bolak-balik) dan mereka mengintai sambil menggoyangkan pantat, lalu menerkam dengan kaki mendarat di kursor. Selama kursor terus bergoyang, mereka terus menerkam. Kucing yang jauh berlari mendekat dulu. Maestra ikut main, sedikit lebih lambat, dan laser membangunkannya dari tidur siang.
- **Elus:** usap kursor pelan di atas badannya (tanpa klik) dan dia mendengkur. Kelamaan (Maestro ±7 detik, Maestra ±12 detik), dia menggigit pelan lalu kabur.
- **Naik jendela:** sesekali mereka melompat ke atas jendela yang sedang di depan, lalu duduk atau tidur di situ. Kalau jendelanya digeser, ditutup, atau tertutup jendela lain, mereka turun.

Main berdua (kalau keduanya sedang santai):
- kejar-kejaran;
- yang satu menjilati kepala yang lain sementara yang dijilat mendengkur;
- Maestro memukul-mukul ekor Maestra yang sedang tidur siang, lalu Maestra kaget dan balas mengejarnya;
- saat kamu pergi, Maestra pindah dan tidur di samping Maestro;
- kalau keduanya naik ke jendela yang sama, yang baru datang mendorong yang lain sampai jatuh.

**Mode fokus:** begitu tab Chrome yang sedang kamu lihat adalah Instagram, TikTok, YouTube, atau X, Maestro melompat ke tab itu dan langsung mencakarnya sampai tertutup, kira-kira sedetik. Island memberi tahu situs apa yang ditutup. Kalau Maestro sedang tidak terlihat (dimatikan, atau tersembunyi karena ada app layar penuh lain di depan), tabnya langsung ditutup tanpa lompatan.

**Kamar** (widget di wallpaper)
- **Papan tulis** besar di atas meja, ditulis dengan kapur:
  - kiri: catatan dari island (kalau kosong, ada gambar Maestro tidur);
  - kanan, di balik garis kapur: kotak-kotak hijau GitHub 13 minggu terakhir, sama seperti grafik kontribusi di github.com tapi berdiri. Satu baris satu minggu (terlama di atas), satu kolom satu hari (Minggu dulu), nama bulan di kiri, hari ini dilingkari. Makin hijau terang, makin banyak kontribusinya; tingkatnya diambil langsung dari GitHub (akun yang login di `gh`). Diperbarui tiap 30 menit.
  - Commit ke **repo privat** hanya terhitung kalau di GitHub kamu menyalakan Settings → Public profile → **Include private contributions on my profile**. Tanpa itu, grafik publik dan papan ini tidak melihatnya, walaupun github.com menampilkannya untukmu saat kamu login.
- **Kalender sobek** di samping papan: tanggal, hari, dan pasaran.
- **Layar iMac**: koneksi internet. Guardia melakukan ping ke `1.1.1.1` tiap 15 detik; layar menampilkan hasil terakhir dalam ms (hijau di bawah 80 ms, kuning di bawah 200 ms, merah di atasnya), batang lima menit terakhir (× merah untuk ping yang tidak berbalas), dan keterangan *lancar*, *agak lambat*, *n% hilang*, atau *putus*. Kamar diperbarui sekali semenit, atau langsung saat koneksi putus atau kembali.
- **Panel jarum** di dinding ujung kanan meja: baterai MAC, IPHONE, AIRPODS, dan satu lagi (iPad, Magic Mouse, Keyboard, atau Trackpad). Perangkat yang tidak tersambung jarumnya diam di bawah nol. Petir kecil berarti sedang dicas; angka merah berarti ≤20%.
  - AirPods dan aksesori Bluetooth terbaca saat tersambung ke Mac.
  - iPhone/iPad terbaca lewat kabel, atau lewat Wi-Fi setelah disiapkan sekali: colok iPhone ke Mac, pilih **Trust**, lalu di Finder pilih iPhone-nya dan centang **Show this iPhone when on Wi-Fi**. Setelah itu cukup satu jaringan Wi-Fi.
- **Rak foto** di kanan: lima bingkai berisi foto pilihanmu (ketik *Rak foto* di island), di antara sirih gading, buku, kucing keramik, dan lilin. Sebelum kamu memilih, bingkainya berisi gambar.
- **Lemari piringan hitam** di bawah rak foto: sampul lagu Spotify yang sedang diputar berdiri di atasnya, di samping pemutar piringan hitam.
- **Lampu lalu lintas** di rak paling atas: seberapa sibuk Mac. Hijau = santai, kuning = sibuk (prosesor di atas 60%, memori mulai sesak, atau mulai panas), merah = berat (prosesor di atas 85%, memori kritis, atau panas).
- **Jendela**: cuaca sungguhan di lokasi Mac (dari Open-Meteo). Cerah, berawan sebagian (awan lewat), mendung (ruangan sejuk tanpa berkas cahaya), hujan (hujan turun dan tetesan di kaca), badai (sesekali kilat), kabut. Malam yang cerah ada bintang.

**Semua dari island**: Guardia tidak punya ikon di menu bar. Buka island (⌘Space) lalu ketik: *Mode fokus*, *Timer*, *Maestro* / *Maestra* untuk menyalakan atau mematikan kucing, *Wallpaper hidup*, atau *Keluar dari Guardia*. *Wallpaper hidup* yang dimatikan tidak mengembalikan wallpaper lama: ruangan dibekukan menjadi gambar diam dari saat itu (di semua Space, dan juga jadi gambar layar kunci), dan memori untuk halaman hidupnya dilepas.

**Dari Terminal, Raycast, atau Shortcuts**:
```sh
open -g guardia://search          # buka island (guardia://search/laporan langsung mencari)
open -g guardia://island/close    # tutup lagi (island/notes membuka catatan)
open -g guardia://focus/25        # mode fokus 25 menit
open -g guardia://stop            # hentikan timer dan mode fokus
open -g guardia://pet/on          # nyalakan Maestro (pet/off untuk mematikan)
open -g guardia://maestra/on      # nyalakan Maestra (maestra/off untuk mematikan)
open -g guardia://pet/try/laser   # coba sekarang: laser, thunder, claude, meal, feed, chase, groom, swat, plug, climb
open -g guardia://wallpaper/off   # bekukan wallpaper jadi gambar diam (wallpaper/on untuk hidup lagi)
open -g guardia://playpause       # play / pause musik
open -g guardia://status          # tulis keadaan app ke ~/.guardia/status.json
open -g guardia://weather/rain    # coba cuaca di jendela (clear, partly, cloudy, rain, storm, fog) sampai laporan cuaca berikutnya
```

## Mengubah sesuatu

- **Warna dan font**: edit `design/tokens.json`, lalu jalankan `node scripts/build-themes.mjs && ./install.sh`.
- **Lokasi** (matahari dan cuaca): diambil dari lokasi Mac lewat Location Services. Kalau izinnya ditolak, dipakai `location` di `design/tokens.json` (bawaan: Jakarta). Ke layanan cuaca hanya dikirim posisi yang dibulatkan (±10 km).
- **Ruangan**: dibangun lewat script di `blender/kamar/` (`room.py`, `props.py`, `lights.py`). File `blender/kamar.blend` bisa dibuka langsung di Blender untuk dilihat atau diutak-atik. Setelah mengubah script:
  ```sh
  blender -b --factory-startup --python blender/build.py -- --scale 0.5 --phase 1.53 --out build/blender/coba.png   # uji satu gambar
  blender -b --factory-startup --python blender/render.py -- --scale 1.0 --save                                       # render ulang sehari penuh, cerah dan mendung (±1,5 jam)
  blender -b --factory-startup --python blender/masks.py                                                             # mask widget dan jendela (setelah benda dipindah)
  node scripts/preview.mjs --times 07:30,16:30,21:00                                                                  # lihat hasil akhirnya di build/preview/
  node scripts/preview.mjs --times 21:00 --query "demo=1&weather=rain"                                                # dengan widget contoh dan hujan
  ```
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

## Tema yang perlu satu langkah manual

**Chrome** hanya mau memuat tema lokal secara manual. Buka `chrome://extensions`, nyalakan *Developer mode*, klik *Load unpacked*, lalu pilih `dotfiles/chrome/kertas-theme`. Tab baru akan menampilkan ruanganmu.

## Izin

- **Tidak** butuh Accessibility, Input Monitoring, atau Screen Recording. Reaksi mengetik Maestro cukup membaca "berapa detik sejak tombol terakhir ditekan"; laser dan elusan cukup membaca posisi kursor.
- macOS akan bertanya sekali untuk tiap app yang dikendalikan island. Pilih **OK**:
  - *"Guardia ingin mengontrol Spotify"*: saat island pertama kali membaca lagu atau menekan play/pause.
  - *"Guardia ingin mengontrol Ghostty"*: saat pertama kali membuka Claude Code.
  - *"Guardia ingin mengontrol Google Chrome"*: saat pertama kali mode fokus melihat tab Chrome. Chrome hanya dibaca selama mode fokus dan saat Chrome ada di depan.
- Untuk pencarian, macOS bertanya sekali untuk folder **Desktop**, **Documents**, dan **Downloads**. Pilih **Izinkan** supaya isinya ikut dicari. Kalau ditolak, sisanya tetap bisa dicari.
- Untuk widget kamar, macOS bertanya sekali:
  - *"Guardia ingin menggunakan lokasi Anda"*: untuk cuaca dan posisi matahari. Kalau ditolak, dipakai Jakarta.
  - *"Guardia ingin menggunakan Bluetooth"*: untuk baterai AirPods dan aksesori.

## Membatalkan semuanya

```sh
./uninstall.sh
```
Perintah ini mengembalikan ⌘Space ke Spotlight, menu bar, warna aksen, wallpaper lama, setelan VS Code, dan Spotify asli, mematikan border, serta menghapus app Guardia. Config lamamu disimpan di `~/.guardia/backup` selama Guardia terpasang. Paket Homebrew tetap ada; hapus dengan `brew bundle cleanup --file=Brewfile --force` kalau mau.

## Catatan teknis

- **⌘Space** ditukar oleh `scripts/spotlight-key.sh swap` (`restore` untuk mengembalikan, `show` untuk melihat). Kalau Spotlight masih memegang ⌘Space, Guardia memakai ⌃Space dan memberi tahu sekali.
- Tes bagian yang tidak butuh layar (pencarian, tombol): `./guardia-app/test.sh`. Gambar setiap keadaan island: `GUARDIA_SNAPSHOT_ISLAND=1 build/app/Guardia.app/Contents/MacOS/Guardia --snapshot <folder>`.
- Command Line Tools di Mac ini menyimpan `usr/include/swift/module.modulemap` lama yang membuat `swiftc` gagal. `guardia-app/build.sh` menyembunyikannya lewat VFS overlay, jadi tidak perlu sudo. Perbaikan permanennya adalah memasang ulang Command Line Tools.
- Setelah Spotify update, jalankan `spicetify backup apply` sekali lagi.
- Kalau menu bar macOS masih terlihat: System Settings → Control Center → *Automatically hide and show the menu bar* → **Always**.
- Wallpaper digambar ulang sekali semenit, dan saat sebuah widget berubah. Gambar tiap widget disimpan, jadi yang tidak berubah tidak digambar lagi. Debu di sinar matahari hanya beranimasi saat sore; hujan di jendela adalah kanvas kecil yang hanya bergerak saat hujan (diam saat Mac pakai baterai, dan berhenti sendiri saat desktop tertutup jendela).
- Garis-garis halus yang dulu kadang muncul di wallpaper (ronde 6) ternyata dari butiran film: rumus acaknya kehabisan presisi setelah wallpaper menyala beberapa menit. Rumusnya sudah diganti.
- Saat *Wallpaper hidup* dimatikan, ruangan beku menjadi gambar diam, termasuk widget-widgetnya. Nyalakan lagi supaya catatan, baterai, dan lainnya ikut berubah.
- Sesi Claude (untuk reaksi Maestro saat Claude selesai bekerja) dibaca dari `~/.claude/sessions/`, catatan internal Claude Code, bukan format yang dijanjikan. Kalau versi Claude Code berikutnya mengubahnya, reaksi itu berhenti.
