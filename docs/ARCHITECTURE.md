# ARCHITECTURE — One Flashlight (Godot 4.8)

Living document yang memetakan kondisi aktual template (`devmoreir4/godot-3d-multiplayer-template`) terhadap arsitektur target *One Flashlight*.

---

## 1. Ringkasan Arsitektur & Prinsip Inti
- **Engine & Bahasa:** Godot `4.8.stable`, GDScript dengan static typing penuh.
- **Renderer Aktif:** `Forward+ (Vulkan)` dengan preset `Kualitas Grafis`: `Tinggi` (default), `Sedang`, dan `Rendah` (override user `v1.2` Fase 2 untuk kualitas horor maksimal).
- **Solo + LAN Parity:**
  - **Solo Mode:** Menjalankan host lokal `ENetMultiplayerPeer` 1-klik (`multiplayer.is_server() == true`) tanpa layar input IP.
  - **LAN Multiplayer:** 2–4 pemain via `ENetMultiplayerPeer` (port `7777`).
- **Server-Authoritative State:** Host/Server (`peer_id = 1`) menjadi satu-satunya sumber kebenaran untuk kepemilikan & status senter, spawn/pickup/deposit loot, skor kuota, FSM & navigasi *The Shy Stalker*, serta status ronde. Klien mengirim intent melalui `@rpc("any_peer", "call_local", "reliable")` dan menerima state terotorisasi.
- **Scene Modular:** Setiap entitas dipisah ke file `.tscn` sendiri (`facility_map.tscn`, `flashlight.tscn`, `loot_item.tscn`, `shy_stalker.tscn`, `game_hud.tscn`, `end_round_ui.tscn`) untuk menghindari konflik dan korupsi `.tscn`.

---

## 2. Audit `project.godot` & Template Saat Ini vs Target

| Item | Status Saat Ini | Target (`v0.5 Slice 1` / `Slice 2`) |
|------|-----------------|-------------------------------------|
| `rendering/renderer/rendering_method` | `"forward_plus"` (**Aktif `v1.2` Fase 2**) | Preset `Kualitas Grafis`: `Tinggi` (default) / `Sedang` / `Rendah` |
| `application/config/features` | `PackedStringArray("4.8", "Forward Plus")` | Sesuai renderer `Forward+ (Vulkan)` |
| `application/config/name` | `"3D Multiplayer Template"` | Ubah ke `"One Flashlight"` (+ perbarui `config/description`) |
| `rendering/anti_aliasing/quality/msaa_3d` | `2` (4x MSAA) | Ubah ke `0` (matikan demi budget Intel UHD 620) |
| `3d_physics` Layer Names | Baru `layer_1="player"`, `layer_2="world"` (item template sudah pakai layer 3 / bit `4` tanpa nama) | Definisikan eksplisit: 1:`player`, 2:`world`, 3:`interactable`, 4:`enemy`, 5:`safe_zone` |
| `InputMap` | Ada `move_left/right/forward/backward` (WASD), `jump`, `shift`, `pause`, `toggle_chat` (`T`), `pickup` (`E`), `attack` (`LMB`), `toggle_camera` (`V`), `inventory` (`I`) | Tambah `throw_flashlight` (`RMB`), `slap_flashlight` (`R`), `panic_ping` (`Q`); petakan `interact` (`E`) dan `toggle_flashlight` (`LMB`) secara bersih; nonaktifkan `inventory` grid |
| `scenes/level/level.tscn` (Environment) | `WorldEnvironment` pakai `ProceduralSkyMaterial` terang + `ssao_enabled = true`; ada `DirectionalLight3D` (`shadow_enabled = true`) | Ganti ke lingkungan gelap (`ambient_light_energy <= 0.08`, fog ringan, `ssao_enabled = false`) dan hapus `DirectionalLight3D` (Slice 2) |
| `scripts/autoload/network.gd` | `SERVER_PORT = 8080`, `MAX_PLAYERS = 10`, belum ada `start_solo()` | Ubah ke `SERVER_PORT = 7777`, `MAX_PLAYERS = 4`, tambah `start_solo()`, dan ekspos signal disconnect untuk failsafe drop senter/loot |
| `scripts/player/spring_arm_offset.gd` | Default `is_first_person = false` (Third-Person); clamp `_pitch` sempit (`-PI/4.0` s.d. `PI/24.0`, hanya ~7.5° ke atas) | Default `is_first_person = true`; perluas clamp `_pitch` ke `[-1.35, 1.35]` rad (~±77°) |
| `scenes/level/player.tscn` & `player.gd` | `MultiplayerSynchronizer` belum menyinkronkan orientasi kamera/aim (`SpringArmOffset`/`SpringArm3D`); masih ada double jump, `_add_starting_items()` (13 item kosmetik), `Attack1` freeze, dan pickup `InfrontArea3D` berjeda 1 detik (`Emote2`) | Sinkronkan yaw/pitch aim untuk arah sinar senter; lepas double jump, inventory/equip, `Attack1` freeze, dan delay `Emote2`; ganti ke `InteractionRayCast` 2.5m di `Camera3D` + `HandPivot` |

---

## 3. Pemetaan Komponen Template vs *One Flashlight*

