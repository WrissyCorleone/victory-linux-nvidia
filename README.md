# coastingVI | xmem

A Linux AMD unified-memory fork of [VIctory-xmem](https://github.com/lobomfz/VIctory-xmem) (built on [VIctory](https://github.com/Marvisak/VIctory)) tuned for RDNA 4 (RX 9070 XT / Mesa RADV 26.3.1), stability, and clean desktop UX.

A patched RADV driver (`patches/mesa.patch`) maps title graphics memory directly into GPU virtual address space so buffers and textures are read in place instead of copied across PCIe every frame (`0.0 ms` copy-back, `0.1–0.2 MB/frame` buffer copies).

**No game files, saves, or proprietary DLLs are included.** Bring your own dump.

---

## Highlights vs Upstream `VIctory-xmem`

- **RADV GPUVM Fault Fix (`0x887A0005` / `VK_ERROR_DEVICE_LOST`)**:
  - Retires overflow 64 MiB texture pool `ID3D12Heap` blocks asynchronously via `host::retire()` instead of unmapping them synchronously inside `pool::reclaim()`.
  - Keeps empty texture pool blocks mapped up to `93%` VRAM (`SPARE=8`, `REST=5000 ms`) so shaders never fault on recently freed blocks.
  - Raises `bury_lag` (`64 → 128` submissions), caps per-second VRAM sweeps (`128 MiB` at 88–93%, `256 MiB` at >= 93%), and enables `VICTORY_UMA_WORKING_SET=1` + `VICTORY_CARD_ROOM_FOR_BUFFERS=0` so unified-memory buffers don't reserve 1 GiB of fake discrete headroom.
- **Startup Stability & Pipeline Cache Fixes**:
  - Skips hung native pipelines (e.g. RT shaders that hang ACO on RADV) via `warm-bad.txt` with a 45 s per-pipeline timeout.
  - Prevents boot black-screen stack overflows by avoiding synchronous `prepared::at_creation()` compilation on small-stack title worker threads and giving `make.rs` compiler threads 8 MiB stacks.
  - Uses a Linux path for `VKD3D_SHADER_CACHE_PATH` so `vkd3d-proton` does not disable its shader cache.
- **Lighting & Glass Reflection Filtering (RT OFF)**:
  - Adds opaque (`Role::Reflected` / `CS_UpdateHistory`) and glass/transparent (`Role::ReflectedAlpha` / `CS_DeferredFallbacksAlpha_SkyProbe`) reflection history hold passes.
  - Unified magenta / neon-green / electric-blue probe garbage rejection and hyper-saturated firefly suppression in `ambient.rs`.
- **Pacing & CPU Scheduling**:
  - Supports `VICTORY_THIN_PRIORITY` (`-1` below-normal default with `VICTORY_THIN_THREADS=10`) so command-list translation workers do not starve game threads.
- **Desktop UX & Input**:
  - Built-in compact top-right TrueType rounded translucent stats HUD (`coastingVI | xmem`, `F3` hide/show, `Shift+F3` compact/full).
  - Vertex Native KB+M input (`config/native-keys.default.txt`) with Hyprland/Wayland-friendly mouse capture and physical gamepad support.
  - Static window title: `coastingVI | ForAllTheDogs`.
  - Frame Generation strictly disabled (`DISABLE_LSFGVK=1`).

---

## Observed Performance (RX 9070 XT, Linux)

Tested on CachyOS Linux (i7-13700KF 8P+8E, 32 GiB DDR5, RX 9070 XT 16 GB, Mesa 26.3.1 + `patches/mesa.patch`, 1440p native UI, RT OFF, Frame Gen OFF, dense city save):
- **32.5 – 71.7 FPS** (**44.0 FPS** median across city samples; `46.6 fps` @ 4,744 draws, `35.7 fps` @ 7,519 draws).
- **0.0 ms** GPU→CPU copy-back, **1.7–3.6 ms** (`0.1–0.2 MB/f`) buffer copies.

---

## Quick Start

```sh
./setup.sh
echo 'GAME=/path/to/your/dump' > run.conf
./run.sh shaders
./run.sh play
```

`setup.sh` fetches and builds patched Mesa RADV, `vkd3d-proton`, a RB-tree `wineserver` for your installed Wine, the Windows SDK (`xwin`), and `victory.exe`. Saves, caches, and logs stay under `local/`.

### Common Runtime Overrides

Pass `VAR=value` arguments after `./run.sh play` or place them in `run.conf`:

| Setting | Effect |
|---------|--------|
| `VICTORY_OUTPUT=2560x1440` | Render / UI output resolution |
| `VICTORY_FRAME_INTERVAL_MS=33` | Cap frame pacing (~30 FPS for even frametimes; `0` = uncapped) |
| `CONSOLE=series-s` | Series S profile |
| `VICTORY_FSR_4K=performance` | Real AMD FSR 4 upscaling to 4K (after `./setup.sh fsr4`, no Frame Gen) |
| `VICTORY_RECORDS=0` | Fixes main-character face skin (slightly slower) |
| `VICTORY_BVH_BUILDER=1` | Opt-in Ray Tracing |
| `VICTORY_PANEL=compact` / `0` | Start HUD in compact bar mode or disable it (`F3` / `Shift+F3` live) |
| `VICTORY_GPUVM_LINKS=1` | With diag build, log slot/object TSV on GPUVM device loss |
| `SAFE=1` | Conservative fallback switches |
| `MUTE=1` | Disable audio |

---

## Patches

`patches/` contains the isolated driver/runtime patches:
- `patches/mesa.patch` — Mesa 26.3.1 RADV unified-memory alias mapping + mirror arena + lazy L2 writeback
- `patches/vkd3d.patch` — `vkd3d-proton` large descriptor heap enablement
- `patches/wine.patch` — Wine server RB-tree mapped-view lookup (Wine bug 60868)

---

## Credits

Built directly on **[VIctory-xmem](https://github.com/lobomfz/VIctory-xmem)** by **lobomfz**, and **[VIctory](https://github.com/Marvisak/VIctory)** by **Marvisak** and contributors, including:
[avatarmanz](https://github.com/avatarmanz/VIctory-7900XTX),
[fxceless](https://github.com/fxceless/victory-fork),
[DexNom](https://github.com/DexNom/VIctory),
[Belobug](https://github.com/Belobug/VIctory-Belobug-AMD),
[FQY55kai](https://github.com/FQY55kai/ZJOU-VICTORY),
[myokex](https://github.com/myokex/victory-amd),
[triippywhale](https://github.com/triippywhale/VIctory-7900XTX),
[trustno1-coder](https://github.com/trustno1-coder/VIctory-NVIDIA),
[PastiiJay](https://github.com/PastiiJay/klbf-lab),
Geckomacabre, and cxy0072019-sketch.

## License

GPL-3.0-or-later. See [LICENSE](LICENSE).
