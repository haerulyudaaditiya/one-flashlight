# AGENTS.md — One Flashlight (Godot 4.8)

Panduan operasional wajib untuk semua AI coding agent (Antigravity, subagent, dan MCP tools) yang bekerja di repository ini.

---

## 1. Konteks Proyek & Tujuan
- **Judul Game:** *One Flashlight*
- **Genre:** 3D First-Person Co-op Horror-Comedy (mendukung **Solo Mode** & **LAN Multiplayer 2–4 Player**).
- **Konteks Akademik:** Final Project mata kuliah **Lingkungan Virtual** (Semester 7). Meskipun tugas kelompok, seluruh implementasi teknis dikerjakan solo dengan alur kerja AI-agentic.
- **Deadline Keras:**
  - **8 Januari 2027:** Pengumpulan final build Windows (`.exe`) via BOC / Google Drive.
  - **11–12 Januari 2027:** Presentasi & demo live.
- **Engine & Bahasa:** Godot Engine `4.8.stable` (Arch Linux / CachyOS), **GDScript** (strictly typed).
- **Base Template:** `devmoreir4/godot-3d-multiplayer-template` (`ENetMultiplayerPeer`).

---

## 2. Lingkungan Pengembangan & Batasan Hardware
- **OS & Mesin:** CachyOS Linux (KDE Plasma Wayland), ThinkPad T480.
- **CPU / GPU / RAM:** Intel i7-8650U, **Intel UHD Graphics 620 (integrated GPU)**, RAM **7.49 GiB**, disk 76 GiB (~82% terpakai).
- **Tooling Aktif:**
  - Godot Editor terhubung ke Antigravity via **`hi-godot/godot-ai` MCP**.
  - Local project skills terpasang di `.agents/skills/` (dari `awesome-gamedev-agent-skills` + `godogen` `engine-guide` & `asset-gen`).
  - Cloud GPU offloading tersedia via **Kaggle CLI** (Dual T4) dan **Google Colab CLI** yang sudah terhubung di mesin lokal.

---

## 3. Aturan Teknis Tidak Bisa Ditawar (Non-Negotiable Guardrails)
1. **Renderer `Forward+ (Vulkan)` + Preset `Kualitas Grafis`:**
   - `project.godot` memakai `rendering/renderer/rendering_method="forward_plus"` (override user pada `v1.2` Fase 2 untuk kualitas horor maksimal: `VolumetricFog`, `SSAO`, `SSR`, `Decal`, dan multi-shadow swinging lights).
   - `Options` menyediakan preset `Kualitas Grafis`: `Tinggi` (default), `Sedang`, dan `Rendah` (fallback ringan tanpa VolumetricFog/SSAO/SSR untuk PC spesifikasi rendah).
2. **Solo + LAN Parity:**
   - Setiap fitur (senter, baterai, loot, musuh, deposit, skor, extract, win/lose) **wajib bekerja mulus di Solo Mode** (1 instance, host lokal tanpa butuh player ke-2) **sekaligus di LAN Multiplayer (2–4 player)**.
   - Solo Mode sangat krusial karena dosen kemungkinan besar menilai game di 1 PC saja.
3. **Server-Authoritative State:**
   - Host/Server (`multiplayer.is_server()`) adalah satu-satunya sumber kebenaran (*single source of truth*) untuk:
     - Kepemilikan senter (`holder_peer_id`), status nyala/mati, baterai, dan transisi Held <-> Dropped (`RigidBody3D`).
     - Spawn, pickup, drop, dan deposit loot serta total skor kuota.
     - State machine & navigasi musuh (*The Shy Stalker*).
     - Status ronde (Lobby, Playing, Victory, Game Over) dan tracking statistik Funny Titles.
   - Klien hanya mengirim *intent/request* via `@rpc("any_peer", "call_local", "reliable")` dan menerima state terotorisasi.
