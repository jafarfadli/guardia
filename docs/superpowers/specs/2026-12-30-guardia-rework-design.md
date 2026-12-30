# Rework Guardia: kamar 2D, island gelap, pencarian, transkrip, catur

Status: **draf, menunggu persetujuan** (30 Desember 2026). Belum ada kode yang diubah.

Gambar rancangan ada di [2026-12-30-guardia-rework/](2026-12-30-guardia-rework/). Isinya contoh, bukan data asli.

## Tujuan

1. Wallpaper 3D diganti gambar 2D yang isinya hanya hal berguna: catatan, GitHub, ping, CPU, RAM, dan kucing.
2. Island dan VS Code jadi hitam, modern, dan menyatu dengan macOS.
3. Live Transcript dan chess-sf dikontrol dari island, bukan dari menu bar.
4. Catatan jadi sticky notes: banyak bagian, ditambah catatan cepat yang terpisah.
5. Island mencari aplikasi dan file, menggantikan ⌘Space.

Ukuran berhasil: setiap hal sehari-hari selesai dari satu tempat (⌘Space), tanpa perlu menghafal apa pun, dan Guardia memakai RAM lebih sedikit daripada sekarang.

## Dua gaya, satu batas

- **Di dinding** (wallpaper, sticky, kucing): tetap komik tinta di kertas tua. `DESIGN.md` berlaku penuh di sini dan tidak diubah.
- **Di atas jendela** (island, panel, VS Code, Ghostty): hitam, font SF, SF Symbols, sudut membulat ala Apple. Aturannya ditulis di berkas baru `docs/DESIGN-UI.md`.
- Warna di UI hanya untuk arti: merah = merekam atau berhenti, hijau = aktif, oranye = timer atau peringatan, biru = pilihan.

## 1. Wallpaper 2D

![sore](2026-12-30-guardia-rework/wallpaper-sore.jpg)
![malam](2026-12-30-guardia-rework/wallpaper-malam.jpg)

- **Papan gabus** (kiri): sticky notes. **Poster GitHub** dan **panel Mac** (kanan): CPU, RAM, ping.
- Sisi paling kanan dikosongkan untuk Stacks di Desktop.
- **Diubah setelah dicoba (30 Des):** paling banyak 6 sticky; di sebelahnya tergantung tiga foto, kartu alarm, dan kalender; lampu diganti tanaman, dan malam diterangi lampu-lampu kecil di bawah langit-langit; cahaya jendela jatuh di atas semuanya.
- Empat suasana mengikuti jam: pagi, siang, sore, malam.
- **Panel Mac:** jarum CPU dan RAM memakai hijau, kuning, merah. RAM merah mengikuti tekanan memori dari macOS, bukan hanya persentase. Angka diperbarui tiap 5 detik, dan berhenti saat desktop tertutup jendela.
- **Kucing** tinggal di lantai kamar, di belakang jendela, jadi tidak pernah menutupi pekerjaan. Mereka keluar ke atas jendela hanya untuk alarm dan mode fokus.

**Cara kerja.** Latar digambar sekali oleh skrip (memakai `ink.js` dan `grade.js` yang sudah ada) menjadi empat gambar. App menampilkannya langsung dan menggambar widget di atasnya secara native. Halaman web di wallpaper (WKWebView) dihapus; hari ini halaman itu memakai ±330 MB.

**Yang hilang:** Blender dan 48 gambarnya, kalender, jarum baterai, rak foto, sampul lagu, lampu lalu lintas, dan cuaca, termasuk reaksi kucing pada hujan dan petir. Izin lokasi dan Bluetooth tidak diperlukan lagi. Lagu dan peringatan baterai lemah tetap ada di island. Foto di `~/.guardia/photos` tidak dihapus.

## 2. Sticky notes