| File / Folder Template | Keputusan | Keterangan |
|------------------------|-----------|------------|
| `scripts/autoload/network.gd` | **Modifikasi** | Pertahankan `ENetMultiplayerPeer` + sanitasi nickname/address. Tambah `start_solo()`, ubah port `7777`, max `4`, dan hook disconnect ke server failsafe. |
| `scripts/autoload/item_database.gd` | **Nonaktifkan / Lepas** | Out of scope: tidak ada database item RPG / kosmetik. |
| `scripts/inventory/*` (`inventory_slot.gd`, `item.gd`, `player_inventory.gd`) | **Nonaktifkan / Lepas** | Out of scope: diganti 1 slot `carried_loot` + 1 *Shared Flashlight*. |
| `scenes/ui/inventory_ui.tscn`, `inventory_slot_ui.tscn` + `scripts/ui/inventory_*.gd` | **Nonaktifkan / Lepas** | Lepas dari `level.tscn` agar tidak ada grid inventory atau tombol `I`. |
| `scenes/level/level.tscn` + `scripts/level/level.gd` | **Modifikasi Besar** | Pakai ulang `PlayersContainer`, `ItemContainer`, `ItemMultiplayerSpawner`, manajemen mouse mode & UI. Ganti `Arena` -> `FacilityMap`; hapus `DirectionalLight3D`, `InventoryUI`, debug `F1`/`F2`; tambah `RoundManager`, `EnemyContainer`, `GameHUD`, `EndRoundUI`. |
| `scenes/level/arena.tscn` | **Dihapus (Slice 6)** | Digantikan sepenuhnya oleh `scenes/level/facility_map.tscn` (5 area graybox 36m×36m + `NavigationRegion3D` + Safe Elevator). |
| `scenes/level/player.tscn` + `scripts/player/player.gd` | **Modifikasi Besar** | Pakai ulang `CharacterBody3D`, `GodotRobot3D`, skin warna, animasi, `Nickname`, `FirstPersonHUD`, `MultiplayerSynchronizer`. Hapus inventory/equip/double-jump/attack-freeze. Tambah `InteractionRayCast` (2.5m di `Camera3D`), `HandPivot` (senter), `carried_loot`, heavy speed `0.7x` / no sprint, state `is_downed`, dan sync aim. |
| `scripts/player/spring_arm_offset.gd` | **Modifikasi** | Default `is_first_person = true`, clamp pitch `[-1.35, 1.35]`, sensitivitas mouse configurable. |
| `scripts/player/3d_godot_robot.gd` | **Pakai Ulang** | Dipakai ulang untuk state animasi `Idle`, `Run`, `Sprint`, `Jump`, `Fall`. |
| `scripts/items/item_rigid_body_3d.gd` + `scenes/items/{backpacks,hats,misc,weapons}/*` + `assets/items/*` | **Dihapus (Audit `v0.5`)** | Hemat ~7.9 MB ukuran export + lepas 10 node kosmetik tersembunyi di `player.tscn`; digantikan `shared_flashlight.tscn` & `loot_item.tscn`. |
| `scenes/ui/main_menu_ui.tscn` + `scripts/ui/main_menu_ui.gd` | **Modifikasi** | Judul `One Flashlight`, tambah tombol `Play Solo` (1-klik). Pertahankan `Host LAN`, `Join LAN`, `Quit`. Tambah `Tutorial` & `Options` pada `v1.0`. |
| `scenes/ui/pause_menu_ui.tscn` + `scripts/ui/pause_menu_ui.gd` | **Pakai Ulang + Tambah** | Dipakai ulang (`Resume`, `Main Menu`, `Exit`). Tambah `Tutorial` & `Options` di `v1.0`. |
| `scenes/ui/multiplayer_chat_ui.tscn` + `scripts/ui/multiplayer_chat_ui.gd` | **Pakai Ulang** | Chat LAN (`T`). |
| `scenes/ui/player_list_ui.tscn` + `scripts/ui/player_list_ui.gd` | **Pakai Ulang** | Daftar pemain (`Tab`). |

