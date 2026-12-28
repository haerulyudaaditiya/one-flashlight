# TASKS — One Flashlight

Living task tracker untuk pengembangan *One Flashlight* (Godot 4.8, `gl_compatibility`).

---

## Milestone `v0.5` — Core Graybox Playable `[DONE]` (Target: 27–30 Des 2026)

### Slice 0 — Inspeksi Awal & Perencanaan `[DONE]`
- [x] Inspeksi struktur repo, `project.godot`, `level.tscn`, `player.tscn`, `arena.tscn`, dan script template via `godot-ai` MCP.
- [x] Verifikasi renderer `gl_compatibility` dan identifikasi gap konfigurasi template.
- [x] Buat [ARCHITECTURE.md](ARCHITECTURE.md) dan `docs/TASKS.md`.

### Slice 1 — Project Config, Solo Mode & Cleanup Template `[DONE]`
- [x] Update `project.godot`:
  - `application/config/name = "One Flashlight"` (+ perbarui `config/description`).
  - `application/config/features = PackedStringArray("4.8", "GL Compatibility")`.
  - `rendering/anti_aliasing/quality/msaa_3d = 0`.
  - Definisikan `3d_physics` layer names 1–5 (`player`, `world`, `interactable`, `enemy`, `safe_zone`).
  - Tambah InputMap: `interact` (`E`), `toggle_flashlight` (`LMB`), `throw_flashlight` (`RMB`), `slap_flashlight` (`R`), `panic_ping` (`Q`).
  - Lepas autoload `ItemDatabase`.
- [x] Update `scripts/autoload/network.gd`:
  - Ubah `SERVER_PORT = 7777`, `MAX_PLAYERS = 4`.
  - Tambah `start_solo(nickname, skin)` (host lokal 1-klik).
  - Ekspos hook `peer_disconnected` untuk failsafe drop senter/loot.
- [x] Update `scenes/ui/main_menu_ui.tscn` & `scripts/ui/main_menu_ui.gd`:
  - Ubah judul menjadi `One Flashlight`.
  - Tambah tombol `Play Solo` (pertahankan `Host LAN`, `Join LAN`, `Quit`).
- [x] Update `scenes/level/level.tscn` & `scripts/level/level.gd`:
  - Lepas `InventoryUI` dan hotkey debug `F1`/`F2` / toggle `inventory`.
  - Sambungkan signal `solo_pressed` dari `MainMenuUI` ke `Network.start_solo()`.
- [x] Update `scripts/player/spring_arm_offset.gd`, `scenes/level/player.tscn`, & `scripts/player/player.gd`:
  - Set default `is_first_person = true`; perluas clamp `_pitch` ke `[-1.35, 1.35]` rad.
  - Lepas inventory/equip, `_add_starting_items()`, double jump, `Attack1` freeze, dan delay pickup `Emote2`.
  - Tambah `InteractionRayCast` (`2.5m`) di bawah `Camera3D` dan `HandPivot` untuk senter.
  - Sinkronkan orientasi yaw/pitch aim lewat `MultiplayerSynchronizer`.
- **Verifikasi Slice 1:** Solo Mode & 2 instance LAN (`127.0.0.1`) berjalan bersih tanpa error, kamera FP bergerak mulus, cursor capture/release benar. *(Solo headless & editor `godot-ai` MCP verified: 0 errors, 0 stale refs.)*

### Slice 2 — Graybox 5-Area Facility Map & Safe Elevator `[DONE]`
- [x] Buat `scenes/level/facility_map.tscn` (CSG graybox `36m×36m`, plafon `3.8m`, pintu `2.4m×2.6m`, lebar koridor `3.8m–4.0m`):
  - Hierarki modular: `Geometry/`, `PropPlaceholders/`, `Lighting/`, `Zones/`, `Markers/`, `NavigationRegion3D`.
  - Safe Elevator (terang, `OmniLight3D` `shadow_enabled = false`) + 2 lampu darurat lorong redup (`shadow_enabled = false`).
  - Central Hallway (Central Security Island 360° loop), Storage Room, Server Room, Office / Cafeteria + Loop Barat (`Server <-> Storage`) & Loop Timur (`Storage <-> Office`).
  - Warna material berbeda per ruangan + `Label3D` papan nama di atas setiap pintu.
- [x] Setup & bake `NavigationRegion3D` (eksklusikan Safe Elevator; `agent_radius = 0.45m`, `agent_height = 1.9m`, 176 polygon / 160 vertex).
- [x] Pasang `SafeZone` (`Area3D` layer 5 `safe_zone`, mask `player` + `enemy`), `PlayerSpawnPoints` (4 titik), `LootSpawnPoints` (12 titik: 7 Light + 5 Heavy), `EnemyPatrolWaypoints` (10 titik), dan placeholder `Interactables` (`LootDepositBox`, `ChargingDock`, `ExtractButton`).
- [x] Ganti `Arena` dengan `FacilityMap` di `scenes/level/level.tscn`, reset origin `Environment`/`PlayersContainer` ke `(0,0,0)`, hapus `DirectionalLight3D`, set `WorldEnvironment` gelap (`ambient_light_energy = 0.06`, fog ringan, `ssao_enabled = false`).
- [x] Sambungkan `PlayerSpawnPoints` ke `level.gd` dan `set_spawn_point()` di `player.gd`.
- **Verifikasi Slice 2:** Headless boot & `verify_slice2.gd` OK (`nav_polys=176`, `nav_verts=160`, `spawn=(-1.4, 0.1, 14.8)` di dalam Elevator, `ambient=0.06`, 0 shadow lampu lingkungan); pathfinding 4 rute tervalidasi (masuk Elevator berhenti di `z=11.3 < 12.0`); `godot-ai` MCP `project_run` live dengan 0 error di log `editor` & `game`.

### Slice 3 — Single Shared Physics Flashlight (`E` / `LMB` / `RMB`) `[DONE]`
- [x] Buat `scenes/items/shared_flashlight.tscn` + `scripts/items/shared_flashlight.gd` (`RigidBody3D`, layer `3: interactable`, mask `2: world`, `continuous_cd = true`, mesh graybox + lensa emisif, `MultiplayerSynchronizer`).
- [x] Lighting budget UHD 620: 1 `SpotLight3D` (`shadow_enabled = true`, `spot_range = 18.0`, `spot_angle = 32.0`, `light_energy = 4.5`) + 1 `FillLight` (`OmniLight3D`, `shadow_enabled = false`, `omni_range = 2.2`, `light_energy = 0.25`).
- [x] Helper `is_point_in_beam(target_pos, exclude_rids)` (cek `is_on`, jarak `<= 14m`, cone angle, dan LOS `RayCast` layer `2: world`).
- [x] Implementasi state server-authoritative `HELD` <-> `WORLD` + subtle sway/bob visual-only:
  - Ambil dengan `E` (via `InteractionRayCast`, anti race-condition).
  - Nyala/mati dengan `LMB`.
  - Lempar dengan `RMB` (`impulse = 9.0`, angkat `+2.2`, torsi) dan **tetap menyala** di lantai.
- [x] Fondasi baterai (`0–100%`, kuras `2.0%/detik`, kedip lambat WCAG-safe `<= 25%`, mati di `0%`) + `ChargingDock` (`+25%/detik` saat tahan `E` atau diletakkan di area dock).
- [x] Failsafe: `Network.player_disconnected` & `force_drop_from_peer(peer_id)` menjatuhkan senter di posisi terakhir (`+0.5m Y`).
- [x] Tambah HUD minimal `scenes/ui/game_hud.tscn` + `scripts/ui/game_hud.gd` (crosshair, prompt interaksi dinamis, bar & persentase baterai, petunjuk kontrol).
- **Verifikasi Slice 3:** Headless `verify_slice3.gd` OK (`pickup=ok race=ok toggle=ok beam=ok throw=ok(y=2.21) repickup=ok drain=99.27->50.00 charge=56.67 drop=ok`); `godot-ai` MCP `project_run` live dengan 0 error baru di log `editor` & `game`.