- Satu sticky = satu bagian, dengan judul, warna, dan daftar centang.
- **Langsung di desktop:** klik untuk menulis, klik kotak untuk mencentang, seret untuk memindah, `+` di papan untuk sticky baru.
- **Satu jenis saja** (diubah setelah dicoba, 30 Des: "catatan cepat disatuin aja sama yang biasa"): baris pertama adalah judul, dan sticky yang isinya satu baris menjadi kertas kecil. Mencatat cepat dari mana saja: ⌘Space, ketik, ⌘N. Arahkan kursor lalu klik × untuk membuang (bisa dibatalkan beberapa detik).
- **Dari island:** ubin *Catatan* membuka semua sticky, untuk saat desktop tertutup jendela.
- Warna, ukuran, dan gaya tulisan dari versi sekarang tetap ada.
- Isi yang kepanjangan dipotong dengan tulisan "+3 lagi"; klik untuk melihat semuanya. Huruf tidak pernah dikecilkan.
- **Penyimpanan:** satu berkas teks per sticky di `~/.guardia/notes/`, urutan dan warna di `board.json`. `notes.txt` yang sekarang otomatis menjadi sticky pertama, dan berkas aslinya disimpan.

## 3. Island

![island](2026-12-30-guardia-rework/island.jpg)

- **Terlipat:** jam, ditambah paling banyak dua hal yang sedang berjalan. Urutan prioritas: merekam, timer, catur, lagu.
- **Dibuka** (klik atau ⌘Space): kotak cari, apa yang sedang berjalan, dan delapan ubin.
- **Mengetik:** satu daftar berisi aplikasi, file, folder, dan perintah. "timer 10" dan "alarm 7.30" tetap berfungsi.
- Setiap panel punya satu tombol kembali, Esc selalu mundur satu langkah, dan semua pintasan yang berlaku tertulis di baris bawah.
- Setelan yang jarang dipakai (kucing, ikon app, keluar) ditemukan dengan mengetik namanya.

`Island.swift` (1.198 baris, digambar manual) diganti SwiftUI dan dipecah: jendela, keadaan, dan satu berkas per panel. Perilaku yang sudah matang dipertahankan: mundur di belakang jendela yang menutupi, dorong tepi atas, tampil di atas layar penuh, dan Laci.

## 4. Pencarian

![seret ke Chrome](2026-12-30-guardia-rework/seret-ke-chrome.jpg)

| Aksi | Tombol | Dengan mouse |
|---|---|---|
| Buka | ↵ | klik |
| Buka dengan… | ⌘↵ | klik kanan |
| Salin path | ⌘C | klik kanan |
| Taruh di Laci | ⌘L | klik kanan |
| Tampilkan di Finder | ⌘R | klik kanan |
| Pindahkan ke app lain | | seret |

- Saat file mulai diseret, island mengecil supaya tidak menutupi tujuan, juga di atas Chrome layar penuh.
- **Indeks sendiri**, bukan Spotlight: nama aplikasi serta nama file dan folder di folder rumah, disimpan di memori dan diperbarui begitu ada perubahan. `node_modules`, `.git`, `.venv`, `Library`, dan sejenisnya dilewati. Target: hasil tampil di bawah 30 ms per ketikan.
- **Urutan hasil:** nama yang diawali ketikan, lalu awal kata, lalu huruf yang berurutan. Yang sering dan baru dibuka naik. Aplikasi mendahului file bila sama kuat.
- Versi pertama mencari nama, bukan isi file.
- **⌘Space:** pintasan Spotlight dipindah ke ⌃Space (sekarang milik Guardia), jadi keduanya bertukar. `uninstall.sh` mengembalikannya. Kalau pintasan gagal didaftarkan, island memberi tahu dan ⌃Space tetap membuka Guardia.
- **Izin:** macOS bertanya sekali masing-masing untuk Desktop, Documents, dan Downloads. Folder yang ditolak dilewati dan disebutkan di hasil pencarian.

## 5. Transkrip dan catur

![transkrip dan catur](2026-12-30-guardia-rework/transkrip-catur.jpg)

Tiga cara yang dipertimbangkan:

