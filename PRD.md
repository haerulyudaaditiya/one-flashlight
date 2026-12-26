# PRD — One Flashlight

## 1. Ringkasan Produk
**One Flashlight** adalah game 3D First-Person Co-op Horror-Comedy yang dibangun dengan **Godot 4.8**. Pemain—baik sendiri (**Solo Mode**) maupun bersama 2–4 orang via **LAN Multiplayer**—berperan sebagai petugas shift malam di fasilitas terbengkalai yang gelap gulita. Tugas mereka sederhana namun kacau: mengumpulkan barang berharga (*loot*) hingga mencapai kuota ronde dan kabur lewat elevator, sambil berbagi **hanya SATU senter** untuk mengusir monster pemalu namun mematikan (*The Shy Stalker*).

---

## 2. Jadwal & Deadline Akademik
- **Mata Kuliah:** Lingkungan Virtual (Final Project)
- **Deadline Pengumpulan:** **8 Januari 2027** (export Windows `.exe` + `.pck` diunggah ke BOC / Google Drive).
- **Jadwal Presentasi:** **11–12 Januari 2027** (demo live + slide presentasi).
- **Strategi Pengerjaan:** *MVP-first* agar pada **3 Januari 2027 (`v1.0`)** seluruh syarat rubrik sudah 100% aman dan siap kumpul, menyisakan **4–8 Januari** untuk *comedy juice*, polish, dan pengujian Windows `.exe`.

---

## 3. Matriks Kepatuhan Rubrik Wajib (100% Pass Criteria)

| No | Syarat Rubrik | Implementasi di *One Flashlight* | Target Milestone | Kriteria Lulus |
|----|---------------|----------------------------------|------------------|----------------|
| 1 | **Engine Godot (2D/3D)** | Game 3D First-Person di Godot 4.8 (`gl_compatibility`) | `v0.5` | Berjalan lancar di Linux & Windows `.exe` |
| 2 | **Texture / Background** | Fasilitas gelap 5 area bertekstur low-poly + PSX horror shader + fog | `v1.0` | Tidak lagi polos/graybox, atmosfer gelap terasa kuat |
| 3 | **Main Character (Player)** | Karakter 3D FP (dengan toggle TP `V` opsional dari template), gerak/interaksi mulus di Solo & LAN | `v0.5` | Kontrol responsif, animasi/model terlihat oleh rekan LAN |
| 4 | **Enemy (Musuh)** | *The Shy Stalker* dengan AI `NavigationAgent3D` (patrol, dengar suara, kejar, takut senter 3 detik) | `v0.5` (AI) & `v1.0` (Model) | Bisa mengejar, membeku/kabur saat disorot, dan mengalahkan player |
| 5 | **Score (Skor)** | Sistem kuota skor ronde dari deposit Light Loot (`+100`) & Heavy Loot (`+500`) di Elevator + tracking statistik akhir ronde | `v0.5` | HUD skor real-time tersinkronisasi; kuota memicu tombol Extract |
| 6 | **Minimal 3 Tombol UI** | Main Menu: **`Play`** (Solo / Host / Join), **`Tutorial`**, **`Exit`**, ditambah `Options` & `Pause Menu` (`Resume`, `Tutorial`, `Options`, `Main Menu`, `Exit`) | `v1.0` | Semua tombol berfungsi penuh tanpa bug fokus mouse/cursor |
| 7 | **Sound (Backsound & Effect)** | BGM ambient horor-komedi (Menu + In-Game) + SFX lengkap (klik senter, tampar `R`, lempar, langkah berat, deposit, Panic Ping `Q`, teriakan musuh, tombol UI) | `v1.0` & `v1.1` | Audio terdengar jelas, ada pengaturan volume di `Options` |

---

## 4. Mode Bermain & Target Pengguna
1. **Solo Mode (Prioritas Penilaian Dosen):**
   - Langsung masuk ke permainan tanpa perlu setup IP/Port.
   - Kuota skor disesuaikan untuk 1 pemain (misal `600` poin).
   - Jika tertangkap *The Shy Stalker*, langsung masuk layar Game Over dengan tombol *Retry*.
2. **LAN Multiplayer (2–4 Pemain — Prioritas Demo & Keseruan Co-op):**
   - **Host LAN:** Membuka server `ENetMultiplayerPeer` (port default `7777`) dan langsung masuk ke Safe Elevator.
   - **Join LAN:** Memasukkan IP lokal host (dan pada `v1.1` mendukung **LAN Auto-Discovery** via UDP broadcast).
   - Kuota skor otomatis berskala sesuai jumlah pemain (`1p: 600`, `2p: 1000`, `3p: 1300`, `4p: 1600`).

---