### Slice 4 — Dual-Tier Loot, Deposit Box, Quota & Round Loop `[DONE]`
- [x] Buat `scenes/items/loot_item.tscn` + `scripts/items/loot_item.gd` (`RigidBody3D`, layer `3: interactable`, mask `2: world`, `continuous_cd = true`, `MultiplayerSynchronizer`, terdaftar di `ItemMultiplayerSpawner`):
  - Light Loot (`+100`, speed `1.0x`, sprint aktif, noise radius `4.0m`, mesh cyan/biru muda).
  - Heavy Loot (`+500`, speed `0.7x`, no sprint, noise radius `14.0m`, mesh emas/oranye lebih besar).
- [x] Buat `scripts/level/round_manager.gd`:
  - Spawn loot acak di `LootSpawnPoints` dengan jaminan total nilai `>= 1.6x` kuota.
  - Skala kuota dinamis (`1p: 600`, `2p: 1000`, `3p: 1300`, `4p: 1600`).
  - Noise Event Bus server-side (`noise_emitted(origin, radius, priority)`): Heavy footsteps (`r=14.0, p=2`) & benturan lemparan senter (`r=12.0, p=1`).
  - Timer ronde, statistik individu (`loot_value_deposited`, `heavy_loot_count`, `flashlight_hold_time`, `times_downed`, `panic_pings_used`), & state machine (`LOBBY`, `PLAYING`, `VICTORY`, `GAME_OVER`).
- [x] Implementasi `LootDepositBox` (`E` setor) dan `ExtractButton` (menyala hijau emisif saat `score >= quota`; validasi semua pemain hidup berada di Safe Elevator -> Victory).
- [x] Perbarui `scenes/ui/game_hud.tscn` + `scripts/ui/game_hud.gd` (skor kuota, timer, status carry, `QuotaBanner`, prompt `[E]` kontekstual, serta `EndRoundOverlay` Victory/Game Over dengan tombol `Play Again` / `Main Menu`).
- **Verifikasi Slice 4:** Headless `verify_slice4.gd` OK (`loot_val=1400(min=960) light=ok heavy_speed=0.7 noise=14.0 deposit=600 extract=VICTORY retry_val=1400`); `godot-ai` MCP `project_run` live dengan 0 error baru di log `editor` & `game`.

### Slice 5 — *The Shy Stalker* Enemy AI & Light Counterplay `[DONE]`
- [x] Buat `scenes/enemies/shy_stalker.tscn` + `scripts/enemies/shy_stalker.gd` (`CharacterBody3D` layer `4: enemy`, `NavigationAgent3D`, `HitboxArea3D`, `MultiplayerSynchronizer` authority `1`, siluet tinggi kurus `~2.2m` + mata emisif meredup/tertutup saat `STUNNED_SHY`).
- [x] Tambah `EnemyContainer` & `EnemyMultiplayerSpawner` di `scenes/level/level.tscn`; spawn/reset `ShyStalker` di waypoint terjauh dari Elevator pada `RoundManager.start_new_round()`.
- [x] Implementasi FSM server-authoritative:
  - `PATROL` (`2.8 m/s`) antar waypoint non-Elevator + stuck guard & guard batas `SafeZone`.
  - `INVESTIGATE_NOISE` (`4.2 m/s`, tunggu `2.5s`) dari `RoundManager.noise_emitted` dengan prioritas suara.
  - `CHASE` (`5.0 m/s`) pemain terdekat di luar `SafeZone` (LOS layer `2`, `10m` gelap / `16m` senter dekat) + batal instan saat masuk `SafeZone`.
  - `STUNNED_SHY` (`0.6s`, pose tutup wajah, mata mati) -> `RETREAT` (`3.0s`, `6.5 m/s` ke waypoint terjauh) jika terkena `SharedFlashlight.is_point_in_beam()` terus-menerus `>= 0.25s`.
- [x] Serangan kontak: Solo langsung `GAME_OVER` + `DamageFlash` merah di `GameHUD`; LAN masuk `DOWNED` (`ReviveArea` layer `3`, auto-drop senter & loot, `times_downed++`) + revive tahan `E` `3.0s` (semua downed -> `GAME_OVER`).
- **Verifikasi Slice 5:** Headless `verify_slice5.gd` OK dengan 0 error (`patrol_moved=2.10m noise=ok chase_safe_abort=ok beam_stun_retreat=ok solo_gameover=ok lan_downed_revive=ok retry=ok`); `godot-ai` MCP `project_run` live dengan 0 error baru di log `editor` & `game`.

### Slice 6 — `v0.5` Integration QA & Exit Gate `[DONE]`
- [x] Full smoke test 2 instance LAN nyata (`127.0.0.1:7777` via `ENetMultiplayerPeer`): join & spawn terpisah di `SafeZone`, oper senter (Host ambil -> nyala -> drain -> lempar -> Client ambil), Heavy Loot & deposit -> skor/kuota/HUD sinkron `1000 / 1000`, `ShyStalker` down + auto-drop -> revive `3.0s` -> Extract -> `VICTORY` -> `Play Again` reset bersih, dan Client disconnect saat pegang senter -> auto-drop & direclaim Host.
- [x] Fix edge case & warning hasil QA:
  - Guard `_ready()` spawn-sync (`synced_position`/`synced_rotation`) di `shared_flashlight.gd`, `loot_item.gd`, dan `shy_stalker.gd`.
  - Defer physics state changes (`call_deferred("_try_attack_player")` di `shy_stalker.gd`, `set_deferred("disabled" / "monitorable")` di senter, loot, dan `ReviveArea`) agar bebas error *flushing queries*.
  - Ubah `sync_animation_state` di `player.gd` ke `"any_peer"` dengan validasi `sender_id == 1`.
  - Sinkronisasi round state untuk late-join & rename `ready` -> `is_ready` di `round_manager.gd`.
  - Hapus warning integer division di `game_hud.gd` (`floori(float(total) / 60.0)`).
  - Tambah `Network.is_dedicated_headless()` untuk parity listen-server headless & sync spawn unik client saat join.
- [x] Hapus scene template lama `scenes/level/arena.tscn` (0 referensi tersisa).
- [x] Console 0 parse error / null ref / multiplayer sync warning di tes 2-instance LAN (`HOST_RC=0 CLIENT_RC=0`, `NO_ERRORS_FOUND`), regresi Solo (`SLICE_5_VERIFY_OK`), dan live `godot-ai` MCP (`project_run`).
- [x] **Audit Visual & Performa Intel UHD 620 (`gl_compatibility`):** `60.0 FPS` stabil (VSync 60 Hz), `78` draw calls (puncak `96` saat bayangan senter di lorong), `GPU 3D Scene = 8.25 ms` (headroom ~2x), `script = 0.39 ms`, `physics = 0.57 ms`, `VRAM = 44.3 MB`, `0` orphan nodes, `0` pipeline hitch.
- [x] **Cleanup Asset Mati & Edge Cases Audit:** Hapus ~7.9 MB aset template lama (`assets/items/`, `scenes/items/{backpacks,hats,misc,weapons}/`, `item_rigid_body_3d.gd`) & 10 node tersembunyi di `player.tscn`; tambah raycast wall-clamp lemparan senter (`shared_flashlight.gd`), detach `remove_child()` sebelum `queue_free()` (`level.gd`, `round_manager.gd`), blokir `Esc` saat `VICTORY`/`GAME_OVER`, fokus default `PLAY SOLO` (`main_menu_ui.gd`), dan perbaikan arah pose lengan `STUNNED_SHY` agar menutup wajah.
- [ ] *(Siap Commit)* Lakukan git commit & tag Milestone `v0.5`.
- **Verifikasi Slice 6 + Audit:** `verify_slice6_lan.gd` (`SLICE_6_HOST_OK` & `SLICE_6_CLIENT_OK`, `NO_ERRORS_FOUND`), `audit_v05_edge_cases.gd` (`AUDIT_EDGE_CASES_OK: pause_cursor=ok solo_x3_cycle=ok wall_throw=ok nav_4_doors=ok`), `verify_slice5.gd` (`SLICE_5_VERIFY_OK`), live `godot-ai` MCP `project_run` (`helper_live=true`, 0 error baru).

