# Game Design Document (GDD) — One Flashlight

## 1. Konsep Inti & Pilar Desain
- **Elevator Pitch:** *"Lethal Company versi super ringkas di mana satu tim cuma dikasih SATU senter."*
- **Genre:** 3D First-Person Co-op Horror-Comedy (Solo & LAN 2–4 Player).
- **3 Pilar Desain:**
  1. **Kelangkaan Cahaya = Sumber Komedi & Kerja Sama:** Hanya ada 1 senter di seluruh fasilitas. Pemain harus memutuskan siapa yang pegang senter, siapa yang angkut Heavy Loot, atau kapan melempar senter ke lantai demi menyelamatkan teman.
  2. **Risiko vs. Imbalan yang Instan Terasa:** Heavy Loot memberi 5x skor (`+500` vs `+100`) tapi membuat gerak lambat dan langkah sangat berisik.
  3. **Ronde Singkat & Intens (3–5 Menit):** 1 map kompak 5 area tanpa lorong kosong berkepanjangan—cocok untuk demo presentasi dosen dan replay cepat.

---

## 2. Alur Permainan (Core Loop)
1. **Main Menu:** Pilih `Play` -> `Solo`, `Host LAN`, atau `Join LAN`.
2. **Spawn di Safe Elevator (Terang):**
   - Pintu elevator terbuka setelah hitung mundur singkat (atau saat Host menekan tombol Start/Buka Pintu).
   - **1 Senter** sudah tersedia di lantai/rak Elevator (atau langsung di tangan pemain saat Solo).
   - Target **Kuota Skor** tampil di HUD (misal `0 / 600` untuk Solo, `0 / 1000` untuk 2 player).
3. **Eksplorasi & Pengumpulan Loot:**
   - Masuk ke 4 area gelap di luar Elevator untuk mencari Light & Heavy Loot yang di-spawn acak setiap ronde.
   - Bawa loot kembali ke **Loot Deposit Box** di dalam Elevator untuk menambah skor tim.
4. **Bertahan Hidup dari *The Shy Stalker*:**
   - Dengar suara langkah/geraman musuh di kegelapan.
   - Sorot langsung dengan senter untuk membekukan & mengusirnya selama 3 detik, atau lempar senter ke lantai untuk menciptakan titik terang darurat.
5. **Ekstraksi & Penutup Ronde:**
   - Begitu `current_score >= quota_score`, **Extract Button** di Elevator menyala hijau (pemain juga boleh terus mencari skor ekstra untuk *high score*).
   - Menekan Extract Button (saat semua pemain hidup berada di dalam Elevator) menutup pintu dan memicu **Victory Screen** + **Funny Titles**.
   - Jika semua pemain tumbang -> **Game Over Screen** + tombol *Retry* / *Main Menu*.

---

## 3. Skema Kontrol (Keyboard & Mouse)

| Input | Aksi | Catatan |
|-------|------|---------|
| `W A S D` | Gerak | Kecepatan `0.7x` saat membawa Heavy Loot |
| `Mouse` | Lihat sekitar (FP Camera) | Sensitivitas bisa diatur di `Options` |
| `Shift` | Sprint | Nonaktif atau sangat terbatas saat bawa Heavy Loot |
| `Space` | Lompat | Standar template |
| `E` | Interact / Pickup / Drop / Deposit / Revive / Extract | Kontekstual via `RayCast3D` kamera (`range ~2.5m`) |
| `LMB` (Klik Kiri) | Nyalakan / Matikan Senter | Hanya saat memegang senter |
| `RMB` (Klik Kanan) | Lempar Senter (Physics Throw) | Senter terlempar sebagai `RigidBody3D` dan **tetap menyala** |
| `R` | Slap-to-Fix Battery | Menampar senter yang berkedip (*PLAK!* SFX + jolt) |
| `Q` | Panic Ping | Teriakan panik + marker arah ke teman + menarik musuh |
| `V` | Toggle First-Person / Third-Person | Bawaan template (default gameplay: First-Person) |
| `T` / `Enter` | Text Chat (LAN) | Bawaan template |
| `Esc` | Pause Menu | Melepas cursor mouse |

---

## 4. Spesifikasi Detail 4 Mekanik Signature