| Cara | Penilaian |
|---|---|
| **A. App tetap terpisah, island menjadi remote-nya** | **Dipilih.** Mesin yang sudah teruji tidak disentuh, dan kalau satu macet yang lain tetap jalan |
| B. Semua digabung ke dalam Guardia | Menulis ulang ±6.000 baris Swift dan pengenal papan Python, tanpa manfaat yang terlihat |
| C. Island menekan pintasan ⌃⌥ secara tersembunyi | Butuh izin Accessibility dan tidak tahu keadaan app |

- Kedua app membuka soket lokal (hanya bisa diakses akunmu). App mengirim keadaannya, island mengirim perintah; satu pesan JSON per baris.
- **Ikon menu bar mereka sembunyi selama Guardia tersambung** dan muncul lagi kalau Guardia mati, jadi kontrolnya tidak pernah hilang.
- Semua pintasan ⌃⌥ tetap sama.
- **Transkrip:** mulai/berhenti, mikrofon, teks di layar, sumber suara, terjemahan, bahasa, tandai momen, transkrip terakhir. Gaya teks, daftar rekaman, dan ringkasan tetap di jendela app (*Setelan lain…*).
- **Catur:** semua isi menu yang sekarang. Island menyalakannya saat dibutuhkan dan mematikannya saat selesai; hari ini ia memakai ±400 MB walaupun tidak dipakai. Selama panelnya terbuka, pembacaan papan dijeda, seperti menu yang sekarang.
- Kalau app belum jalan, ubinnya menawarkan *Nyalakan*. Kalau tidak menjawab dalam 3 detik, panel menampilkan sebabnya dan tombol *Coba lagi*.

**Hal khusus:**
- Catur yang dinyalakan Guardia memakai izin Screen Recording milik Guardia, jadi macOS akan bertanya sekali. Ini diuji lebih dulu sebelum panelnya dibuat.
- Live Transcript hanya bisa dibangun di Mac mini, karena sertifikat dan kuncinya ada di sana. Kodenya ditulis di sini, dibangun di sana, lalu dipasang dengan `./install.sh`.

## 6. VS Code dan lainnya

![vscode](2026-12-30-guardia-rework/vscode.jpg)

- Tema baru **Guardia Hitam** untuk VS Code dan Ghostty: latar hitam, panel abu-abu sangat gelap, warna sintaks ala Xcode. Font tetap.
- Border tinta (JankyBorders) dihapus: tidak cocok dengan gaya baru dan memakai 171 MB.
- Tema Spotify dan Chrome dikembalikan ke aslinya, yang memang sudah gelap.
- Ikon app dan folder tidak diubah.

## Urutan pengerjaan

Setiap tahap langsung terpasang dan bisa dipakai, lalu menunggu masukan sebelum lanjut. Tiap tahap punya rencana kerja sendiri.

| Tahap | Isi |
|---|---|
| 0 | Commit pekerjaan November, tandai versi 3D dengan tag `kamar-3d` supaya bisa kembali |
| 1 | Island baru, pencarian, ⌘Space, tema VS Code dan Ghostty |
| 2 | Wallpaper 2D, sticky notes, CPU/RAM/ping, kucing; 3D dihapus |
| 3 | Catur |
| 4 | Transkrip |
| 5 | Rapikan `install.sh`, `uninstall.sh`, README, HANDOFF |

Island lebih dulu karena catatan cepat, catur, dan transkrip semuanya bergantung padanya.

## Pengujian

- Tes otomatis untuk bagian tanpa layar: urutan hasil pencarian, pembaruan indeks, penyimpanan dan pemindahan catatan, dan pesan soket (termasuk app mati di tengah jalan).
- `Guardia --snapshot` menggambar setiap keadaan island dan wallpaper untuk dibandingkan dengan rancangan ini.
- chess-sf dan live-transcript: tes mereka yang ada harus tetap lulus.
- RAM dan prosesor diukur dengan cara yang sama sebelum dan sesudah tiap tahap.
- Dicoba langsung oleh pemilik: menyeret file ke Chrome layar penuh, menulis di sticky, merekam dari island.

## Di luar rancangan ini

Pencarian isi file, sinkronisasi catatan ke iPhone, kalkulator di pencarian, dan ikon app bergaya baru.