---

## Ringkasan Milestone Selanjutnya (High-Level)

### `v1.0` — Submission-Ready / 100% Rubrik `[DONE]` (31 Des 2026 – 3 Jan 2027)
- [x] **Tahap 1 — PSX Horror Atmosphere, Industrial Textures & Backlog QA Visual `v0.5` `[DONE]`:**
  - Single-pass post-process `assets/shaders/one_flashlight_psx_post.gdshader` + `scenes/ui/psx_post_fx.tscn` (`layer = -1`, di bawah HUD/Menu, `mouse_filter = IGNORE`, toggleable untuk `Options`): 4×4 Bayer ordered dither + subtle VHS scanline/grain + vignette (`gpu_ms = 1.00 ms` di UHD 620).
  - `scripts/level/facility_visuals.gd`: tekstur prosedural `128×128` mipmapped (`TEXTURE_FILTER_NEAREST_WITH_MIPMAPS`) untuk 5 area + strip hazard Elevator + rak server LED + kedip lampu darurat WCAG-safe (`<= 1.8 Hz`).
  - Safe Elevator & Sightline: lampu/fixture plafon, hazard trim, reposition `DepositBox`/`ChargingDock` (`font_size = 24`, bebas terpotong), konsol `ExtractButton` ber-frame + `StatusIndicator` LED (merah/hijau), `CentralSignBoard` + `HallwayFrontLight`.
  - `SharedFlashlight` gunmetal + strip oranye + standby amber lens; `CarryPivot` / `WorldCarryPivot` viewmodel Light/Heavy Loot tersinkronisasi; `BatteryBar` dinamis hijau/amber/merah; fix `MultiplayerChatUI` root hide saat tertutup.
  - **Verifikasi `v1.0` Tahap 1:** Compile 6 shader `0 SHADER ERROR`; UHD 620 live profiler `60 FPS` (`p50`), `89` draw calls, `GPU 3D+PostFX = 9.03 ms`, `VRAM = 53.7 MB`; QA visual 4 screenshot tervalidasi; `ConsoleFrame` Z-offset diperbaiki agar tombol merah & LED menghadap pemain.
- [x] **Tahap 2 — Main Menu 3D Live, Tutorial, Options & Pause Menu `[DONE]`:**
  - `default_bus_layout.tres` (3 bus: `Master`, `BGM`, `SFX`) + autoload `SettingsManager` (`scripts/autoload/settings_manager.gd`, persistensi `user://settings.cfg`, live binding ke `AudioServer`, `SpringArmCharacter.mouse_sensitivity`, `PsxPostFX.post_fx_enabled`, dan window mode fullscreen).
  - `assets/themes/industrial_ui_theme.tres` + modal reusable `scenes/ui/tutorial_modal.tscn` & `scenes/ui/options_modal.tscn` (keyboard-navigable, focus ring jelas, 3 aturan inti + kontrol).
  - `MenuCamera3D` (`scripts/level/menu_camera.gd`) di `scenes/level/level.tscn` (slow sway lorong gelap di bawah `PsxPostFX`, otomatis mati saat masuk Solo/LAN dan aktif lagi saat kembali ke Main Menu).
  - `MainMenuUI` (`PLAY` -> `PlayPanel` Solo/Host/Join IP default `127.0.0.1` + LAN IP hint, `TUTORIAL`, `OPTIONS`, `EXIT`) & `PauseMenuUI` (`RESUME`, `TUTORIAL`, `OPTIONS`, `BACK TO MAIN MENU`, `EXIT`; tombol `Kembali`/`Esc` mengembalikan ke PauseMenu).
  - **Verifikasi `v1.0` Tahap 2:** `verify_v10_t2_ui.gd` OK (`buses=3 persistence=ok menu_3d=ok modals=ok pause_flow=ok layout_sweep=ok` di 3 resolusi `1152x648`/`1280x720`/`1536x648`); regresi `verify_slice5.gd` (`SLICE_5_VERIFY_OK`), `audit_v05_edge_cases.gd` (`AUDIT_EDGE_CASES_OK`), `verify_slice6_lan.gd` (`HOST_RC=0 CLIENT_RC=0`, `NO_ERRORS_FOUND`); live `godot-ai` MCP `project_run` (`helper_live=true`, `0` error runtime).
- [x] Pasang `psx-horror-3d-shaders-essentials` (Compatibility-safe) + fog & pencahayaan atmosfer gelap.
- [x] Lengkapi Main Menu (`Play` Solo/Host/Join, `Tutorial`, `Options`, `Exit`), Pause Menu, dan End-of-Round UI.
- [x] **Tahap 3 — Full Audio System (BGM Crossfade, 3D Spatial SFX & UI SFX) `[DONE]`:**
  - 20 aset `.wav` ringan (`22050 Hz` 16-bit mono, `2.08 MB` total) di `assets/audio/bgm/` (`bgm_menu`, `bgm_facility`, `bgm_chase` — seamless loop) & `assets/audio/sfx/` (`17` SFX senter, langkah, loot, `ShyStalker`, elevator ding, UI hover/click, victory/gameover; siap di-swap 1-to-1).
  - Autoload `AudioManager` (`scripts/autoload/audio_manager.gd`, `process_mode = ALWAYS`): 2-deck BGM crossfade `0.8s` di bus `BGM`, pool 6× 2D UI SFX & 12× 3D Spatial SFX di bus `SFX`, auto-hook `connect_ui_buttons()`.
  - Integrasi penuh Solo + LAN: `MainMenuUI`/`PauseMenuUI`/`TutorialModal`/`OptionsModal`/`GameHUD` hover & click; BGM `menu ↔ facility ↔ chase`; `SharedFlashlight` click, throw impact RPC 3D, & `ChargingHumPlayer3D`; `Player` langkah normal/berat lokal+remote & loot pickup; `RoundManager` deposit *ka-ching!*, `sfx_elevator_ding`, jumpscare RPC, victory/gameover; `ShyStalker` alert, shy screech, & napas 3D berkala.
  - **Verifikasi `v1.0` Tahap 3:** `check_audio_buses.gd` (`Master, BGM, SFX; unknown bus references: 0`); `verify_v10_t3_audio.gd` (`V10_T3_AUDIO_VERIFY_OK`); regresi `UI_RC=0 S5_RC=0 AUD_RC=0 HOST_RC=0 CLIENT_RC=0` (`NO_ERRORS_FOUND`); live `godot-ai` MCP `project_run` (`helper_live=true`, `0` error game).
- [x] **Tahap 4 — Stylized PSX Low-Poly 3D Props, Hero Models & Environmental Storytelling `[DONE]`:**
  - `scripts/items/loot_model_factory.gd`: 8 variasi model low-poly multi-part unik (`Sekring`, `Hard Drive`, `Gulungan Tembaga`, `Radio Rusak`, `Aki Mobil`, `Server Blade Emas`, `Tabung Kimia`, `Brankas Mini`) dengan shared material cache untuk `LootItem` (`ModelRoot`) dan `Player` `CarryPivot`/`WorldCarryPivot`.
  - *The Shy Stalker* (`scenes/enemies/shy_stalker.tscn` / `.gd`): siluet bungkuk kurus di bawah `ModelRoot`, topeng pucat retak dengan rongga mata gelap & pupil emisif, jari/lengan bersendi, procedural walk bob/arm swing, dan pose `STUNNED_SHY` dramatis (tangan menutup wajah + recoil & shudder).
  - *Industrial Flashlight* (`scenes/items/shared_flashlight.tscn` / `.gd`): `ModelRoot` dengan gagang anti-slip kuning-oranye + ring logam, reflektor melebar, saklar jempol bergerak (`ON`/`OFF`), dan LED indikator baterai belakang (hijau/amber/merah/mati).
  - Environmental Storytelling 5 area (`scripts/level/facility_visuals.gd`, tanpa mengubah NavMesh): rangka pintu & jeruji besi Safe Elevator, koil listrik `ChargingDock`, chute kargo `LootDepositBox`, peti kayu/drum/kardus di atas rak Storage, LED berkedip hijau/merah & cable tray di Server Room, monitor CRT + keyboard + kursi kantor di Office, dan pipa plafon Central Hallway.
  - **Verifikasi `v1.0` Tahap 4 (Penutup `v1.0`):** `verify_v10_t4_models.gd` OK (`stalker=ok flashlight=ok loot_variants=8 facility_props=ok`); regresi penuh `UI_RC=0 AUD_RC=0 S5_RC=0 EDGE_RC=0 HOST_RC=0 CLIENT_RC=0` (`NO_ERRORS_FOUND`, 4 pintu NavMesh mulus); live UHD 620 profiler `60.0 FPS` (`p50`, `avg 59.92`, `min 59`, `max 61`), `95` draw calls (`max 96`), `VRAM = 51.6 MB`, `script = 0.04 ms`, `physics = 0.05 ms`, `0` orphan nodes, `0` runtime error.