### 4.1. Shared Physics Flashlight (`LMB` / `RMB` / `E`)
- **Single Instance Rule:** Hanya ada 1 node `Flashlight` di seluruh level.
- **2 State Utama:**
  - `HELD (holder_peer_id > 0)`: Collision nonaktif (`freeze = true`), posisi mengikuti `HandPivot` kamera pemegang (disinkronkan agar pemain lain melihat sinar senter bergerak realistis).
  - `WORLD (holder_peer_id == 0)`: `RigidBody3D` aktif (`freeze = false`), menerima impulse lemparan ke arah hadap kamera (`throw_force ~ 8.0–10.0`), memantul secara fisik, dan **jika sedang menyala, `SpotLight3D` tetap menyala di lantai** mengikuti rotasi fisik senter.
- **Safety Failsafe:** Jika pemegang senter disconnect atau pingsan, server otomatis menjatuhkan senter di posisi terakhir pemain (dengan sedikit offset ke atas agar tidak tembus lantai).

### 4.2. Slap-to-Fix Battery (`R`) & Charging Dock
- **Parameter Baterai:**
  - Kapasitas: `0.0` – `100.0` (mulai `100.0`).
  - Laju kuras saat menyala: `~1.8% – 2.2% per detik` (~45–55 detik nyala nonstop).
  - **Kondisi Flicker (Berkedip):** Aktif jika `battery <= 25.0` **ATAU** jika senter baru saja terlempar dengan benturan keras (`impact_speed > threshold`, memicu status `glitched = true`).
- **Aksi Slap-to-Fix (`R`):**
  - Cooldown: `2.5 detik`.
  - Efek: Memainkan SFX *PLAK!* yang konyol + hentakan kamera/viewmodel, menghilangkan status `glitched`, menstabilkan cahaya selama `6 detik`, dan memberi sedikit lonjakan darurat `+5%` baterai jika baterai di bawah 15% (maksimal agar tidak bisa di-spam jadi baterai tak terbatas).
- **Charging Dock (di Safe Elevator):**
  - Berinteraksi (`E`) atau meletakkan senter di area Charging Dock mengisi baterai `+25% per detik` dengan suara dengung listrik + indikator LED hijau.

### 4.3. Dual-Tier Loot & Deposit System
Pemain hanya bisa membawa **1 item loot** pada satu waktu (selain senter, atau senter + 1 Light Loot; saat membawa Heavy Loot di kedua tangan, senter otomatis diletakkan/diserahkan ke teman—opsional untuk Solo: Solo tetap boleh bawa senter + Heavy Loot agar tidak frustrasi!).
> **Aturan Khusus Solo vs. LAN untuk Heavy Loot:**
> - **Solo Mode:** Pemain tetap bisa memegang senter sambil membawa Heavy Loot (hanya melambat `0.7x` & langkah berisik).
> - **LAN Mode:** Opsi default sama (bisa pegang senter + Heavy Loot) agar sederhana dan tidak bikin bingung, atau bisa dibuat toggle di config. Utamakan **KISS** dulu di `v0.5`.

| Tier | Nilai Skor | Speed Multiplier | Radius Suara Langkah | Contoh Prop |
|------|-----------|------------------|----------------------|-------------|
| **Light Loot** | `+100` | `1.0x` | `4.0m` (normal) | Sekring Industri, Hard Drive Lama, Gulungan Tembaga, Radio Rusak |
| **Heavy Loot** | `+500` | `0.7x` (no sprint) | `14.0m` (keras & menarik musuh) | Aki Mobil Besar, Server Blade Emas, Tabung Kimia, Brankas Mini |

- **Deposit:** Bawa loot ke **Loot Deposit Box** di Safe Elevator dan tekan `E` (atau lempar masuk zona area deposit). Skor tim bertambah, SFX *ka-ching!* berbunyi, dan item hilang/terhitung ke statistik individu pemain.

### 4.4. Panic Ping (`Q`)
- **Cooldown:** `4.0 detik`.
- **Efek ke Tim:** Memainkan SFX panik komedi (teriakan lucu / klakson panik) + memunculkan marker 2D di layar rekan (ikon tanda seru + jarak meter + panah tepi layar jika di luar pandangan) selama `5.0 detik`.
- **Efek ke Musuh:** Memancarkan `NoiseEvent(position, radius=22.0, priority=HIGH)` yang langsung menarik *The Shy Stalker* ke lokasi pemain.