### File Baru yang Akan Ditambahkan (`v0.5`)
- `scenes/level/facility_map.tscn` — Map graybox 5 area (36m×36m, plafon 3.5m) + `NavigationRegion3D`.
- `scripts/level/round_manager.gd` — Orchestrator ronde, kuota skor, spawn loot (`>= 1.6x` kuota), Noise Event Bus (`noise_emitted`), statistik individu, Victory/Game Over.
- `scenes/items/shared_flashlight.tscn` + `scripts/items/shared_flashlight.gd` — 1 senter fisik (`HELD` <-> `WORLD`, `SpotLight3D` shadow-enabled + `FillLight`, baterai, `ChargingDock`, helper `is_point_in_beam()`).
- `scenes/items/loot_item.tscn` + `scripts/items/loot_item.gd` — Light (`+100`) & Heavy (`+500`) loot.
- `assets/shaders/one_flashlight_psx_post.gdshader` + `scenes/ui/psx_post_fx.tscn` (`layer = -1`) — Single-pass PSX Bayer ordered dither + subtle VHS/vignette (di bawah HUD/Menu, `mouse_filter = IGNORE`, terhubung ke `SettingsManager.psx_shader_changed`).
- `scripts/items/loot_model_factory.gd` — Factory static cached-material untuk 8 model low-poly multi-part unik (`LootItem/ModelRoot` + `Player` `CarryPivot`/`WorldCarryPivot`).
- `scripts/level/facility_visuals.gd` — Tekstur prosedural `128×128` industrial bergaya retro-PSX (`TEXTURE_FILTER_NEAREST_WITH_MIPMAPS`), animasi kedip lampu darurat & LED server, plus prop environmental storytelling 5 area (`EnvironmentalProps/ModelRoot`, `cast_shadow = OFF`, NavMesh-safe).
- `default_bus_layout.tres` + `scripts/autoload/settings_manager.gd` — 3 bus audio (`Master`, `BGM`, `SFX`) & autoload persistensi `user://settings.cfg` (volume, `mouse_sensitivity`, `psx_shader_enabled`, `fullscreen`).
- `scripts/autoload/audio_manager.gd` + `assets/audio/{bgm,sfx}/*.wav` — Autoload audio (2-deck BGM crossfade, pool 6× 2D UI SFX, pool 12× 3D Spatial SFX) dengan 3 BGM loop + 17 SFX yang siap diganti 1-to-1.
- `scripts/level/menu_camera.gd` (`MenuCamera3D`) — Kamera 3D live berayun pelan di lorong gelap saat `MainMenuUI` aktif (otomatis nonaktif saat bermain).
- `assets/themes/industrial_ui_theme.tres` + `scenes/ui/tutorial_modal.tscn` + `scenes/ui/options_modal.tscn` — Tema retro-industrial bersama (focus ring jelas untuk navigasi keyboard) & modal reusable untuk `MainMenuUI` dan `PauseMenuUI`.
- `scenes/enemies/shy_stalker.tscn` + `scripts/enemies/shy_stalker.gd` — AI *The Shy Stalker* (`CharacterBody3D`, `NavigationAgent3D`, `HitboxArea3D`, `MultiplayerSynchronizer`, FSM 5 state).
- `scenes/ui/game_hud.tscn` + `scripts/ui/game_hud.gd` — HUD skor kuota, timer, status carry, `QuotaBanner`, `DamageFlash`, prompt `[E]` (termasuk revive), baterai, dan `EndRoundOverlay` (Victory/Game Over + `Play Again` / `Main Menu`).
- `scenes/ui/end_round_ui.tscn` + `scripts/ui/end_round_ui.gd` — Layar Victory / Game Over + Retry / Main Menu.

---

## 4. Target Scene Tree (`res://scenes/level/level.tscn`)

```text
Level (Node3D) [level.gd] — origin (0, 0, 0)
├── RoundManager (Node) [round_manager.gd] (Slice 4)
├── ItemMultiplayerSpawner (MultiplayerSpawner) -> spawn_path: ../Environment/ItemContainer
├── EnemyMultiplayerSpawner (MultiplayerSpawner) -> spawn_path: ../Environment/EnemyContainer
├── Environment (Node3D) — origin (0, 0, 0)
│   ├── FacilityMap (instance: facility_map.tscn — 36m×36m, plafon 3.8m)
│   │   ├── Geometry (CSGCombiner3D, layer 2: world)
│   │   │   ├── Floors / Ceilings / OuterWalls / InteriorWalls (termasuk CentralIsland)
│   │   │   └── Signage (Node3D — Label3D papan nama pintu)
│   │   ├── PropPlaceholders (Node3D — StaticBody3D mudah swap .glb di v1.0)
│   │   │   ├── StorageProps (4 rak gudang)
│   │   │   ├── ServerProps (4 rak server)
│   │   │   └── OfficeProps (4 meja/kubikel rendah)
│   │   ├── Lighting (Node3D — 3 OmniLight3D, semua shadow_enabled = false)
│   │   ├── Zones (Node3D)
│   │   │   └── SafeZone (Area3D, layer 5: safe_zone, mask 9: player+enemy)
│   │   ├── Markers (Node3D)
│   │   │   ├── PlayerSpawnPoints (4 Marker3D di dalam Safe Elevator, hadap -Z)
│   │   │   ├── LootSpawnPoints (12 Marker3D: 7 Light + 5 Heavy)
│   │   │   ├── EnemyPatrolWaypoints (10 Marker3D di 4 area non-Elevator)
│   │   │   └── Interactables (LootDepositBox, ChargingDock, ExtractButton — layer 3)
│   │   └── NavigationRegion3D (176 polys / 160 verts, eksklusikan Elevator)
│   │       └── NavBakeSource (MeshInstance3D layers=0, cast_shadow=0)
│   ├── WorldEnvironment (background gelap, ambient 0.06, fog 0.045, SSAO off)
│   ├── ItemContainer (Node3D — Flashlight & LootItem)
│   └── EnemyContainer (Node3D — ShyStalker)
├── PlayersContainer (Node3D, group: Players) — origin (0, 0, 0)
├── GameHUD (Control) [game_hud.gd] (Slice 4)
├── MainMenuUI (Control) [main_menu_ui.gd]
├── PauseMenuUI (Control) [pause_menu_ui.gd]
├── EndRoundUI (Control) [end_round_ui.gd] (Slice 4)
├── MultiplayerChatUI (Control) [multiplayer_chat_ui.gd]
└── PlayerListUI (Control) [player_list_ui.gd]
```

---

## 5. Arsitektur Multiplayer, Otoritas & Kontrak RPC