- [x] Pasang BGM & SFX (`AudioManager` + 20 aset `.wav`) + kontrol volume Master/BGM/SFX.

### `OVERHAUL STRIKE 1` — Real PBR, Real Fonts, Cinematic Lighting, Volumetric Flashlight & True Horror Feel `[DONE]`
- [x] **Real CC0 1K-JPG PBR Textures (AmbientCG):** 5 material photo-scanned di `assets/textures/pbr/{concrete_walls,industrial_floor,rusty_metal,office_floor,ceiling_panel}` (`color.jpg`, `normal_gl.jpg`, `roughness.jpg`, + `ao.jpg`/`metallic.jpg`). Diterapkan di `scripts/level/facility_visuals.gd` dengan `uv1_triplanar = true`, `uv1_world_triplanar = true`, `ao_on_uv2 = false` (aman untuk CSG), dan `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC`.
- [x] **Real Fonts & Terminal Theme:** `assets/fonts/Oswald-Bold.ttf` (`oswald_display.tres`) + `assets/fonts/ShareTechMono-Regular.ttf` (`share_tech_mono.tres`) diterapkan di `assets/themes/industrial_ui_theme.tres`, `MainMenuUI`, `GameHUD`, `PauseMenuUI`, `TutorialModal`, dan `OptionsModal`.
- [x] **Cinematic Lighting & Sharp Post-FX:** `WorldEnvironment` (`scenes/level/level.tscn`) memakai `ACES` tonemap (`exposure = 1.32`), `glow_enabled = true` (bloom halus), `ambient_light_energy = 0.16`, `fog_density = 0.038`; lampu darurat lorong diperkuat agar dinding PBR terbaca moody tanpa crushed blacks (`shadow_enabled = false`). `one_flashlight_psx_post.gdshader` beralih ke default tajam (`film_grain_enabled = true`, subtle chromatic aberration, `terror_intensity`, heavy dither/VHS opsional).
- [x] **Volumetric Flashlight:** `assets/textures/flashlight_cookie.png` (`512x512` optical cookie + Fresnel ring), `HotspotLight` (`shadow_enabled = false`), `BeamConeMesh` (`assets/shaders/flashlight_beam_volumetric.gdshader`), dan `BeamDustParticles` (`CPUParticles3D`) ikut ON/OFF & flicker bersama senter.
- [x] **True Horror Game Feel:** Kamera hidup di `spring_arm_offset.gd` (breathing sway, headbob makin berat saat Heavy Loot, strafe roll, FOV shift sprint/heavy, proximity micro-shake + trauma), proximity terror (`< 14m` di luar `SafeZone`), dan sequence jumpscare `0.85s` di Solo Mode (`RoundManager.jumpscare_requested` -> kunci kontrol, arahkan kamera ke wajah `ShyStalker`, strobe flash -> `GAME_OVER`).
- **Verifikasi Overhaul Strike 1:** `compile_shaders.gd` (`7/7` shader, `0 SHADER ERROR`); `verify_overhaul_strike1.gd` (`STRIKE1_RC=0`); regresi penuh `UI_RC=0 AUD_RC=0 MOD_RC=0 S5_RC=0 EDGE_RC=0 HOST_RC=0 CLIENT_RC=0`; live UHD 620 profiler `60.0 FPS` (`p50`, `avg 58.25`, `min 41`), `178` draw calls (`p50`, `max 219`), `VRAM = 110.6 MB`, `0` orphan nodes, `0` pipeline compilation hitches; Visual QA 2x screenshot Main Menu & Hallway dikonfirmasi *moody* tanpa crushed blacks.

### `OVERHAUL STRIKE 2` — Real Poly Haven 3D Models, Night-Shift Scavenger Avatar & Strike-1 QA Polish `[DONE]`
- [x] **19 Model 3D CC0 1K glTF (Poly Haven API):** Disimpan di `assets/models/polyhaven/<id>/` dan di-import bersih (83 aset):
  - **Prop Ruangan (10):** `Barrel_01`, `wooden_crate_01`, `cardboard_box_01`, `worn_metal_rack`, `metal_office_desk`, `SchoolChair_01`, `classic_laptop`, `power_box_01`, `utility_box_01`, `WetFloorSign_01`.
  - **Loot Asli (8):** Light (`retro_multimeter`, `circuit_board`, `Drill_01`, `Camera_01`) & Heavy (`portable_generator`, `metal_toolbox`, `propane_tank`, `ammo_box`).
  - **Hero Senter (1):** `vintage_flashlight` terpasang di `SharedFlashlight/VisualPivot/ModelRoot`.
- [x] **Shared glTF Normalizer & Scene Wiring:** `LootModelFactory.instantiate_normalized_gltf()` di `scripts/items/loot_model_factory.gd` (auto-scale AABB, floor-seat/center, cache `PackedScene`, `TierBeaconMesh` + `TierClipMesh` subtle agar terbaca di gelap). Dipasang di `LootItem`, `CarryPivot`/`WorldCarryPivot`, `SharedFlashlight`, serta `StorageRoom`, `ServerRoom`, `Office`, `ChargingDock`, `LootDepositBox`, dan `HallwayProps` (`facility_visuals.gd`) tanpa mengganggu NavMesh 4 pintu.
- [x] **Night-Shift Scavenger Avatar (`player.gd`):** Override material robot template menjadi seragam hazmat gelap charcoal/olive + visor helm amber/kuning bercahaya + 2 strip bahu `ShoulderStripL`/`R` (`BoneAttachment3D`) berbeda warna per peer LAN.
- [x] **Penyelesaian 3 Catatan Visual QA Strike 1:**
  - Baseboard/plinth baja gelap (`EnvironmentalProps/ModelRoot/Baseboards`) pada `CentralIsland`, dinding lorong, dan sisi pintu Elevator.
  - Konsistensi **Bahasa Indonesia** di seluruh Main Menu, Pause, Tutorial, Options, HUD, dan End-Round.
  - `BatteryBar` berubah abu-abu redup (`TIDAK PEGANG SENTER`) saat pemain tidak memegang senter.
- **Verifikasi Overhaul Strike 2:** `verify_overhaul_strike2.gd` (`STRIKE2_RC=0`); regresi penuh `STRIKE1_RC=0 UI_RC=0 AUD_RC=0 MOD_RC=0 S5_RC=0 EDGE_RC=0` (4 pintu NavMesh OK), `HOST_RC=0 CLIENT_RC=0` (`verify_slice6_lan.gd` diperbarui ke `"Skor: 1000 / 1000"` + hold window Host `60` tick untuk load glTF Client). Live UHD 620 profiler: `60.0 FPS` (`p50` & `p90`, 1 hitch awal saat spawn Solo load glTF), `139` draw calls (`p50`, `last 227`, `max 265`), `67.4k` primitives (`p50`), VRAM `228.7 MB` (`p50`, `max 346.4 MB`), `0` orphan nodes, `0` pipeline compilation draw, `0` runtime/shader error di `logs_read(source="game")`. Visual QA 2x screenshot Main Menu & Hallway dikonfirmasi bersih.