---

## 5. Spesifikasi Musuh — *The Shy Stalker*
Entitas gelap tinggi kurus yang membenci cahaya langsung.

### Finite State Machine (Server-Authoritative)
1. **`PATROL`:**
   - Berjalan santai (`speed = 2.8 m/s`) antar waypoint di 4 area non-Elevator menggunakan `NavigationAgent3D`.
   - Tidak boleh masuk ke dalam zona aman **Safe Elevator**.
2. **`INVESTIGATE_NOISE`:**
   - Dipicu oleh `NoiseEvent` (prioritas: Panic Ping `22m` > Heavy Footsteps `14m` > Benturan Lemparan Senter `12m`).
   - Bergerak cepat (`speed = 4.2 m/s`) menuju posisi suara terakhir, melihat sekitar selama `2.5 detik`, lalu kembali ke `PATROL` jika tidak menemukan pemain.
3. **`CHASE`:**
   - Dipicu jika pemain berada di luar Safe Elevator dalam jarak deteksi (`~10m` di kegelapan dengan LOS bersih, atau `~16m` jika senter menyala tapi tidak mengarah langsung ke wajah musuh).
   - Mengejar pemain terdekat (`speed = 5.0 m/s`, sedikit di bawah sprint player agar masih bisa dilooping/dikecoh).
4. **`STUNNED_SHY` -> `RETREAT` (Counterplay Senter):**
   - Jika senter menyala (`is_on == true`), jarak musuh `<= 14m`, berada di dalam sudut kerucut `SpotLight3D`, dan `RayCast3D` tidak terhalang dinding selama `>= 0.25 detik`:
   - Musuh masuk `STUNNED_SHY` (`0.6 detik`: membeku, animasi/pose menutup wajah, SFX pekikan kaget), lalu otomatis masuk `RETREAT` selama **`3.0 detik`** (lari menjauh dari sumber cahaya dengan kecepatan `6.5 m/s` ke waypoint terjauh).
5. **Serangan (Contact Hitbox):**
   - Menyentuh pemain di luar Safe Elevator:
     - **Solo Mode:** Langsung memicu **Game Over** (+ jumpscare singkat 0.8 detik).
     - **LAN Mode:** Pemain masuk status `DOWNED` (jatuh, layar redup, tidak bisa bergerak; rekan bisa revive dengan menahan `E` selama `3 detik`). Jika semua pemain `DOWNED`, ronde berakhir **Game Over**.

---

## 6. Desain Level (1 Map Kompak, 5 Area)
Ukuran total fasilitas sekitar **`36m x 36m`** dengan tinggi plafon `3.5m`—cukup ringkas agar navigasi cepat, mudah di-bake `NavigationRegion3D`, dan intensitas horor tinggi.

```text
                [ 3. STORAGE ROOM ]
                        |
[ 4. SERVER ROOM ] -- [ 2. CENTRAL HALLWAY ] -- [ 5. OFFICE / CAFETERIA ]
                        |
               [ 1. SAFE ELEVATOR ] (Terang & Aman)
```

1. **Safe Elevator (Zona Aman & Terang):**
   - Lampu `OmniLight3D` hangat (tanpa bayangan dinamis demi performa UHD 620).
   - Berisi: Spawn pemain, **Charging Dock**, **Loot Deposit Box**, **Extract Button**, dan monitor/papan skor kuota.
   - Musuh terblokir di ambang pintu elevator (tidak ada navmesh di dalam elevator / area repel).
2. **Central Hallway:**
   - Lorong silang utama dengan 1 lampu darurat merah/kuning redup yang berkedip pelan. Menghubungkan semua ruangan dengan 2 jalur melingkar kecil (looping corridor) agar pemain tidak mudah terpojok mati.
3. **Storage Room:**
   - Rak-rak gudang membentuk lorong sempit. Banyak sudut buta; spawn campuran Light Loot & 1 Heavy Loot.
4. **Server Room:**
   - Ruangan gelap dengan suara dengung server yang sedikit menyamarkan langkah musuh. Titik utama spawn **Heavy Loot** (`+500`).