4. **KISS / YAGNI & Graybox-First:**
   - Ikuti milestone bertahap di `PRD.md`. Pada **`v0.5`**, gunakan CSG / primitive mesh saja sampai core loop 100% playable dan bebas bug di Solo + LAN.
   - Jangan bangun sistem kompleks yang tidak diminta (tidak ada inventory grid RPG, tidak ada crafting, tidak ada procedural dungeon).
5. **Keamanan Scene `.tscn` & Modularitas:**
   - **DILARANG** mengedit file `.tscn` yang sama secara paralel.
   - Pisahkan entitas ke scene modular sendiri (`flashlight.tscn`, `loot_item.tscn`, `shy_stalker.tscn`, `safe_elevator.tscn`, dll.) agar konflik dan korupsi `.tscn` minimal.
6. **Godot-Only & GDScript Best Practices:**
   - Gunakan static typing penuh (`var battery: float = 100.0`, `func pickup(peer_id: int) -> void:`).
   - Gunakan signal untuk decoupling UI <-> Gameplay.
   - **DILARANG** mencampur pola Unity, Unreal, React, atau Web UI ke dalam proyek Godot ini.
7. **Verifikasi via `godot-ai` MCP:**
   - Selalu inspeksi scene tree & script aktual lewat MCP sebelum mengubah struktur node.
   - Setelah setiap slice selesai, jalankan/cek output error Godot untuk memastikan tidak ada parse error, null reference, atau multiplayer sync warning.
8. **Zero Local Heavy AI Inference:**
   - Jangan pernah menjalankan model generasi 3D/audio lokal di ThinkPad T480. Gunakan aset gratis (Quaternius/Kenney) atau offload ke **Kaggle CLI** / **Google Colab CLI** / **Google Labs** (lihat `docs/TECH_AND_ASSETS.md`).
9. **Disiplin Git:**
   - Commit kecil dan atomik per slice dengan pesan yang jelas (`feat(v0.5): ...`, `fix(net): ...`).
   - Jangan pernah commit `.godot/`, `.agents/`, `addons/godot_ai/`, `.mcp.json`, `skills-lock.json`, atau folder `builds/`.
10. **Pelihara Living Docs:**
    - Setelah inspeksi awal, buat dan selalu perbarui `docs/ARCHITECTURE.md` dan `docs/TASKS.md` setiap kali slice selesai.

---

## 4. Prioritas Bacaan & Skills
Sebelum menulis kode atau mengedit scene, agen **wajib** membaca:
1. `PRD.md` — Checklist rubrik wajib, deadline, dan target milestone.
2. `docs/GAME_DESIGN.md` — Spesifikasi detail 4 mekanik signature, AI musuh, map 5 area, UI/HUD, dan Funny Titles.
3. `docs/TECH_AND_ASSETS.md` — Stack addon, performa UHD 620, dan pipeline aset via Kaggle CLI / Colab CLI / Google Labs.

Saat bekerja di domain spesifik, prioritaskan skill lokal di `.agents/skills/`:
- `engine-guide`, `godot-3d-essentials`, `godot-gdscript`, `godot-nodes-scenes`, `godot-signals-groups`
- `godot-multiplayer`, `godot-physics`, `godot-ui-control`, `godot-audio`, `godot-shaders`, `godot-export`
- `asset-gen` (hanya untuk spesifikasi/pipeline aset, bukan inferensi lokal berat)

---

## 5. Protokol Kerja Per Slice
1. **Inspect:** Cek kondisi scene/script terkait melalui `godot-ai` MCP dan `docs/ARCHITECTURE.md`.
2. **Propose:** Jelaskan rencana perubahan singkat (file mana yang dibuat/diedit) sebelum eksekusi besar.
3. **Implement:** Tulis kode GDScript modular + update scene secara atomik.
4. **Verify:** Uji di Solo Mode dan (untuk fitur jaringan) 2 instance lokal (Host + Join `127.0.0.1`), pastikan console bersih dari error.
5. **Update Docs:** Centang progress di `docs/TASKS.md` dan perbarui `docs/ARCHITECTURE.md` bila ada perubahan node/autoload/RPC.
