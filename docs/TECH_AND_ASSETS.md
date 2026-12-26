# Tech Stack, Performance & Cloud Asset Pipeline — One Flashlight

## 1. Spesifikasi Lingkungan & Target Performa
- **Mesin Pengembangan:** CachyOS Linux, ThinkPad T480 (Intel Core i7-8650U, **Intel UHD Graphics 620**, RAM 7.49 GiB, storage terbatas).
- **Engine:** Godot `4.8.stable` (GDScript) + `hi-godot/godot-ai` MCP terhubung ke VS Code / Antigravity.
- **Renderer Wajib:** `gl_compatibility` (OpenGL 3 / Compatibility).
- **Budget Rendering (Agar 30–60 FPS Stabil di UHD 620 & PC Dosen):**
  - **Shadow-casting Lights:** Maksimal **1 lampu real-time shadow** aktif sekaligus, yaitu `SpotLight3D` milik Senter!
  - **Lampu Lingkungan:** Lampu Safe Elevator & lampu lorong berkedip menggunakan `OmniLight3D` dengan `shadow_enabled = false` + jarak `omni_range` ketat.
  - **Environment:** `WorldEnvironment` gelap (`ambient_light_energy <= 0.08`), `fog_enabled = true` (Exponential/Depth fog sederhana, **bukan** Volumetric Fog), matikan SSR, SSAO, SDFGI, dan MSAA berat.
  - **Budget Aset 3D:** Low-poly bergaya PSX/retro (`< 5.000` tris untuk prop/loot, `< 10.000` tris untuk karakter/musuh), tekstur `512x512` atau maksimal `1024x1024`.

---

## 2. Inventaris Base Template (`devmoreir4/godot-3d-multiplayer-template`)
- **Repo:** `https://github.com/devmoreir4/godot-3d-multiplayer-template` (MIT)
- **Komponen yang Dipakai Ulang:**
  - Infrastruktur koneksi `ENetMultiplayerPeer` (Host / Join / Peer spawn & despawn).
  - Controller karakter 3D dasar + sinkronisasi transform & animasi.
  - Mekanisme dasar item dunia (`ItemMultiplayerSpawner`, pickup/drop) sebagai referensi untuk *Flashlight* dan *Loot*.
  - `MultiplayerChatUI` & kerangka `PauseMenuUI` / `MainMenuUI`.
- **Komponen yang Diganti / Dirombak:**
  - `Arena` terang -> diganti map 5 area gelap (*Safe Elevator*, *Central Hallway*, *Storage*, *Server Room*, *Office/Cafeteria*) + `NavigationRegion3D`.
  - Topi/item kosmetik bawaan -> diganti 1 *Shared Flashlight* + *Light/Heavy Loot* + *Loot Deposit Box* + *Charging Dock*.
  - Penambahan **Solo Mode** satu klik di Main Menu (menjalankan server lokal otomatis di background tanpa layar input IP).

---

## 3. Addon Open-Source Terverifikasi (MIT / CC0)

| Kebutuhan | Repository / Sumber | Target Milestone | Catatan Integrasi |
|-----------|---------------------|------------------|-------------------|
| **PSX Horror Shaders** | `https://github.com/RSASIKIRAN/psx-horror-3d-shaders-essentials` | `v1.0` | 5 shader kompatibel WebGL2 / `gl_compatibility` (Vertex Snap, Affine+Fog, Ordered Dither, VHS Tracking). Ringan di UHD 620. |
| **Audio Manager** | `https://github.com/nathanhoad/godot_sound_manager` | `v1.0` | Pooled SFX & BGM crossfade untuk Godot 4.6+. |
| **320 CC0 SFX Pack** | `wyzowl/sfx-kit` (CC0) | `v1.0` | Sumber cepat SFX klik, langkah, tombol UI, benturan. |
| **LAN Auto-Discovery** | `https://github.com/Nightscratch/Godot4-LAN-Servers-Discovery` | `v1.1` | Scan otomatis room LAN via UDP broadcast (tanpa ketik IP manual). |
| **3D Proximity VoIP** *(Stretch)* | `https://github.com/thegatesbrowser/godot-multiplayer` (`two-voip-godot-4`) | `v1.2` | Opsional hanya jika `v1.1` sudah 100% stabil. |

---

## 4. Pipeline Aset 3D & Audio (Cloud GPU Offload — Zero Local GPU Load)
Karena ThinkPad T480 tidak memiliki discrete GPU, seluruh generasi aset AI berat di-offload ke cloud. **Kaggle CLI** dan **Google Colab CLI** sudah terhubung di mesin lokal.

