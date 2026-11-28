# coastingVI | xmem

A Linux AMD unified-memory fork of [VIctory-xmem](https://github.com/lobomfz/VIctory-xmem) (built on [VIctory](https://github.com/Marvisak/VIctory)), tuned for RDNA 4 (RX 9070 XT / Mesa RADV 26.3.1), VRAM headroom, streaming stability, and desktop UX.

A patched RADV driver (`patches/mesa.patch`) maps title graphics memory directly into GPU virtual address space so buffers and textures are read in place instead of copied across PCIe every frame (`0.0 ms` GPU→CPU copy-back, `0.1–0.2 MB/frame` buffer copies).

**No game files, saves, or proprietary DLLs are included.** Bring your own dump.

---

## Test Machine & Observed Performance

### Test Hardware
| Component | Specification |
|-----------|---------------|
| **OS / Kernel** | CachyOS Linux (`7.3.5-2-cachyos`) |
| **CPU** | Intel Core i7-13700KF (16 cores / 16 threads, HT off — 8P + 8E) |
| **RAM** | 32 GiB DDR5 (31 GiB usable) |
| **GPU** | AMD Radeon RX 9070 XT 16 GB (RDNA 4 / `GFX1201`, ReBAR enabled) |
| **Graphics Stack** | Patched Mesa RADV `26.3.1` (`patches/mesa.patch`), `vkd3d-proton`, RB-tree patched `wineserver` (`patches/wine.patch`) |
| **Test Settings** | `2560x1440` native UI (`VICTORY_OUTPUT=2560x1440`), Xbox Series X profile, RT OFF, Frame Gen OFF, `VICTORY_NAN_GUARD=1 VICTORY_EARLY_DEPTH=1`, dense city save |

### Measured Results (Dense City Gameplay)
- **Median FPS**: **39.5 FPS** (`N=52` logged intervals: **min 26.4**, **p10 33.8**, **median 39.5**, **p90 46.2**, **max 124.2 FPS**; separate `N=34` run: **37.6 FPS** median, **27.9** p10, **67.4** p90).
- **VRAM Usage**: **12.0 – 12.3 GiB / 15.4 GiB** (~78–80% steady state, >3 GiB headroom, **0** texture `no-room` streaming stalls, **0** crashes / GPUVM faults).
- **Unified Memory Overhead**: **0.0 ms** GPU→CPU copy-back, **0.1–0.2 MB/frame** buffer copies.

---

## Highlights vs Upstream `VIctory-xmem`

- **VRAM Budget & Streaming Deadlock Fixes**:
  - Caps ReBAR unified-memory VRAM reservation via `VICTORY_UNIFIED_VRAM_MB=1024` (down from unbounded ~2.3 GiB); excess pools spill cleanly into zero-copy unified RAM.
  - Always reclaims empty 64 MiB texture & staging pool heaps once a second inside `pool::room()` (even with `VICTORY_RESIDENCY=0`), retiring GPU heaps asynchronously via `host::retire()` (`SPARE=2`, `SPARE_KEPT=6` / 384 MiB, `VICTORY_RIPE_BLOCKS=2`, `VICTORY_TEXTURE_POOL_SPARES` override).
  - Drives texture eviction (`vram_keep`) from **real DXGI committed VRAM** instead of subtracting fragmented pool holes, with smooth stepped thresholds (**80–86%** → 76%, **86–92%** → 78%, **≥92%** → 80%) sitting strictly *below* the **86%** admission line (`VICTORY_TEXTURE_ROOM_PERCENT=86`, hard 92% ceiling) so streaming never deadlocks.
  - Releases unused render-target VRAM reserve after 20 s (`VICTORY_CARD_ROOM_FOR_TARGETS_SETTLE_MS=20000`) and accounts for unified buffers (`VICTORY_UMA_WORKING_SET=1`, `VICTORY_CARD_ROOM_FOR_BUFFERS=0`).
  - Logs live `pool / staging / vram / shared MB` on periodic runtime status lines.
- **RADV GPUVM Fault Fix (`0x887A0005` / `VK_ERROR_DEVICE_LOST`) & Boot Fixes**:
  - Retires overflow texture pool heaps and empty tile heaps asynchronously via `host::retire()` (`REST=5000 ms`, `bury_lag=128`).
  - Paints title and fallback windows black before the first DXGI present (`GCLP_HBRBACKGROUND` + `WM_ERASEBKGND`) to eliminate the blinding white boot flash under Wine.
  - Skips hung native pipelines (e.g., RT shaders that hang ACO on RADV) via `warm-bad.txt` with a 45 s per-pipeline timeout, avoids compiling pipelines on tiny-stack title threads, and gives compiler workers 8 MiB stacks.
  - Keeps `VKD3D_SHADER_CACHE_PATH` on a Linux path so `vkd3d-proton` retains its shader cache.
- **Lighting, Reflections & Opt-In Shader Guards (RT OFF)**:
  - Adds opaque (`Role::Reflected` / `CS_UpdateHistory`), glass/transparent (`Role::ReflectedAlpha` / `CS_DeferredFallbacksAlpha_SkyProbe`), and named reflection resolve (`VICTORY_AMBIENT_REFLECT_IN=CS_TemporalResolve2_Opaque,CS_TemporalResolve1_Alpha`) hold/clamp passes.
  - Adds `VICTORY_AMBIENT_BLUE_FILTER=1` (rejects excess blue probe noise alongside magenta/neon-green garbage probes) and `VICTORY_AMBIENT_MOST=2.2` (tightens non-RT diffuse probe upper bound from 4× to 2.2×).
  - Ports opt-in `VICTORY_NAN_GUARD=1` (Neptune `25fbf69`, clamps NaN/±Inf pixel float colour exports) and `VICTORY_EARLY_DEPTH=1` (myokex `c3723f3`, emits `ForceEarlyDepthStencil`) with isolated shader cache keys.
- **CPU Scheduling, DirectStorage & Desktop UX**:
  - Runs command-list translation workers (`VICTORY_THIN_THREADS=10`, `VICTORY_THIN_PRIORITY=-1`) and DirectStorage decompression workers (`VICTORY_DSTORAGE_WORKERS=8`, `VICTORY_DSTORAGE_PRIORITY=-1`) at below-normal priority so streaming does not starve frame threads.
  - Built-in compact top-right TrueType rounded translucent stats HUD (`coastingVI | xmem`, `F3` hide/show, `Shift+F3` compact/full).
  - Vertex Native KB+M input (`config/native-keys.default.txt`) with Wayland/Hyprland-friendly mouse capture and physical gamepad support.
  - Static window title: `coastingVI | ForAllTheDogs`.
  - Frame Generation strictly disabled (`DISABLE_LSFGVK=1`).

---

## Setup & Usage Instructions

### 1. Prerequisites
- **Hardware**: AMD Radeon GPU (RDNA 2/3/4 recommended) with **Resizable BAR (ReBAR / Above 4G Decoding)** enabled in BIOS and ≥16 GB VRAM / 32 GB RAM recommended.
- **System tools** (checked automatically by `setup.sh`):
  `git`, `curl`, `unzip`, `tar`, `xz`, `python3`, `ninja`, `glslangValidator`, `clang-cl`, `lld-link`, `llvm-lib`, `x86_64-w64-mingw32-gcc`, `x86_64-w64-mingw32-strip`, `widl`, `cargo`, `rustup`, `wine`, `wineboot`, `make`, `flex`, `bison`, `systemd-run`, `unshare`.

  Example on Arch / CachyOS:
  ```sh
  sudo pacman -S --needed git curl unzip tar xz python ninja glslang clang lld llvm \
    mingw-w64-gcc mingw-w64-tools rustup wine make flex bison util-linux
  ```

### 2. Build Isolated Dependencies & Runtime
```sh
git clone <your-repo-url> coastingVI-xmem
cd coastingVI-xmem
./setup.sh
```
`setup.sh` fetches and builds patched Mesa RADV (`26.3.1`), `vkd3d-proton`, an RB-tree `wineserver` matching your installed Wine, the Windows SDK (`xwin`), a clean isolated Wine prefix, and `victory.exe` (`diag` profile by default). Everything stays self-contained under `deps/` and `local/` — your system Mesa and system Wine are not modified.

*(Optional — faster optimized release binary):*
```sh
./build.sh build --release
```
Then add `EXE="$PWD/target/x86_64-pc-windows-msvc/release/victory.exe"` to `run.conf`.

### 3. Point to Your Game Dump
```sh
echo 'GAME=/path/to/your/dump' > run.conf
```
Your dump directory should contain `game_scarlett_master.exe` and `shaders.rpf`. Saves, caches, and logs are stored under `local/`.

### 4. Pre-translate Shaders & Launch
**Standard launch:**
```sh
./run.sh shaders
./run.sh play
```

**Recommended — with NaN guard + Early Depth shader fixes** (uses an isolated shader cache key so it won't collide with the baseline cache):
```sh
./run.sh shaders VICTORY_NAN_GUARD=1 VICTORY_EARLY_DEPTH=1
./run.sh play VICTORY_NAN_GUARD=1 VICTORY_EARLY_DEPTH=1
```
*(You can also put `VICTORY_NAN_GUARD=1` and `VICTORY_EARLY_DEPTH=1` directly into `run.conf`.)*

**Optional — warm previously seen pipelines** (reduces in-game compile hitching after your first session):
```sh
./run.sh warm
```

**Optional — real AMD FSR 4 upscaling** (no Frame Gen):
```sh
./setup.sh fsr4
./run.sh play VICTORY_FSR_4K=performance   # or balanced / quality
```

### 5. Controls & HUD Shortcuts
- **`F3`**: Show / hide the built-in `coastingVI | xmem` HUD
- **`Shift+F3`**: Toggle full / compact HUD bar
- **`Esc`**: Pause menu
- **`F2` / `F6` / `` ` ``**: Unlock mouse cursor
- Edit `config/native-keys.default.txt` to customize PC key bindings.

### Common Runtime Overrides
Pass `VAR=value` after `./run.sh play` or place them in `run.conf`:

| Setting | Default | Effect |
|---------|---------|--------|
| `VICTORY_OUTPUT` | `2560x1440` | Render / UI output resolution |
| `VICTORY_FRAME_INTERVAL_MS` | `0` | Frame pacing cap in ms (`33` ≈ 30 FPS for steadier frametimes; `0` = uncapped) |
| `VICTORY_NAN_GUARD` | `0` | `1` clamps NaN/±Inf pixel colour exports (run `shaders` with it first) |
| `VICTORY_EARLY_DEPTH` | `0` | `1` enables `ForceEarlyDepthStencil` on eligible pixel shaders (run `shaders` with it first) |
| `VICTORY_UNIFIED_VRAM_MB` | `1024` | Max MiB of unified memory placed in ReBAR VRAM (`0` = unlimited) |
| `VICTORY_TEXTURE_ROOM_PERCENT` | `86` | Texture admission ceiling (% of DXGI VRAM budget) |
| `VICTORY_AMBIENT_MOST` | `2.2` | Max multiplier for RT-off diffuse probe leftover light (`4.0` = upstream) |
| `CONSOLE` | `series-x` | `series-s` for lighter Series S profile |
| `VICTORY_FSR_4K` | unset | `performance` / `balanced` / `quality` (requires `./setup.sh fsr4`, Frame Gen stays OFF) |
| `VICTORY_RECORDS` | `1` | `0` fixes main-character face skin artifact (slightly slower) |
| `VICTORY_BVH_BUILDER` | `0` | `1` enables experimental Ray Tracing |
| `VICTORY_PANEL` | `1` | `compact` or `0` to change initial HUD state |
| `VICTORY_GPUVM_LINKS` | `0` | `1` (with `diag` build) dumps slot/object TSV on GPUVM device loss |
| `SAFE` | `0` | `1` enables conservative fallback switches |
| `MUTE` | `0` | `1` disables audio |

---

## Current Known Issues

- **Texture streaming pop-in & ground flickering**: Rapid camera movement and high-speed driving can still exhibit texture pop-in and occasional ground texture flickering while mip levels stream in.
- **Short-range / player-following shadows (RT OFF)**: With ray tracing disabled (`VICTORY_BVH_BUILDER=0`), shadows render within a limited radius around the player and pop in as you move rather than covering full world distance.
- **Building reflections & lighting flicker (RT OFF)**: Some building windows, glossy surfaces, and indirect lights still flicker in color or brightness without RT. Enabling `VICTORY_NAN_GUARD=1 VICTORY_EARLY_DEPTH=1` along with the blue/reflection clamps improves this, but does not eliminate all artifacts.
- **Frametime dips while driving fast**: Dense city intersections and fast vehicle traversal can still dip below 30 FPS due to draw-count spikes and CPU command-list/streaming load. Setting `VICTORY_FRAME_INTERVAL_MS=33` helps keep pacing more consistent.
- **`VICTORY_LEVELS_ON_DEMAND=1` crashes on RADV + xmem**: Sparse tiled reserved textures (`CreateReservedResource` / `UpdateTileMappings`) overflow `radv/amdgpu` command-submission memory (`Not enough memory for command submission.` / `0x887A0005`) during loading. Keep `VICTORY_LEVELS_ON_DEMAND=0` (default).
- **Main-character face skin artifact with `VICTORY_RECORDS=1`**: Workaround: pass `VICTORY_RECORDS=0` at a slight FPS cost.
- **Ray Tracing (`VICTORY_BVH_BUILDER=1`)**: Experimental; heavy GPU cost and ~40 RT shaders hang ACO compilation on RADV (automatically skipped via `warm-bad.txt`).

---

## Patches

`patches/` contains the isolated driver/runtime patches:
- `patches/mesa.patch` — Mesa 26.3.1 RADV unified-memory alias mapping + mirror arena + lazy L2 writeback
- `patches/vkd3d.patch` — `vkd3d-proton` large descriptor heap enablement
- `patches/wine.patch` — Wine server RB-tree mapped-view lookup (Wine bug 60868)

---

## Credits

Built directly on **[VIctory-xmem](https://github.com/lobomfz/VIctory-xmem)** by **lobomfz**, and **[VIctory](https://github.com/Marvisak/VIctory)** by **Marvisak** and contributors, incorporating ideas and fixes from across the community:
- [lobomfz/VIctory-xmem](https://github.com/lobomfz/VIctory-xmem) (unified-memory RADV architecture)
- [Marvisak/VIctory](https://github.com/Marvisak/VIctory) (core translator & HLE runtime)
- [proneonn/Vertex](https://github.com/proneonn/Vertex) (Native KB+M, pool reclamation & VRAM tuning ideas)
- [hotdaduska/hotscarlett](https://git.ctag-cf.com/hotdaduska/hotscarlett) (`VICTORY_NAN_GUARD`, `VICTORY_EARLY_DEPTH`, DirectStorage worker tuning)
- [Belobug](https://github.com/Belobug/VIctory-Belobug-AMD), [myokex](https://github.com/myokex/victory-amd), [PastiiJay/klbf-lab](https://github.com/PastiiJay/klbf-lab), [avatarmanz](https://github.com/avatarmanz/VIctory-7900XTX), [fxceless](https://github.com/fxceless/victory-fork), [DexNom](https://github.com/DexNom/VIctory), [FQY55kai](https://github.com/FQY55kai/ZJOU-VICTORY), [triippywhale](https://github.com/triippywhale/VIctory-7900XTX), [trustno1-coder](https://github.com/trustno1-coder/VIctory-NVIDIA), Neptune, SmokinDoinkV1, Geckomacabre, and cxy0072019-sketch.

## License

GPL-3.0-or-later. See [LICENSE](LICENSE).