### `OVERHAUL STRIKE 2B` — Ekspansi Fasilitas 7 Area (`52m × 52m`) & Jalan Cerita "PROYEK B-04" `[DONE]`
- [x] **Ekspansi Map 7 Area (`52m × 52m`) di `scenes/level/facility_map.tscn` & `scripts/level/facility_visuals.gd`:**
  - Pertahankan 5 area inti di koordinat eksisting dan buka pintu penghubung ke 2 sayap baru (`X ∈ [-26, +26]`, `Z ∈ [-34, +18]`):
    - **Area 6 — Lab Karantina B-04 (`LAB B-04`):** Lampu darurat hijau gelap redup (`shadow_enabled = false`), `ContainmentPod` breached (*Subjek #09*), meja/laptop/kursi Poly Haven, drum/peti/kardus/`WetFloorSign`.
    - **Area 7 — Terowongan Servis (`TEROWONGAN SERVIS`):** Lorong sempit klaustrofobik (`2.6m` lebar × `2.8m` tinggi) berdinding logam berkarat + pipa plafon + `utility_box_01` yang menghubungkan **Ruang Server ↔ Lab B-04 ↔ Gudang ↔ Kantor**.
  - Papan petunjuk 3D disamakan ke Bahasa Indonesia (`LIFT AMAN`, `GUDANG`, `RUANG SERVER`, `KANTOR`, `LAB B-04`, `TEROWONGAN SERVIS`).
  - `LootSpawnPoints` diperbanyak (`12 → 16`), `EnemyPatrolWaypoints` diperbanyak (`10 → 16`), dan `NavigationRegion3D` di-bake ulang off-tree (`81` meshes → `259` verts / `281` polys, tetap di luar `SafeZone`).
- [x] **Jalan Cerita *PROYEK B-04: Shift Malam Terakhir*:**
  - **Radio Briefing Non-Blocking (`GameHUD/RadioBanner`, `5 detik`):** Efek ketik terminal dari `DISPATCH [UNIT 04]` saat memasuki `RoundState.PLAYING` (pemain tetap bebas bergerak).
  - **4 Log Insiden Interaktif (`scenes/items/lore_note.tscn` & `.gd`, layer `3: interactable`):** Di `Gudang`, `Ruang Server`, `Kantor`, dan `Lab B-04` (prompt `[E] Baca Log Insiden (+50 Intel)`, modal baca `E`/`Esc`). Pembacaan pertama menambah **`+50` Skor Intel** server-authoritative (`_sync_lore_state`, maks `+200` / `4 / 4`). Bug referensi `Array` pada `call_local` diperbaiki dengan `.duplicate()`.
  - **Ending Narrative Report (`EndRoundOverlay`):** Laporan radio perusahaan untuk Victory & Game Over + statistik `Log Insiden: X / 4`.
- [x] **Optimasi Hitch Spawn:** `LootModelFactory.warm_next_cached_scene()` me-warm 9 glTF loot + senter satu per frame saat di Main Menu.
- **Verifikasi Overhaul Strike 2B:** `verify_overhaul_strike2b.gd` OK (`areas=7 size=52x52 nav_6_areas=ok radio=ok lore_4=ok endings=ok prewarm=ok`, seluruh 9 waypoint termasuk `LAB B-04` & `TEROWONGAN SERVIS` lulus tanpa masuk `SafeZone`); regresi penuh `compile_shaders.gd` (`7/7`), `verify_overhaul_strike2.gd`, `verify_overhaul_strike1.gd`, `verify_v10_t2_ui.gd`, `verify_v10_t3_audio.gd`, `verify_v10_t4_models.gd`, `audit_v05_edge_cases.gd`, `verify_slice5.gd`, dan 2-instance LAN `verify_slice6_lan.gd` (`HOST_RC=0 CLIENT_RC=0`) lulus 100%; live UHD 620 profiler `60.0 FPS` (`p50` & `p90`, `avg 59.8`, `min 59.0`), `211` draw calls (`p50`), `100.0k` primitives (`p50`), `VRAM 368 MB`, `0` orphan nodes, `0` runtime error.

### `v1.1` — Juice & Comedy Boost (`OVERHAUL STRIKE 3`) `[DONE]` (4–5 Jan 2027)
- [x] **Slap-to-Fix Battery (`R`)** di `shared_flashlight.tscn/.gd` & `player.gd`: status `is_glitched` (aktif saat baterai `<= 25%` atau benturan `> 5.0`), kedip liar pada `SpotLight3D` & `BeamConeMesh`, RPC server-authoritative `request_slap()` (cooldown `2.5s`, stabilisasi `6.0s`, boost darurat `+5%` jika `< 15%` maksimal `3x` sebelum recharge `>= 30%`, `sfx_flashlight_slap` 3D, hentakan `VisualPivot` + trauma kamera, `GlitchWarningLabel` merah berkedip di `GameHUD`).
- [x] **Panic Ping (`Q`)** di `player.gd`, `round_manager.gd`, `game_hud.tscn/.gd`, `audio_manager.gd`: RPC `request_panic_ping()` (cooldown `4.0s`, `panic_pings_used++`, `NoiseEvent(r=22.0, p=3)` menarik `ShyStalker`, SFX `sfx_panic_ping.wav` 3D baru, dan marker 2D tembus dinding `[!] TOLONG!` + jarak meter + panah tepi layar selama `5.0s`).
- [x] **End-of-Round Funny Titles** di `round_manager.gd` (`compute_funny_titles()`) & `game_hud.tscn/.gd` (`TitlesPanel`): penghargaan otomatis untuk Multiplayer (`Si Paling Pelit Senter`, `Kuli Panggul Terbaik`, `Langganan Pingsan`, `Tukang Teriak`) dan Solo (1–2 gelar relevan seperti `Kuli Panggul Solo`, `Tukang Tampar Senter`, `Pemburu Intel B-04`, `Tukang Teriak`).
- [x] **LAN Auto-Discovery (UDP Port `7778`)** di `network.gd` & `main_menu_ui.tscn/.gd`: Host mem-broadcast JSON tiap `1.0s` ke `255.255.255.255:7778` + `127.0.0.1:7778`; panel `PLAY` mendengarkan port `7778` dan menampilkan tombol room aktif klik-langsung (fallback IP manual `127.0.0.1` tetap ada); socket UDP ditutup bersih saat keluar panel/sesi.
- **Verifikasi `v1.1`:** `verify_v11_juice.gd` OK (`slap=ok panic_ping=ok titles=ok lan_discovery=ok`, `0` warning/leak); regresi penuh `compile_shaders.gd`, `verify_overhaul_strike2b.gd`, `verify_overhaul_strike2.gd`, `verify_overhaul_strike1.gd`, `verify_v10_t2_ui.gd` (layout sweep 3 resolusi OK dengan `LanRoomsScroll`), `verify_v10_t3_audio.gd`, `verify_v10_t4_models.gd`, `audit_v05_edge_cases.gd`, `verify_slice5.gd`, dan 2-instance LAN `verify_slice6_lan.gd` (`HOST_RC=0 CLIENT_RC=0`); live UHD 620 profiler `60.0 FPS` (`p50`/`p90`, `avg 56.25`, `min 45.0`), `216` draw calls (`p50`), VRAM `368 MB`, `0` orphan nodes, `0` runtime error.

### `v1.2` — Stretch Goals, Export & QA (6–8 Jan 2027)
- [x] **Fase 1 — *The Living & Interactive Facility* `[DONE]`:**
  - **Pintu Besi Interaktif (`scenes/items/facility_door.tscn` & `scripts/items/facility_door.gd`):** 4 pintu berengsel server-authoritative di `Gudang`, `Ruang Server`, `Kantor`, dan `Lab B-04` (`starts_locked = true`). Tekan `E` untuk buka/banting tutup (`sfx_door_creak`/`sfx_door_slam` 3D, `NoiseEvent` `r=10.0, p=1` saat dibanting). `ShyStalker` dalam state `CHASE` **mendobrak pintu selama `2.5s`** (`BREACHING_DOOR`, dentuman `sfx_door_bang` 3D + getar kamera + pose gedor pintu) sebelum membuka paksa (`0.85s` saat patrol/investigate; tetap menjaga akumulasi `_state_timer` saat `RETREAT`).
  - **Loker Persembunyian (`scenes/items/hiding_locker.tscn` & `scripts/items/hiding_locker.gd`):** 5 loker besi di `Lorong Utama`, `Gudang`, `Ruang Server`, `Kantor`, dan `Lab B-04`. Tekan `E` masuk/keluar (1 pemain/loker, kamera mengintip lewat celah ventilasi kisi-kisi `±32°`). **Stealth Counterplay:** aman tak terdeteksi jika senter MATI/tidak dipegang dan tidak terlihat masuk `< 4m`; senter NYALA di dalam loker atau terlihat masuk `< 4m` membuat `ShyStalker` menyeret keluar & menyerang.
  - **Power Breaker `Lab B-04` (`scenes/items/power_breaker.tscn` & `scripts/items/power_breaker.gd`):** Panel tuas fisik + `CPUParticles3D` percikan listrik di dinding `Ruang Server`. Menarik tuas membuka kunci `Door_LabB04` (LED merah → hijau), memancarkan `NoiseEvent(r=24.0, p=3)`, memutar `sfx_breaker_pull` 3D, dan menampilkan pesan Radio Dispatch.
  - **Stamina & Napas Terengah (`player.gd`, `spring_arm_offset.gd`, `game_hud.tscn/.gd`):** `stamina = 100.0` (kuras `26/dtk` sprint, pulih `16/dtk` setelah jeda `0.9s`, `is_exhausted` `2.0s` mengunci sprint + ayunan napas kamera lebih berat). `StaminaBar` tipis di bawah `BatteryBar` tampil otomatis saat `< 100%`.
  - **AI Horror Director (`scripts/level/horror_director.gd`):** Aktif di server selama `PLAYING` tiap `22–38s` saat ada pemain di luar `SafeZone`; memicu *Power Surge* (`6s` padam lampu darurat + percikan), *Phantom Slam* (membanting pintu terbuka), atau *Distant Pipes / Fake Steps* (`10–18m` 3D).
  - **6 SFX 3D Baru (`assets/audio/sfx/`):** `sfx_door_creak`, `sfx_door_slam`, `sfx_door_bang`, `sfx_breaker_pull`, `sfx_pipe_knock`, `sfx_locker_toggle` terdaftar di `AudioManager`.
  - **Verifikasi `v1.2` Fase 1:** `verify_v12_living.gd` OK (`sfx=6 doors=4 breach=2.5s lockers=5 stealth=ok breaker=ok stamina=ok director=ok reset=ok`); regresi penuh `compile_shaders.gd`, `verify_v11_juice.gd`, `verify_overhaul_strike2b.gd` (9/9 NavMesh hops), `verify_overhaul_strike2.gd`, `verify_overhaul_strike1.gd`, `verify_v10_t2_ui.gd`, `verify_v10_t3_audio.gd`, `verify_v10_t4_models.gd`, `audit_v05_edge_cases.gd`, `verify_slice5.gd`, dan 2-instance LAN `verify_slice6_lan.gd` (`HOST_RC=0 CLIENT_RC=0`) lulus semua.
- [x] **Fase 2 — *Forward+ Maximum Horror Graphics & 2-Floor Mega-Facility (`72m × 72m`, 9 Area)* `[DONE]`:**
  - **Renderer `Forward+ (Vulkan)` + Preset `Kualitas Grafis`:** `project.godot` (`rendering_method="forward_plus"`, `features=("4.8", "Forward Plus")`) & `AGENTS.md` diperbarui. `SettingsManager.GraphicsQuality` (`HIGH` / `MEDIUM` / `LOW`, default `HIGH`) tersimpan di `user://settings.cfg` dan terhubung ke dropdown `Kualitas Grafis` di `OptionsModal`. `WorldEnvironment` preset `Tinggi`: `ACES` (`exposure = 1.25`), `glow_enabled`, `VolumetricFog` (`density = 0.028`, `anisotropy = 0.65`, `length = 38.0`), `SSAO`, `SSR`. `SharedFlashlight` `light_volumetric_fog_energy = 3.5`.
  - **`SwingingLight` & 18 `Decal`s:** `scripts/level/swinging_light.gd` (3 lampu gantung berkerangkeng berayun di `Atrium Utama` & `Ruang Generator`, `shadow_enabled` mengikuti preset `HIGH`). `FacilityVisuals` menambahkan 18 `Decal` prosedural (`rust_stain`, `concrete_crack`, `oil_puddle`, `scorch_mark` di belakang `PowerBreaker`, `hazard_stencil`), lantai lembap `SSR` (`roughness = 0.16`) di `Ruang Generator`, dan kaca `Glass_DirectorObservation`.
  - **Mega-Facility 2 Lantai (`72m × 72m`, 9 Area):**
    - Lantai 1 (`y = 0.0`, 7 area): `LIFT AMAN`, `ATRIUM UTAMA` (`6.5m`), `GUDANG`, `RUANG SERVER`, `KANTOR` + annex `RUANG CCTV`, `LAB B-04` (diperluas ke `z = -54`), `RUANG GENERATOR & BASEMENT` (`6.5m`, `SSR`).
    - Lantai 2 (`y = 3.8`, 2 area): `CATWALK LANTAI 2` (2 ramp industri `25.4°` + `NorthSkybridge`) & `RUANG PENGAWAS DIREKTUR` (jendela kaca ke `Lab B-04`, `Door_Director`, `Locker_Director`, `LoreNote_Director` `log_05` `+100` Intel).
    - Total: `5` pintu, `7` loker, `5` lore note (`0 / 5`, total `+300` Intel), `22` loot spawn, `22` patrol waypoint, `3` swinging light, `18` decals.
  - **2-Floor `NavigationMesh` Bake:** di-bake off-tree (`432` verts / `450` polys, `NavCurb_*` pada ramp, `Nav_Rail_Catwalk_*`, tetap berhenti di luar `SafeZone`).
  - **Polish Visual QA Runtime:** perbaikan overflow `CentralSignBoard/Label` (2 baris `font_size = 24`), framing `MenuCamera3D` (`(-4.1, 4.9, 9.8)` `fov = 70`), jarak `GameHUD/RadioBanner` (`offset_top = 148`) agar tidak menumpuk `ScorePanel`, tekstur radial lembut pada `BeamDustParticles`, dan pengurangan `normal_scale` plafon.
  - **Verifikasi `v1.2` Fase 2:** `compile_shaders.gd` (`7/7` shader, `0` error), `verify_v12_megamap.gd` OK (lintas lantai `WP_Hallway_N` → `WP_Generator_N` → `WP_Catwalk_Center` → breach `Door_Director` → `WP_Director_Room` → `WP_Hallway_E`), **13/13** tes regresi + 2-instance LAN `verify_slice6_lan.gd` (`HOST_RC=0 CLIENT_RC=0`) lulus. Live `Forward+` Intel UHD 620 (`Tinggi`): `avg 22.4 FPS` (`p50 22 / p90 24`), `gpu_ms 43.8 ms`, `cpu_ms 2.84 ms`, `238` draw calls, `VRAM 517 MiB`, `0` shader/runtime error. Visual QA subagent: **`PASS`** (catatan minor non-blocking: moiré plafon tipis pada sudut dangkal).
- [x] **Fase 3 — *Multi-Shift Escalation (Shift 1–3), Terminal Upgrade, Glowstick (`F`), Radar Loot & Musuh #2 "The Gremlin"* `[DONE]`:**
  - **Multi-Shift (`round_manager.gd`, `game_hud.tscn/.gd`, `level.gd`):** Kontrak 3 Shift (`Shift 1`: kuota `1.0×`, `ShyStalker` saja; `Shift 2`: kuota `1.5×`, `ShyStalker +10%`, `Gremlin` aktif; `Shift 3`: kuota `2.0×`, `HorrorDirector` lebih intens `12–22s`, selesai → `"KONTRAK PROYEK B-04 SELESAI!"` + Funny Titles kumulatif). Kredit antar-shift: `team_credits += 200 + max(0, score - quota)`. Label `SHIFT X/3 | KREDIT: Y` di `GameHUD/ScorePanel`.
  - **Terminal Upgrade (`scenes/ui/upgrade_shop_modal.tscn/.gd` + `UpgradeTerminal` di `LIFT AMAN`):** 4 upgrade tersinkronisasi tim:
    1. *Baterai Lithium* (`300`, 1×): kuras baterai `SharedFlashlight` `-40%` (`0.6×`).
    2. *Sepatu Karet Senyap* (`250`, 1×): radius `NoiseEvent` Heavy Loot turun `50%` (`14.0m → 7.0m`).
    3. *Paket 3× Glowstick / Flare* (`150`, ulang): `InputMap` `throw_flare` (`F`) melempar `scenes/items/glowstick_flare.tscn` (`RigidBody3D`, `OmniLight3D` hijau lembut `shadow_enabled = false`, `range = 5.5m`, `45s`).
    4. *Radar Detektor Loot* (`350`, 1×): indikator HUD `RADAR: X.Xm` + `sfx_radar_beep` makin cepat saat `< 12m` dari Heavy Loot tak terangkut.
  - **Musuh #2 *The Gremlin* (`scenes/enemies/gremlin.tscn/.gd`, `EnemyMultiplayerSpawner`):** `CharacterBody3D` pendek (`~1.05m`, layer `4`, mata kuning menyala, NavMesh 2 lantai, tidak masuk `SafeZone`). FSM server-authoritative: `SCAVENGE_PATROL` → `STEAL` (`5.8 m/s`, prioritas `SharedFlashlight` `WORLD` lalu `LootItem`) → `FLEE_TO_NEST` (`5.4 m/s`, `holder/carrier_peer_id = -1`). Counterplay: dekati `< 2.6m`, sorot senter, atau tekan `E` usir → menjatuhkan item (`sfx_gremlin_drop`) & `PANIC_FLEE` (`6.0s`, `6.2 m/s`).
  - **3 SFX Baru (`assets/audio/sfx/`):** `sfx_gremlin_giggle`, `sfx_gremlin_drop`, `sfx_radar_beep` terdaftar di `AudioManager`.
  - **Verifikasi `v1.2` Fase 3:** `verify_v12_depth.gd` OK (`shifts=1..3 credits=ok shop_4=ok flare=ok radar=ok gremlin=ok`), **14/14** tes regresi + 2-instance LAN `verify_slice6_lan.gd` (`HOST_RC=0 CLIENT_RC=0`) lulus, live `Forward+` `project_run` `0` error.
- [x] **`v1.3` Strike 1 — *Cinematic Immersion & Realism Polish* `[DONE]`:**
  - **Elevator Descent Intro (`3.0s`):** `ElevatorDoorRig` (`DoorLeft`/`DoorRight` + lampu merah `ElevatorDescentLight`) di `facility_map.tscn` & `facility_visuals.gd`, `sfx_elevator_descent.wav` (`3.0s`), kunci kontrol + getar kamera + kedip merah saat Shift 1 mulai, lalu `"ding"` & pintu terbuka otomatis (auto-skip pada headless).
  - **First-Person Hazmat Arms Viewmodel:** `FpRightArm` (bawah `HandPivot`) & `FpLeftSlapArm` (`CapsuleMesh` membulat, lengan hazmat kuning-kotor + sarung tangan karet hitam) terisolasi di visual layer `2` (`cull_mask = 3` hanya untuk kamera lokal, `cast_shadow = OFF`, `_limbs_head_mesh` disembunyikan di FP). Mendukung sway/headbob, animasi tampar (`R`), dan ayun lempar (`RMB`).
  - **Live SubViewport Security CCTV Monitor:** `scenes/items/cctv_monitor.tscn/.gd` (`SubViewport 320×240`, update `15 FPS`, `cctv_scanline.gdshader` `unshaded` `ALBEDO`), dipasang di `LIFT AMAN` (`CctvMonitor_Elevator`) dan `Ruang Pengawas Lantai 2` (`CctvMonitor_Director`). Tekan `E` untuk ganti `CAM-01: ATRIUM` ↔ `CAM-02: LAB B-04`.
  - **Acoustic Reverb Zones:** Bus `SFX_Reverb` (`AudioEffectReverb` → `SFX`) di `default_bus_layout.tres`, `layer_6="audio_zone"` + `area_mask = 32` di `AudioManager` & `SharedFlashlight`, `AtriumReverbZone` (`room_size = 0.85`) dan `TunnelReverbZone` (`room_size = 0.35`).
  - **Downed Bodycam Overlay & Credits Modal:** `BodycamOverlay` (`bodycam_glitch.gdshader`, `"REC ● BODYCAM B-04"` berkedip + timestamp live) saat `is_downed`; tombol `CREDITS` di `MainMenuUI` membuka `CreditsModal` (Tim Proyek B-04, Godot 4.8, Poly Haven CC0, AmbientCG CC0, Google Fonts).
  - **Verifikasi `v1.3` Strike 1:** `compile_shaders.gd` (`9/9` shader, `0` error), `verify_v13_immersion.gd` OK, **`15/15`** tes regresi + 2-instance LAN `verify_slice6_lan.gd` (`HOST_RC=0 CLIENT_RC=0`) lulus. Visual QA live `Forward+` (`v13_cctv_and_arms.png`): **`PASS`** (feed CCTV hijau scanline hidup + `CAM-01: ATRIUM` terbaca + lengan hazmat & sarung tangan membulat memegang senter tanpa klip).
- [x] **`v1.3` Strike 2 — *Custom Karakter, Dossier B-04, Evaluasi HR & UX Polish* `[DONE]`:**
  - **Custom Karakter & Sync LAN (`settings_manager.gd`, `network.gd`, `player.tscn/.gd`):** Profil persisten di `[profile]` `user://settings.cfg` (`player_callsign`, `suit_color_id` `0..5`, `headgear_id` `0..3`, `division_id` `0..3`). Warna jas diterapkan ke avatar 3D & lengan FP (`_fp_suit_mat`), `HeadgearSocket` menampilkan 4 aksesori 3D proporsional (disembunyikan di FP lokal), `DivisionLabel` di bawah `Nickname` rekan LAN, sinkronisasi RPC reliable (`request_sync_profile` / `sync_character_profile` + `player_info` late-join). Fix peer guard di `SpringArmOffset` & `Player._is_local_first_person()` untuk preview `SubViewport` tanpa peer aktif.
  - **Modal `LOKER KRU` (`scenes/ui/character_custom_modal.tscn/.gd`):** Preview 3D `SubViewport` (`own_world_3d = true`, drag-rotate mouse), input Callsign, 6 warna seragam, 4 perlengkapan kepala, 4 divisi operasional, tombol `KARAKTER` di `MainMenuUI`.
  - **Dossier B-04, Evaluasi HR & Ending Bercabang (`round_manager.gd`, `game_hud.tscn/.gd`, `pause_menu_ui.tscn/.gd`, `level.gd`):** Modal `DossierModal` (`Tab` / `PauseMenuUI`) menampilkan 5 arsip Proyek B-04 (`TERBUKA` / `BELUM DITEMUKAN`, counter `X / 5`, teks penuh) tersinkronisasi LAN. Evaluasi HR korporat dingin (`Monopoli Inventaris`, `Karyawan Paling Menguntungkan`, `Risiko Asuransi Tertinggi`, `Pelanggaran Prosedur Suara`, + varian Solo). Ending Shift 3 bercabang: Standard (`SHIFT 03 SELESAI — KONTRAK DIPERPANJANG`) vs Secret 5/5 berkas (`ARSIP B-04 — TRANSAKSI DIBOCORKAN`).
  - **Dynamic Objective Tracker & Fix `ChargingDock`:** Panel `PROTOKOL SHIFT` di kiri atas bawah `ScorePanel` update otomatis 3 tahap (senter → breaker Ruang Server → kuota & ekstraksi). Bracket besi penyangga (`CoilBackplate`, `CoilBracketLower`, `CoilBracketUpper`, `CoilStrutL/R`, collar caps) dipasang pada 2 silinder biru `STASIUN CAS`.
  - **Verifikasi `v1.3` Strike 2:** **`16/16 PASS`** (`15/15` tes headless termasuk `verify_v13_customization_story.gd` + 2-instance LAN `verify_slice6_lan.gd` dengan verifikasi profile & lore sync, `HOST_RC=0 CLIENT_RC=0`, `0` error runtime/script). Visual QA live `Forward+` (`v13_loker_kru.png`, `v13_dossier_b04.png`, `v13_charging_dock.png`).
- [x] **`v2.0` Fase 1 — *Game Feel, Balance Kejam, AI Adaptif, Charging Berisik & Readable Darkness* `[DONE]`** *(branch `overhaul/v2-soul`)*:
  - **Game Feel & Fisika Gerak (`player.gd`, `spring_arm_offset.gd`, `loot_item.gd`):** `NORMAL_SPEED = 3.6`, `SPRINT_SPEED = 6.2`, `JUMP_VELOCITY = 4.2`, inersia `_move(delta)` (`GROUND_ACCEL = 11.0`, `GROUND_DECEL = 14.0`, `AIR_ACCEL = 3.5`), beban Heavy Loot `speed_multiplier = 0.72` + regen stamina `0.5×`, `first_person_fov = 76.0` (sprint `80.5`, heavy `73.5`).
  - **AI *Subjek #09* Adaptif (`shy_stalker.gd/.tscn`):** `SPEED_PATROL = 2.6`, `SPEED_INVESTIGATE = 4.0`, `SPEED_CHASE = 6.5` (`> SPRINT_SPEED`), `SPEED_RETREAT = 6.2`, `BEAM_EXPOSURE_TRIGGER = 0.65s`, `CHASE_LOST_LOS_TIMEOUT = 2.5s` → sisir `_last_seen_player_pos` selama `3.5s`. Adaptasi Cahaya setelah `>= 2` stun dalam `35.0s` (`is_light_adapted` `14.0s`, `is_shielding_beam` `0.55×` speed tanpa stun biasa; replicated).
  - **Emergency Overcharge (`G`), Charging Berisik & LED Beacon (`shared_flashlight.gd/.tscn`, `project.godot`, `game_hud.gd`):** `overcharge_flashlight` (`G`) memicu kilatan UV-B04 `0.35s` (`2.8×` energy) menembus `is_light_adapted`, menguras `35%` baterai + overheat `4.0s` (dingin lebih cepat `1.5s` via `R` Slap-to-Fix; replicated `is_overheated`). Rebalance `BATTERY_DRAIN_RATE = 2.6`, `BATTERY_CHARGE_RATE = 10.0` (`10s` penuh), pulse `NoiseEvent` tiap `2.0s` di `(0.0, 0.5, 11.2)` `r=24.0` `p=2`. `BatteryLedLight` mikro (`omni_range = 0.9`, `0.25`, `shadow_enabled = false`) tetap berkedip redup saat `0%`.
  - **Readable Darkness, Bayangan Prop & Slider Brightness (`level.tscn`, `facility_map.tscn`, `facility_visuals.gd`, `one_flashlight_psx_post.gdshader`, `psx_post_fx.tscn`, `settings_manager.gd`, `options_modal.tscn/.gd`):** `ambient_light_color = (0.20, 0.27, 0.36)`, `ambient_light_energy = 0.22`, `volumetric_fog_density = 0.02`, `vignette_strength = 0.18`. `OmniLight3D` diperketat (`6.5–11.0m`), `ElevatorMainLight` & `HallwayFrontLight` `shadow_enabled = true` pada preset `Tinggi`. `_add_decor_box`/`_cyl` default `cast_shadow = true`; koil amber (`0.40`), intake olive (`0.42`), `mat_srv` (`0.08`). Slider `Kecerahan / Gamma` (`0.75..1.60`, default `1.20`) terhubung live ke `tonemap_exposure`.
  - **Verifikasi `v2.0` Fase 1:** **`17/17 PASS`** (`16/16` single headless termasuk `verify_v20_fase1_feel_ai.gd` + 2-instance LAN `verify_slice6_lan.gd`, `HOST_RC=0 CLIENT_RC=0`, `0` error runtime/script). Visual QA live `Forward+` (`v20_elevator_dock.png`, `v20_atrium_readable.png`): `PASS` pada koil amber/bracket, Readable Darkness, vignette `0.18`, volumetric fog/debu, bayangan/grounding tanpa acne atau light bleed.
- [x] **`v2.0` Fase 2A Part 2 — *Native Rigged FBX Characters (`Subjek #09` + `Hazmat Crew` + `FP Arm`)* `[DONE]`** *(branch `overhaul/v2-soul`, belum di-commit)*:
  - **Aset & PBR:** 10 file `.fbx` Mixamo (`idle`, `walk`, `chase`, `stun`, `attack` untuk *Subjek #09*; `idle`, `walk`, `run`, `crouch_walk`, `downed` untuk *Hazmat Crew*) disalin ke `assets/characters/enemies/subjek_09/` & `assets/characters/player/hazmat_crew/`, 6 tekstur 2K PBR Hunyuan3D diekstrak ke `textures/`, `tmp_refs/.gdignore` ditambahkan. `AnimationLibrary` `.res` (looping/non-looping sesuai spesifikasi) + `StandardMaterial3D` PBR `.tres` dibuat via `build_character_libraries.gd`.
  - **Potongan Lengan FP (`assets/characters/player/hazmat_fp_arms.glb`):** Diekstrak dari `hazmat_crew_clean.glb` dengan spatial vertex welding (UV-seam safe, `2.205` verts, `3.667` faces tertutup penuh + sarung tangan karet).
  - ***Subjek #09* (`shy_stalker.tscn/.gd`):** Primitive mesh/pivot lama diganti `Subjek09Rig` (skala `108.333×` → tinggi `1.95m`, hadap `-Z`, `cast_shadow = ON`), `HeadBoneAttach` pada `mixamorig_Head`, `attack_anim_trigger` replicated LAN, blending `AnimationPlayer` penuh ke FSM (`PATROL`/`INVESTIGATE`/`CHASE`/`STUNNED_SHY`/`RETREAT`/`BREACHING_DOOR`/attack).
  - ***Hazmat Crew* & Loker Kru (`player.tscn/.gd`, `3d_godot_robot.gd`, `settings_manager.gd`, `character_custom_modal.tscn`):** `3DGodotRobot.glb` dihapus total (nol sisa referensi), diganti `HazmatRig` (skala `98.889×` → tinggi `1.78m`, hadap `+Z`, `cast_shadow = ON`), `player.tscn` menyusut dari ~4.835 baris → ~120 baris. 4 preset warna jas industrial muted (`Kuning Karsa`, `Oranye Evakuasi`, `Hijau Biohazard`, `Abu Taktis`) pada grid `2×2`, headgear proporsional skala manusia, animasi `downed` menggantikan hack rotasi `-75°`, dan `FpRightArm`/`FpLeftSlapArm` memakai `hazmat_fp_arms.glb` (layer visual `2`).
  - **Verifikasi:** **`18/18 PASS`** (`verify_v20_fase2a_characters.gd` + 16 tes tunggal berurutan + 2-instance LAN `verify_slice6_lan.gd`, `HOST_RC=0 CLIENT_RC=0`) + live `Forward+` Visual QA.
- [ ] *(Opsional)* 3D Proximity VoIP.
- [ ] Export Windows `.exe` dari Godot 4.8 di CachyOS + smoke test di PC Windows asli.
- [ ] Packaging akhir untuk upload (deadline 8 Jan 2027) & siapkan materi presentasi (11–12 Jan 2027).