### Jalur A — Aset Low-Poly Gratis Siap Pakai (Paling Cepat untuk `v1.0`)
- **Quaternius:** `https://quaternius.itch.io/` & `https://store.godotengine.org/publisher/quaternius/` (modular ruangan, prop gudang/kantor, karakter).
- **Kenney Starter Kits / Assets:** `https://github.com/stars/KenneyNL/lists/starter-kit-godot` (prop, ikon UI, SFX dasar).
- **Godot Shaders:** `https://godotshaders.com/` (efek tambahan kompatibel GLES3/Compatibility).

### Jalur B — Kaggle CLI (Sudah Terhubung — Gratis Dual T4 GPU 30 Jam/Minggu)
Gunakan Kaggle CLI untuk mendorong/menjalankan notebook dan mengunduh hasil output langsung ke folder proyek:
1. **Custom 3D Models (`.glb` PBR) via Hunyuan3D 2.1:**
   - Referensi notebook: `Gaurav-Kumar98/hunyuan3d-2.1-kaggle` (base: `https://github.com/Tencent-Hunyuan/Hunyuan3D-2`).
   - Target aset khusus yang paling berdampak visual:
     - Model *The Shy Stalker* (monster kurus tinggi bergaya horor-komedi).
     - Model *Industrial Flashlight* (senter berat retro).
     - 2–3 prop *Heavy Loot* ikonik (misal Brankas Mini / Server Blade Emas).
2. **Custom BGM / Music via ACE-Step 1.5:**
   - Referensi repo: `https://github.com/ACE-Music/ACE-Step-1.5`
   - Notebook Kaggle: `https://www.kaggle.com/code/pheakz/ace-step-kaggle-enhanced` (atau alternatif web tanpa GPU di `https://acemusic.ai/`).
3. **Konvensi Folder Lokal:**
   - Simpan hasil unduhan Kaggle/Colab ke `assets/generated/models/` dan `assets/generated/audio/`.
   - **Wajib cek ukuran & jumlah polygon** sebelum dimasukkan ke scene utama agar VRAM UHD 620 tetap lega.

### Jalur C — Google Colab CLI (Sudah Terhubung — Cadangan Cloud GPU & Batch Processing)
- Digunakan sebagai alternatif cloud GPU jika kuota/antrean Kaggle sedang penuh.
- Sangat cocok untuk script otomatis **headless Blender decimation & kompresi tekstur** (`blender --background --python decimate_glb.py`) agar file `.glb` hasil Hunyuan3D turun dari puluhan ribu polygon menjadi `< 5.000` tris yang ringan di Godot `gl_compatibility`.

### Jalur D — Google Labs (`https://labs.google/`)
- **Google Flow Music (Lyria):** Membuat BGM horor-komedi & ambient fasilitas dalam hitungan detik tanpa perlu GPU.
- **Google Flow:** Membuat concept art referensi (sebagai input *image-to-3D* ke Hunyuan3D di Kaggle/Colab), tekstur tileable dinding/lantai, serta visual cover presentasi.
- **Stitch:** Membuat referensi layout Main Menu / HUD sebelum dibangun di Godot `Control` nodes.

---

## 5. Checklist Export Windows `.exe` & QA (Target: 6–8 Januari 2027)
1. Install **Godot 4.8 Export Templates** (`Editor -> Manage Export Templates`).
2. Tambahkan preset **Windows Desktop (`x86_64`)** di `Project -> Export`.
3. Output ke `builds/windows/OneFlashlight.exe` (folder `builds/` sudah di-gitignore).
4. Pastikan opsi **Embed PCK** atau distribusi pasangan `OneFlashlight.exe` + `OneFlashlight.pck` dalam satu file `.zip` (`OneFlashlight_Windows_v1.x.zip`).
5. **Wajib Smoke Test di PC Windows Asli** sebelum 8 Januari 2027:
   - [ ] Bisa dibuka tanpa missing DLL / shader error.
   - [ ] Main Menu (`Play`, `Tutorial`, `Exit`), Pause, dan Options berfungsi normal.
   - [ ] Solo Mode bisa dimainkan dari spawn sampai Victory & Game Over.
   - [ ] LAN Host + Join berhasil di jaringan lokal (Windows Firewall prompt aman).
   - [ ] Backsound & SFX terdengar normal.