| Entitas | Otoritas | Sinkronisasi Utama | Request Klien -> Server (`@rpc("any_peer", "call_local", "reliable")`) |
|---------|----------|--------------------|-------------------------------------------------------------------------|
| `Player` | Peer pemilik (`peer_id`) untuk input/gerak; Server untuk status `is_downed` & `carried_loot` | `MultiplayerSynchronizer`: `position`, `GodotRobot3D:rotation`, aim yaw/pitch, `Nickname:text` | `request_interact()`, `request_revive()`, `request_panic_ping()` (`v1.1`) |
| `SharedFlashlight` | Server (`peer_id = 1`) | `MultiplayerSynchronizer`: `holder_peer_id`, `is_on`, `battery`, `is_charging`, `synced_position`, `synced_rotation` | `request_pickup()`, `request_toggle()`, `request_throw(origin, dir)`, `request_set_charging(active)`, `request_slap_flashlight()` (`v1.1`) |
| `LootItem` | Server (`peer_id = 1`) | `ItemMultiplayerSpawner` + `MultiplayerSynchronizer`: `tier`, `loot_name`, `score_value`, `carrier_peer_id`, `synced_position`, `synced_rotation` | `request_pickup()` |
| `ShyStalker` | Server (`peer_id = 1`) | `EnemyMultiplayerSpawner` + `MultiplayerSynchronizer`: `synced_position`, `synced_rotation_y`, `current_state` | Tidak ada (murni AI server-authoritative) |
| `RoundManager` | Server (`peer_id = 1`) | Broadcast state ronde & `player_stats` via `@rpc("authority", "call_local", "reliable")` | `request_deposit_loot()`, `request_extract()`, `request_retry_round()`, `request_heavy_footstep_noise()`, `request_set_reviving(target_peer_id)` |

### Failsafe Disconnect, Downed & Sync Guards
- Jika `Network` memicu `peer_disconnected(peer_id)` atau pemain masuk status `DOWNED`, server otomatis:
  1. Menjatuhkan `Flashlight` (jika `holder_peer_id == peer_id`) ke posisi terakhir pemain + `Vector3.UP * 0.6` dengan state `WORLD`.
  2. Menjatuhkan `LootItem` yang sedang dibawa ke lantai dengan offset yang sama.
- **Spawn-sync guard:** `SharedFlashlight`, `LootItem`, dan `ShyStalker` hanya menginisialisasi `synced_position`/`synced_rotation` di `_ready()` pada sisi server; klien menerapkan nilai hasil replikasi `spawn = true` agar tidak menimpa posisi awal dengan `Vector3.ZERO`.
- **Physics-flush safety:** `ShyStalker._on_hitbox_body_entered()` memanggil `call_deferred("_try_attack_player")`, dan perubahan `collision_shape.disabled` / `ReviveArea.monitorable` memakai `set_deferred()`.
- **Late-join & authority RPC:** `RoundManager.register_player()` selalu mengirim `_sync_round_state` ke peer baru saat ronde `PLAYING`; `player.gd` memakai `@rpc("any_peer", "call_local", "reliable")` dengan cek `sender == 1` untuk RPC server→klien (`sync_animation_state`, `sync_carry_state`, `sync_downed_state`, `sync_revive_progress`, `teleport_to_spawn`).
- **Dedicated vs listen-server headless:** `Network.is_dedicated_headless()` membedakan server headless murni dari tes listen-server (`-- --host-player` / `-- --join`).

---

## 6. Physics Layers & Budget Rendering (`gl_compatibility`)

### Physics Layers (3D)
| Layer | Nama | Digunakan Oleh |
|-------|------|----------------|
| 1 | `player` | `Player` (`CharacterBody3D`), `SafeZoneArea` mask |
| 2 | `world` | Dinding, lantai, plafon, rak/meja `FacilityMap` (`StaticBody3D`) |
| 3 | `interactable` | `Flashlight`, `LootItem`, `LootDepositBox`, `ExtractButton`, `ChargingDock` |
| 4 | `enemy` | `ShyStalker` (`CharacterBody3D` & hitbox) |
| 5 | `safe_zone` | `SafeZoneArea` di dalam Safe Elevator |