## 5. Kebutuhan Fungsional (Functional Requirements)
- **FR-01 — Single Shared Flashlight:** Hanya ada 1 objek senter di dunia. Bisa dinyalakan/dimatikan (`LMB`), dilempar dengan fisika (`RMB`) dan tetap menyala di lantai, serta diambil (`E`) oleh pemain mana pun.
- **FR-02 — Battery & Slap-to-Fix:** Baterai berkurang saat senter menyala; di bawah 25% atau setelah benturan keras senter berkedip. Tekan `R` untuk menampar senter agar stabil sementara, atau isi ulang di Charging Dock Elevator.
- **FR-03 — Dual-Tier Loot & Deposit:** Spawn acak Light Loot (`+100`) dan Heavy Loot (`+500`, speed `0.7x`, langkah bising) di ruangan fasilitas. Setor di Loot Deposit Box Elevator untuk menambah skor tim.
- **FR-04 — Enemy AI & Light Counterplay:** *The Shy Stalker* berpatroli, merespons suara bising, mengejar pemain di gelap, dan membeku/mundur 3 detik jika terkena sorotan langsung senter.
- **FR-05 — Panic Ping (`Q`):** Mengirim sinyal suara & marker arah HUD tembus dinding ke rekan tim, sekaligus menarik perhatian musuh ke lokasi pengirim.
- **FR-06 — Round Loop & Funny Titles:** Saat kuota tercapai, Extract Button di Elevator aktif. Menekannya mengakhiri ronde (Victory) dan menampilkan skor + gelar kocak akhir ronde.
- **FR-07 — Complete Menu & Tutorial:** Main Menu yang rapi dengan layar Tutorial visual singkat (kontrol + 3 aturan inti) agar dosen paham cara main dalam <10 detik.
- **FR-08 — Audio System:** Backsound looping halus + SFX 3D spasial dan UI SFX dengan kontrol volume Master/BGM/SFX.

---

## 6. Kebutuhan Non-Fungsional (Non-Functional Requirements)
- **NFR-01 — Performa:** Minimal 30–60 FPS stabil pada **Intel UHD Graphics 620** (720p/1080p) menggunakan renderer `gl_compatibility`.
- **NFR-02 — Stabilitas Jaringan:** Tidak crash jika klien disconnect mendadak; jika pemegang senter disconnect, senter otomatis jatuh ke lantai di posisi terakhirnya.
- **NFR-03 — Portabilitas Build:** Export Windows `.exe` self-contained dari CachyOS, ukuran build ringan (<250 MB idealnya), bebas dependensi eksternal.
- **NFR-04 — Kejelasan UX:** Cursor mouse otomatis `CAPTURED` saat gameplay dan `VISIBLE` saat Menu / Pause / End Screen.

---

## 7. Roadmap Milestone Detail

### `v0.5` — Core Graybox Playable (27–30 Desember 2026)
- Rename project ke `One Flashlight` & kunci renderer `gl_compatibility`.
- Bangun map 5 area versi CSG graybox + `NavigationRegion3D` ter-bake.
- Implementasi 1 senter tersinkronisasi (ambil `E`, nyala/mati `LMB`, lempar `RMB` tetap nyala).
- Implementasi AI *The Shy Stalker* (patrol, chase, stun/retreat 3 detik saat disorot senter).
- Implementasi Light & Heavy Loot, deposit di Elevator, kuota skor, Extract Button, Victory & Game Over dasar.
- **Exit Criteria:** 1 ronde penuh bisa dimainkan sampai menang/kalah di Solo Mode dan 2 instance LAN lokal tanpa error.

### `v1.0` — Submission-Ready / 100% Rubrik (31 Desember 2026 – 3 Januari 2027)
- Ganti graybox dengan aset 3D `.glb` (Quaternius / Kenney / Hunyuan3D via Kaggle/Colab).
- Pasang `psx-horror-3d-shaders-essentials` (Compatibility-safe) + Fog & lighting atmosfer gelap.
- Selesaikan Main Menu (`Play` Solo/Host/Join, `Tutorial`, `Options`, `Exit`), Pause Menu, dan End-of-Round UI.
- Pasang BGM (Google Flow Music / ACE-Step) dan SFX lengkap (`godot_sound_manager` + `sfx-kit`).
- **Exit Criteria:** Seluruh 7 item rubrik terpenuhi 100% dan layak dikumpulkan kapan saja.

### `v1.1` — Juice & Comedy Boost (4–5 Januari 2027)
- Implementasi mekanik **Slap-to-Fix Battery (`R`)** + Charging Dock + animasi/camera jolt + *PLAK!* SFX.
- Implementasi **Panic Ping (`Q`)** + marker HUD rekan + trigger suara musuh.
- Implementasi **End-of-Round Funny Titles** berdasarkan statistik ronde.
- Tambahkan **LAN Auto-Discovery** (UDP scan), screen shake saat dikejar, dan lampu lorong berkedip.

### `v1.2` — Stretch Goals, Export & QA (6–8 Januari 2027)
- **Stretch (hanya jika `v1.1` 100% stabil):** Musuh ke-2 (*The Gremlin* pencuri senter/loot) dan/atau 3D Proximity VoIP (`two-voip-godot-4`).
- Export Windows `.exe` dari Godot 4.8 di CachyOS, lakukan smoke test minimal 1x di PC Windows asli.
- Packaging akhir untuk upload BOC/GDrive (maksimal 8 Januari 2027) dan siapkan materi presentasi `.pptx` untuk 11–12 Januari 2027.

---

## 8. Out of Scope (Permanently Excluded)
Untuk mencegah *scope creep*, konsep dan fitur berikut **tidak akan dikerjakan**:
- Online matchmaking internet / dedicated cloud server / Steamworks.
- Procedural infinite map generation (cukup 1 map kompak 5 area dengan spawn loot acak).
- Inventory grid kompleks, crafting, senjata api, atau skill tree.
- Konsep game lama yang sudah digugurkan (2D Space Shooter, Squash the Creeps mod, Potong Rumput, Exit 8/Pos Ronda, Rhythm, Stealth Mic, dll.).