5. **Office / Cafeteria:**
   - Ruangan lebih luas dengan meja/kubikel rendah yang bisa dipakai untuk *looping* musuh sambil menyenter. Spawn Light Loot & baterai/item tambahan.

---

## 7. Alur UI / UX & HUD

### Layar Menu
- **Main Menu:** Judul *One Flashlight*, latar 3D lorong gelap berkedip, dan 4 tombol jelas:
  - **`Play`** -> Membuka sub-panel: `Solo Mode`, `Host LAN`, `Join LAN` (input IP + daftar server LAN otomatis di `v1.1`).
  - **`Tutorial`** -> Panel ringkas berisi ilustrasi/daftar kontrol (`LMB`, `RMB`, `R`, `E`, `Q`) + 3 aturan inti (1 Senter, Usir Musuh dengan Cahaya, Penuhi Kuota & Extract).
  - **`Options`** -> Volume Master / BGM / SFX, Sensitivitas Mouse, Fullscreen Toggle.
  - **`Exit`** -> Keluar aplikasi dengan bersih.
- **Pause Menu (`Esc`):** `Resume`, `Tutorial`, `Options`, `Back to Main Menu`, `Exit`.

### In-Game HUD (Minimalis & Bersih)
- **Kiri Atas:** Skor Kuota (`Score: 400 / 1000`), Status Extract (`QUOTA MET — RETURN TO ELEVATOR!` saat terpenuhi), dan Timer Ronde.
- **Kiri Bawah:** Ikon Senter + Bar Baterai (`0–100%`) + Peringatan merah `FLICKERING! PRESS [R] TO SLAP!` saat bermasalah.
- **Tengah:** Crosshair titik kecil + prompt interaksi dinamis (`[E] Ambil Senter`, `[E] Angkut Heavy Loot (+500)`, `[E] Setor Loot`, `[E] Extract`).
- **Tepi Layar:** Indikator arah **Panic Ping** teman + nama/jarak.
- **Kanan Bawah:** Pengingat tombol ringkas (`LMB: Light | RMB: Throw | R: Slap | Q: Ping`).

### End-of-Round Screen & Funny Titles
Menampilkan hasil ronde (`SHIFT COMPLETE!` / `SHIFT TERMINATED`), total skor, waktu, dan gelar kocak per pemain:
- **Si Paling Pelit Senter:** `flashlight_hold_time` tertinggi.
- **Kuli Panggul Terbaik:** `total_loot_deposited` tertinggi (prioritas Heavy Loot).
- **Langganan Pingsan:** `times_downed` terbanyak.
- **Tukang Teriak:** `panic_pings_used` terbanyak.
- *(Solo Mode fallback)*: Menampilkan gelar berdasarkan gaya main pemain di ronde tersebut (misal *Kuli Panggul Solo* jika cepat menang, *Tukang Tampar Senter* jika sering tekan `R`).

---

## 8. Daftar Aset Audio (Cue Sheet)
- **BGM (Looping `.ogg`):**
  1. `bgm_menu`: Atmosfer horor-komedi santai tapi misterius.
  2. `bgm_facility_ambient`: Dengung fasilitas gelap + ketegangan halus.
  3. `bgm_chase_tension`: Layer ritmis menegangkan saat dikejar musuh (opsional crossfade).
- **SFX (`.wav` / `.ogg`):**
  - Senter: `sfx_flashlight_click`, `sfx_flashlight_throw_hit`, `sfx_flashlight_flicker_buzz`, `sfx_flashlight_slap` (*PLAK!*), `sfx_charging_hum`.
  - Player & Loot: `sfx_footstep_normal`, `sfx_footstep_heavy`, `sfx_loot_pickup`, `sfx_loot_deposit_kaching`, `sfx_panic_ping` (2–3 variasi komedi).
  - Musuh: `sfx_stalker_idle_breath`, `sfx_stalker_alert`, `sfx_stalker_shy_screech`, `sfx_stalker_jumpscare`.
  - Elevator & UI: `sfx_elevator_ding`, `sfx_elevator_door`, `sfx_ui_hover`, `sfx_ui_click`, `sfx_victory_jingle`, `sfx_gameover_trombone`.