### Budget Performa (Intel UHD Graphics 620)
- **Shadow-casting Lights:** Maksimal **1** lampu real-time shadow (`Flashlight/SpotLight3D`).
- **Lampu Lingkungan:** `OmniLight3D` di Safe Elevator & lorong wajib `shadow_enabled = false` dengan `omni_range` ketat.
- **Post-Processing / AA:** `msaa_3d = 0`, `ssao_enabled = false`, matikan SSR, SDFGI, dan Volumetric Fog.
- **Environment:** `tonemap_mode = ACES`, `tonemap_exposure = 1.32`, `glow_enabled = true` (bloom halus untuk LED/lampu darurat/lensa senter), `ambient_light_energy = 0.16`, fog eksponensial sederhana (`fog_density = 0.038`).
- **Tekstur PBR (`OVERHAUL STRIKE 1`):** 5 set 1K-JPG CC0 AmbientCG di `assets/textures/pbr/{concrete_walls,industrial_floor,rusty_metal,office_floor,ceiling_panel}` (`color`, `normal_gl`, `roughness`, + `ao`/`metallic`) pada `StandardMaterial3D` dengan `uv1_triplanar = true`, `uv1_world_triplanar = true`, `ao_on_uv2 = false` (CSG-safe), dan anisotropic mipmaps.
- **Tipografi & Post-FX:** `assets/fonts/Oswald-Bold.ttf` (`oswald_display.tres`) untuk judul/header/tombol utama + `ShareTechMono-Regular.ttf` (`share_tech_mono.tres`) sebagai `default_font` di `industrial_ui_theme.tres`. `one_flashlight_psx_post.gdshader` default tajam (film grain + subtle chromatic aberration + `terror_intensity` vignette; heavy dither/VHS opsional).
- **Volumetric Flashlight:** `SpotLight3D` (satu-satunya shadow caster + `light_projector` cookie `512x512`) + `HotspotLight` (`shadow_enabled = false`) + `BeamConeMesh` (`assets/shaders/flashlight_beam_volumetric.gdshader`) + `BeamDustParticles` (`CPUParticles3D`).
- **Horror Game Feel & Jumpscare:** `SpringArmCharacter` mengelola breathing sway, headbob (berat saat bawa Heavy Loot), strafe roll, FOV shift sprint/heavy, proximity micro-shake + trauma, serta `start_jumpscare()` (`0.85s` strobe + lock ke wajah `ShyStalker` dari `RoundManager.jumpscare_requested` pada Solo `GAME_OVER`).
- **Aset 3D (`OVERHAUL STRIKE 2`):** 19 model 1K glTF CC0 Poly Haven di `assets/models/polyhaven/<id>/` (10 prop ruangan, 8 loot, `vintage_flashlight`), dinormalisasi melalui `LootModelFactory.instantiate_normalized_gltf()` (cache `PackedScene`, auto-AABB scale, `cast_shadow = OFF` untuk prop). Avatar `Player` memakai override hazmat gelap charcoal/olive + visor helm amber emisif + strip bahu per peer LAN (`BoneAttachment3D`). Baseboard baja gelap membumikan `CentralIsland` & dinding lorong. Seluruh UI konsisten **Bahasa Indonesia** (`BatteryBar` abu-abu redup saat tidak memegang senter). Budget UHD 620 terukur `60.0 FPS` (`p50` & `p90`), `139` draw calls (`p50`, `last 227`), VRAM `228.7 MB` (`p50`, `max 346.4 MB`).
- **Ekspansi 7 Area & Narasi (`OVERHAUL STRIKE 2B`):** `scenes/level/facility_map.tscn` diperluas menjadi `52m × 52m` (`X ∈ [-26, +26]`, `Z ∈ [-34, +18]`) dengan **Area 6 (`LAB B-04`, `ContainmentPod` Subjek #09)** dan **Area 7 (`TEROWONGAN SERVIS`, `2.6m × 2.8m` koridor looping)**. Seluruh 4 lampu baru `shadow_enabled = false`; `LootSpawnPoints` (`16`), `EnemyPatrolWaypoints` (`16`), `NavigationRegion3D` (`259` verts / `281` polys, eksklusikan `SafeZone`). Narasi *PROYEK B-04*:
  - `GameHUD/RadioBanner`: briefing non-blocking `5 dtk` saat memasuki `RoundState.PLAYING`.
  - `scenes/items/lore_note.tscn` + `scripts/items/lore_note.gd` (layer `3: interactable`): 4 clipboard log insiden (`log_01..log_04`) terhubung ke `RoundManager.request_collect_lore_note()` & `_sync_lore_state(new_ids)` (bonus `+50` intel sekali baca per log, mempertahankan signature 5-arg `_sync_round_state`).
  - `EndRoundOverlay`: laporan radio Victory/Game Over + `Log Insiden: X / 4`.
  - `LootModelFactory.warm_next_cached_scene()`: pre-warm bertahap 1 glTF/frame saat di Main Menu.
- **Juice, Comedy & LAN Discovery (`v1.1` / `OVERHAUL STRIKE 3`):**
  - **Slap-to-Fix (`R`):** `SharedFlashlight.is_glitched` (replicated) aktif saat baterai `<= 25%` atau benturan `> 5.0`. `request_slap()` (cooldown `2.5s`) menstabilkan cahaya `6.0s`, memberi boost darurat `+5%` jika `< 15%` (maks `3x`/siklus charge), memutar `sfx_flashlight_slap` 3D, hentakan `VisualPivot` + trauma kamera, dan memicu `GameHUD/GlitchWarningLabel`.
  - **Panic Ping (`Q`):** `RoundManager.request_panic_ping()` (cooldown `4.0s`) memancarkan `NoiseEvent(r=22.0, p=3)` yang menarik `ShyStalker`, mencatat `panic_pings_used`, memutar `assets/audio/sfx/sfx_panic_ping.wav` 3D, serta merender badge `[!] TOLONG!` + panah tepi layar `5.0s` di `GameHUD/PanicPingLayer`.
  - **Funny Titles:** `RoundManager.compute_funny_titles()` menghasilkan gelar otomatis Solo/Multiplayer di `GameHUD/EndRoundOverlay/Center/EndPanel/Margin/VBox/TitlesPanel`.
  - **LAN Auto-Discovery:** `Network` menyiarkan JSON room via UDP port `7778` tiap `1.0s` saat Host aktif; `MainMenuUI/PlayPanel` menampilkan daftar room klik-langsung melalui `LanRoomsScroll` (fallback IP manual `127.0.0.1` tetap aktif) dan menutup socket UDP bersih saat keluar panel/sesi.
- **Budget UHD 620 live (`v1.1`, `52m × 52m`):** `60.0 FPS` (`p50`/`p90`, `avg 56.25`, `min 45.0`), `216` draw calls (`p50`), `100.2k` primitives (`p50`), VRAM `368 MB`, `0` orphan nodes, `0` runtime error.
- **Living & Interactive Facility (`v1.2` Fase 1):**
  - `scenes/items/facility_door.tscn` + `scripts/items/facility_door.gd` (authority `1`, `collision_layer = 6` saat diam / `4` saat berayun): 4 pintu berengsel (`Door_Storage`, `Door_Server`, `Door_Office`, `Door_LabB04` terkunci awal). Menutup memancarkan `NoiseEvent(10.0, 1)`. `ShyStalker` menambah state `AIState.BREACHING_DOOR = 5` (`2.5s` saat `CHASE`, `0.85s` saat `PATROL`/`INVESTIGATE`, mempertahankan `_state_timer` saat `RETREAT`).
  - `scenes/items/hiding_locker.tscn` + `scripts/items/hiding_locker.gd` (authority `1`): 5 loker di `Lorong Utama`, `Gudang`, `Ruang Server`, `Kantor`, `Lab B-04`. Kamera intip melalui kisi-kisi ventilasi (`SpringArmCharacter.enter_locker_view()`, yaw clamp `±32°`). Aman jika senter mati & tidak terlihat masuk `< 4m`; terdeteksi/diseret keluar jika senter menyala atau terlihat masuk `< 4m`.
  - `scenes/items/power_breaker.tscn` + `scripts/items/power_breaker.gd` (authority `1`, layer `3`): panel tuas di `Ruang Server` untuk membuka kunci `Door_LabB04`, memancarkan `NoiseEvent(24.0, 3)`, percikan `CPUParticles3D`, dan Dispatch Radio banner (`GameHUD.show_radio_briefing` menerima `custom_text` opsional).
  - **Stamina (`player.gd`, `spring_arm_offset.gd`, `game_hud.tscn/.gd`):** `100.0` max, drain `26/s`, regen `16/s` setelah jeda `0.9s`, `is_exhausted` `2.0s`. `StaminaBar` tampil otomatis saat `< 100%` atau `is_exhausted`.
  - `scripts/level/horror_director.gd` (authority `1`): node `Level/HorrorDirector`, interval `22–38s` saat ada pemain di luar `SafeZone`; memicu `power_surge` (`FacilityVisuals.trigger_light_surge()`, `6s` + percikan), `phantom_slam`, dan `distant_pipes` (ketukan pipa atau 3 langkah berat palsu).
  - **Audio:** 6 SFX baru di `assets/audio/sfx/` (`sfx_door_creak`, `sfx_door_slam`, `sfx_door_bang`, `sfx_breaker_pull`, `sfx_pipe_knock`, `sfx_locker_toggle`). Late-join sync & reset ronde dikelola oleh `RoundManager`.
- **`Forward+` & 2-Floor Mega-Facility (`v1.2` Fase 2):**
  - **Renderer & Preset Grafis:** `project.godot` memakai `forward_plus` + `SettingsManager.GraphicsQuality` (`HIGH = 0`, `MEDIUM = 1`, `LOW = 2`, disimpan di `[video]` `user://settings.cfg`) yang mengatur live `VolumetricFog`, `SSAO`, `SSR`, dan multi-shadow `SwingingLight` melalui `level.gd._apply_graphics_quality()`.
  - **`SwingingLight` (`scripts/level/swinging_light.gd`):** 3 lampu gantung industri berkerangkeng (`SwingingLight_Atrium_S`, `SwingingLight_Atrium_N`, `SwingingLight_Generator`) dengan ayunan pendulum dan `light_volumetric_fog_energy = 2.4`.
  - **`FacilityVisuals` (`Forward+` Realism):** 18 node `Decal` prosedural (`rust_stain`, `concrete_crack`, `oil_puddle`, `scorch_mark`, `hazard_stencil`), `Floor_Generator` lembap `SSR` (`roughness = 0.16`), dan `set_multi_shadow_enabled(enabled)`.
  - **Topologi `72m × 72m` (2 Lantai, 9 Area):** Lantai 1 (`y = 0.0`): `LIFT AMAN`, `ATRIUM UTAMA` (`6.5m`), `GUDANG`, `RUANG SERVER`, `KANTOR` + `RUANG CCTV`, `LAB B-04` (diperluas ke `z = -54`), `RUANG GENERATOR & BASEMENT` (`6.5m`). Lantai 2 (`y = 3.8`): `CATWALK LANTAI 2` (2 ramp `25.4°` + `NorthSkybridge`) & `RUANG PENGAWAS DIREKTUR` (`Door_Director`, `Locker_Director`, `LoreNote_Director` `log_05` `intel_value = 100`).
  - **LoreNote & AI Multi-Lantai:** `LoreNote.intel_value` (`@export`, default `50`, `log_05 = 100`, `TOTAL_LORE_NOTES = 5`). `ShyStalker` memakai `path_height_offset = -0.25`, pengecekan vertikal 3D (`absf(y) <= 1.6` arrival, `<= 1.8` door check), guard `SafeZone` hanya `y < 3.5`, reset `_stuck_timer` saat `_resume_after_breach()`, dan mengabaikan noise saat `BREACHING_DOOR`.
  - **2-Floor `NavigationMesh`:** `432` verts / `450` polys (ramp `NavCurb_*`, `Nav_Rail_Catwalk_*`, tetap berhenti di luar `SafeZone`).
  - **Profiler Live `Forward+` (Intel UHD 620, preset `Tinggi`):** `avg 22.4 FPS` (`p50 22 / p90 24`), `gpu_ms avg 43.8 ms`, `cpu_ms avg 2.84 ms`, `238` draw calls, `VRAM 517 MiB`, `0` shader/runtime error.
- **Multi-Shift, Upgrade Shop, Gadgets & *The Gremlin* (`v1.2` Fase 3):**
  - **Multi-Shift & Ekonomi Kredit (`round_manager.gd`):** `MAX_SHIFTS = 3` (`quota` `1.0× / 1.5× / 2.0×`, `ShyStalker.shift_speed_multiplier` `1.0 / 1.10 / 1.15`, `HorrorDirector` interval Shift 1 `22–38s` → Shift 2 `18–32s` → Shift 3 `12–22s`). Kredit antar-shift `200 + max(0, score - quota)`. State meta tersinkronisasi lewat `_sync_meta_state(...)` (menjaga signature 5-arg `_sync_round_state`).
  - **Upgrade Shop (`UpgradeTerminal` + `scenes/ui/upgrade_shop_modal.tscn/.gd`):** 4 upgrade tim (`lithium_battery` 300, `silent_boots` 250, `flare_pack` 150 ulang, `loot_radar` 350). `scenes/items/glowstick_flare.tscn/.gd` (`InputMap` `throw_flare` = `F`, `OmniLight3D` hijau `5.5m`, `shadow_enabled = false`, `45s`, terdaftar di `ItemMultiplayerSpawner`).
  - **Musuh #2 *The Gremlin* (`scenes/enemies/gremlin.tscn/.gd`, `EnemyMultiplayerSpawner`):** aktif mulai Shift 2; FSM `SCAVENGE_PATROL / STEAL / FLEE_TO_NEST / PANIC_FLEE`. Mencuri `SharedFlashlight` (`holder_peer_id = -1`, cahaya tetap menyala!) atau `LootItem` (`carrier_peer_id = -1`, tetap terlihat). Counterplay `< 2.6m`, sorot senter, atau `[E] Usir Gremlin!` (`request_shoo()`) menjatuhkan item & memicu `PANIC_FLEE` `6.0s`.
  - **Audio:** 3 SFX baru (`sfx_gremlin_giggle`, `sfx_gremlin_drop`, `sfx_radar_beep`) di `assets/audio/sfx/`.
- **Cinematic Immersion & Realism (`v1.3` Strike 1):**
  - **Elevator Descent Intro (`level.gd`, `facility_visuals.gd`):** `ElevatorDoorRig` (`DoorLeft`/`DoorRight`, `ElevatorDescentLight`) di `facility_map.tscn` menutup pintu `3.0s` + `sfx_elevator_descent.wav` + shake kamera pada Shift 1 live (auto-skip di headless).
  - **FP Hazmat Arms (`player.gd`):** `FpRightArm` & `FpLeftSlapArm` (`CapsuleMesh`, visual layer `2`, `cast_shadow = OFF`) dirender hanya oleh kamera lokal (`cull_mask = 3`; `MenuCamera3D`, CCTV, dan kamera remote `cull_mask = 1`). `_limbs_head_mesh` disembunyikan di FP untuk mencegah klip.
  - **CCTV Monitor (`scenes/items/cctv_monitor.tscn/.gd`):** `SubViewport 320×240` (`UPDATE_ONCE` @ `15 FPS`) + `assets/shaders/cctv_scanline.gdshader` (`render_mode unshaded` output `ALBEDO`), server-authoritative RPC `request_next_channel()` untuk `CAM-01: ATRIUM` / `CAM-02: LAB B-04`.
  - **Acoustic Reverb (`default_bus_layout.tres`, `scripts/level/reverb_zone.gd`):** Bus `SFX_Reverb` (`AudioEffectReverb` → `SFX`), physics `layer_6="audio_zone"` (`area_mask = 32` pada semua `AudioStreamPlayer3D`), `AtriumReverbZone` (`room_size = 0.85`) & `TunnelReverbZone` (`room_size = 0.35`).
  - **UI (`game_hud.tscn/.gd`, `credits_modal.tscn/.gd`):** `BodycamOverlay` (`assets/shaders/bodycam_glitch.gdshader`, `"REC ● BODYCAM B-04"` + timestamp live) aktif saat `is_downed`; `CreditsModal` terhubung ke tombol `CREDITS` di `MainMenuUI`.
- **Custom Karakter, Dossier B-04, Evaluasi HR & UX Polish (`v1.3` Strike 2):**
  - **Profil Persisten (`settings_manager.gd`, `network.gd`):** Disimpan di `[profile]` `user://settings.cfg` (`player_callsign`, `suit_color_id` `0..5`, `headgear_id` `0..3`, `division_id` `0..3`), ikut `player_info` saat join & broadcast reliable `request_sync_profile`/`sync_character_profile`.
  - **Avatar & FP Arm (`player.tscn/.gd`):** `is_preview_avatar` flag untuk preview `SubViewport` terisolasi (peer guard pada `SpringArmOffset` & `_is_local_first_person()`), `HeadgearSocket` (`Visor Standar`, `Helm Proyek`, `Masker Gas B-04`, `NVG Goggles`; disembunyikan di FP lokal), `DivisionLabel` di bawah `Nickname` rekan LAN, dan `_fp_suit_mat` sinkron dengan warna jas pilihan.
  - **Modal `LOKER KRU` (`scenes/ui/character_custom_modal.tscn/.gd`):** Preview 3D `SubViewport` (`own_world_3d = true`, drag-rotate mouse), tombol `KARAKTER` di `MainMenuUI`.
  - **Dossier B-04 & Objective Tracker (`round_manager.gd`, `game_hud.tscn/.gd`, `pause_menu_ui.tscn/.gd`, `level.gd`):** `DossierModal` (toggle `Tab` atau dari `PauseMenuUI`, 5 arsip `log_01..log_05`, counter `X / 5`, sync LAN via `_sync_lore_state`), panel `PROTOKOL SHIFT` di bawah `ScorePanel`.
  - **Evaluasi HR & Ending Bercabang:** Tone UI korporat/industri dingin. Evaluasi HR (`Monopoli Inventaris`, `Karyawan Paling Menguntungkan`, `Risiko Asuransi Tertinggi`, `Pelanggaran Prosedur Suara`, + varian Solo). Ending Shift 3: Standard (`SHIFT 03 SELESAI — KONTRAK DIPERPANJANG`) vs Secret 5/5 (`ARSIP B-04 — TRANSAKSI DIBOCORKAN`).
  - **`ChargingDock` Brackets (`facility_visuals.gd`):** `CoilBackplate`, `CoilBracketLower`, `CoilBracketUpper`, `CoilStrutL/R`, dan collar caps menahan 2 silinder induksi biru di atas `HazardBase`.
- **Game Feel, AI Adaptif, Overcharge & Readable Darkness (`v2.0` Fase 1, branch `overhaul/v2-soul`):**
  - **Gerak & FOV (`player.gd`, `spring_arm_offset.gd`, `loot_item.gd`):** `NORMAL_SPEED=3.6`, `SPRINT_SPEED=6.2`, `JUMP_VELOCITY=4.2`, `GROUND_ACCEL=11.0`, `GROUND_DECEL=14.0`, `AIR_ACCEL=3.5`, Heavy Loot `0.72×` + regen stamina `0.5×`, `first_person_fov=76.0` (sprint `80.5`, heavy `73.5`).
  - ***ShyStalker* (`shy_stalker.gd/.tscn`):** `PATROL=2.6`, `INVESTIGATE=4.0`, `CHASE=6.5`, `RETREAT=6.2`, `BEAM_EXPOSURE_TRIGGER=0.65`, `CHASE_LOST_LOS_TIMEOUT=2.5` → LKP search `3.5s`. Replicated `is_light_adapted` (`14.0s` setelah `>=2` stun dalam `35.0s`) & `is_shielding_beam` (`0.55×` speed); ditembus oleh `force_overcharge_stun()`.
  - **Flashlight & Charging (`shared_flashlight.gd/.tscn`, `project.godot`):** `InputMap` `overcharge_flashlight` (`G`) memicu UV flash `0.35s` (`2.8×`), `-35%` baterai, `is_overheated` (replicated, `4.0s`, `-1.5s` via slap `R`). `BATTERY_DRAIN_RATE=2.6`, `BATTERY_CHARGE_RATE=10.0`, pulse `NoiseEvent` tiap `2.0s` di `(0, 0.5, 11.2)` `r=24` `p=2`, dan `BatteryLedLight` (`0.9m`, `0.25`, no shadow) aktif bahkan pada `0%`.
  - **Readable Darkness & Brightness (`level.tscn`, `facility_map.tscn`, `facility_visuals.gd`, `settings_manager.gd`, `options_modal.tscn/.gd`):** `ambient_light_color=(0.20, 0.27, 0.36)`, `ambient_light_energy=0.22`, `volumetric_fog_density=0.02`, `vignette_strength=0.18`, `OmniLight3D` range `6.5–11.0m`, `ElevatorMainLight`/`HallwayFrontLight` ikut toggle `shadow_enabled` preset `Tinggi`, `_add_decor_box`/`_cyl` default `cast_shadow=true`, material neon diredam (`coil_amber=0.40`, `chute_olive=0.42`, `mat_srv=0.08`). `SettingsManager.brightness` (`0.75..1.60`, default `1.20`) terhubung ke `WorldEnvironment.tonemap_exposure`.
- **Rigged Mixamo PBR Characters & FP Arm (`v2.0` Fase 2A Part 2, branch `overhaul/v2-soul`):**
  - ***Subjek #09* (`assets/characters/enemies/subjek_09/`, `scenes/enemies/shy_stalker.tscn`, `scripts/enemies/shy_stalker.gd`):** Mixamo 41-bone rig `idle.fbx` (`Subjek09Rig`, skala `108.333×` → `1.95m`, rotasi Y `180°` hadap `-Z`, `cast_shadow = ON`), `subjek_09_anims.res` (`idle`/`walk`/`chase` `LOOP_LINEAR`, `stun`/`attack` `LOOP_NONE`), `subjek_09_pbr.tres` (2K `albedo`/`metallic`/`roughness`). `HeadBoneAttach` mengikuti `mixamorig_Head`; `attack_anim_trigger` direplikasi lewat `MultiplayerSynchronizer`.
  - ***Hazmat Crew* (`assets/characters/player/hazmat_crew/`, `scenes/level/player.tscn`, `scripts/player/3d_godot_robot.gd`, `scripts/player/player.gd`):** `3DGodotRobot.glb` dihapus; diganti `HazmatBody/HazmatRig` (skala `98.889×` → `1.78m`, hadap `+Z` lokal, `cast_shadow = ON`), `hazmat_crew_anims.res` (`idle`/`walk`/`run`/`crouch_walk` `LOOP_LINEAR`, `downed` `LOOP_NONE`), `hazmat_crew_pbr.tres`. `SceneReplicationConfig` prop `2` kini `HazmatBody:rotation`. `SettingsManager.SUIT_PRESETS` berisi 4 tint industrial muted (`0..3`, grid `2×2` di `CharacterCustomModal`).
  - **FP Viewmodel (`assets/characters/player/hazmat_fp_arms.glb`):** Mesh lengan kanan + sarung tangan hasil ekstraksi spatial-welded dari `hazmat_crew_clean.glb` (`2.205` verts, `3.667` faces), dipakai `FpRightArm` dan `FpLeftSlapArm` (mirrored) pada visual layer `2`, `cast_shadow = OFF`, tersinkronisasi tint jas aktif.
