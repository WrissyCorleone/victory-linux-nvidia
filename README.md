# VIctory — Linux (AMD, Proton)

A Linux build of [VIctory](https://github.com/Marvisak/VIctory) for running your own dump of an Xbox Series title under **Proton** on an **AMD** card. The title's memory is shared with the GPU instead of copied to it every frame: a patched Mesa RADV maps the same physical pages at the title's addresses and in the card's address space ([docs/unified-memory.md](docs/unified-memory.md)).

**No game files, compiled binaries, saves or proprietary DLLs are included.** Bring your own dump.

## Quick start

Full steps for Debian/Ubuntu, Fedora and Arch: [docs/INSTALL-linux.md](docs/INSTALL-linux.md).

```sh
./setup.sh                                  # SDK, DLLs, patched Mesa and vkd3d-proton, prefix, victory.exe
./setup.sh fsr4                             # optional: the PC FidelityFX upscaler
./setup.sh optiscaler                       # optional: isolated OptiScaler/DLSS test (after fsr4)
echo 'GAME="/path/to/The Game Folder"' > run.conf   # contains a Game EXE and shaders.rpf
./run.sh shaders                            # translate the shaders once, before the first play
./play.sh                                   # play with the recommended settings
./run.sh warm                               # after the first session: prepare the recorded pipelines
```

Requirements:
- An AMD GPU (RDNA 2 or newer) with **Resizable BAR** on. NVIDIA is not supported: the shared memory depends on `patches/mesa.patch`.
- A recent Proton (Proton - Experimental, GE-Proton or proton-cachyos). The bundled DXVK 3.1.1 needs `VK_KHR_load_store_op_none` exposed by Wine's Vulkan bridge; Ubuntu 24.04's Wine 9.0 does not provide it.
- 16 GB of VRAM and 32 GB of RAM recommended.

## Playing

`./play.sh` is `./run.sh play` with the settings measured best: the Series S profile, the PC's FidelityFX upscaler, write-combined title memory in VRAM, a 30 fps cap, a borderless window and mouse look. `./play.sh --help` lists each setting with its reason. Any `VAR=value` argument overrides one; plain `./run.sh play` uses the runtime's own defaults.

Select a supported output resolution directly, or combine it with the lower-
resolution warm-up profile:

```sh
./play.sh --resolution=1920x1080
./play.sh --low-vram --resolution=1664x936
```

`--low-vram` warms recorded pipelines before launch and defaults to 1280x720
output with the existing Series S 2/3 FidelityFX scale and legacy UI layout
(approximately 853x480 internal rendering). `--resolution=...` accepts the
title's listed modes: 1280x720, 1664x936, 1920x1080, 2560x1440 and 3840x2160.
Use `VICTORY_LEGACY_UI=1` as needed for a larger output; Series S at 2560x1440
is known not to load. Lower output resolutions reduce resolution-dependent
render and output buffers, not the title's texture or general memory
allocations. Pipeline preparation may reduce shader-creation hitches, but
doesn't itself reduce steady-state memory use or guarantee 30 fps. The regular
`./play.sh` profile remains unchanged. Explicit `VAR=value` arguments override
these profile settings.

Frame generation is not currently supported: the FidelityFX integration
provides upscaling only and refuses frame-generation effects. The launcher
clears inherited frame-generation environment settings, and the OptiScaler
preset also keeps it off. Enabling it requires implementing and validating
frame-generation support in the runtime first. The 33 ms frame interval caps
native rendered frames; it does not synthesize frames or guarantee a true
30 FPS.

The monitored run used GE-Proton 11-15. If Proton auto-detection does not select that install, set it once in `run.conf`:

```sh
PROTON="$HOME/.steam/debian-installation/compatibilitytools.d/GE-Proton11-15-x86_64"
```

`play.sh` supplied these launcher arguments for the run:

```sh
./play.sh \
  CONSOLE=series-s \
  VICTORY_FIDELITYFX_HOST=1 \
  VICTORY_UNIFIED_VRAM_MB=10240 \
  VICTORY_PHYSICAL_TO_CARD=1 \
  VICTORY_EARLY_ALL=1 \
  VICTORY_FRAME_INTERVAL_MS=33 \
  VICTORY_WINDOW=borderless \
  VICTORY_KBM_PC=1 \
  VICTORY_NATIVE_INPUT=0 \
  VICTORY_ONE_PAD=1
```

The game process receives `run <Game EXE> --execute --console series-s`. The 33 ms interval is a frame-rate cap, not a guarantee of 30 FPS.

On a 2560x1440 screen there are two working choices:

| Command | Picture | Frame time |
|---|---|---|
| `./play.sh` | Series S, 1080p output scaled to the screen | ~35 ms |
| `./play.sh CONSOLE=series-x VICTORY_OUTPUT=2560x1440 VICTORY_RENDER_SCALE=1.0 VICTORY_LEGACY_UI=1` | Series X, native 1440p, UI laid out at 4K and scaled | ~50 ms |

### Measured

Ryzen 7 5800X3D, Radeon RX 6900 XT 16 GB on PCIe 3.0 x16 with Resizable BAR, Mesa 26.3.1 with `patches/mesa.patch`, Proton Experimental with a wineserver that keeps mapped views in a tree; open world from a 70 % save, median over 5-second samples:

| Setup | Median | Notes |
|---|---|---|
| Series S, `./play.sh` settings | 33.5 ms | 34.0 ms before lazy mapping |
| Series X, 2560x1440 native | 50.6 ms | p90 57.7 ms |
| Series X, 2560x1440 upscaled vs native | 55.1 vs 55.3 ms | an earlier build; card time does not follow the pixel count |

On this card the frame waits on memory traffic over PCIe, not on pixels; the console profile matters more than the resolution.

### Experimental NVIDIA check (not a supported target)

Tested on the RTX 3060 Laptop GPU (6 GiB) with GE-Proton 11-15. This used the NVIDIA ICD at 1920x1080, Series S, no host FidelityFX or AMD unified-memory path, bulk pipeline preparation disabled, and uncapped frame timing:

```sh
./run.sh play \
  VK_DRIVER_FILES=/usr/share/vulkan/icd.d/nvidia_icd.json \
  VICTORY_D3D12_ADAPTER=NVIDIA \
  CONSOLE=series-s VICTORY_OUTPUT=1920x1080 \
  VICTORY_FIDELITYFX_HOST=0 VICTORY_UNIFIED_VRAM=0 VICTORY_PHYSICAL_TO_CARD=0 \
  VICTORY_PREPARE_PIPELINES=0 VICTORY_EARLY_ALL=0 VICTORY_FRAME_INTERVAL_MS=0
```

This short run did **not** establish a steady 30 FPS. The frame logger initially showed low-load intervals around 1.2–2.1 ms p50, then a later 5-second window reached 6.0 ms p50, 18.6 ms p90, 110.1 ms p99, with a 17,990 ms maximum; the final two reported frames took 16,111 and 17,301 ms. NVIDIA memory use reached 5.7 of 6 GiB and GPU temperature peaked at 87°C. The scene was not verified as representative gameplay, so the early low medians are not a gameplay benchmark; the cause of the long stalls was not isolated.

### Best recorded long run: 720p with pipeline warm-up (2026-12-01)

The latest `./play.sh --low-vram` session is the best test run recorded so far. It warmed the recorded pipeline set before launching the Series S profile at 1280x720 output, the existing 2/3 FidelityFX scale, legacy UI layout, and 33 ms frame cap. The warm-up loaded about 84,230 pipelines; the runtime later reported 84,321 loaded and 161 newly made.

| Measurement | Result |
|---|---|
| Runtime | About 76 minutes; process ended with status 5 |
| Final reported frame-time window | p50 190.1 ms, p90 200.6 ms, p99 212.6 ms (about 5.3 FPS by p50) |
| Last-minute p50 range | 172.8–221.6 ms (about 4.5–5.8 FPS) |
| Adapter actually selected | Radeon 680M on RADV 26.3.1 (vendor `0x1002`, device `0x1681`); the log labels it `NVIDIA-0` |

The initial loading sample briefly reported 33 ms p50; sustained later frames were much slower, so that startup sample is not a 30 FPS gameplay result. The saved output did not identify why the process ended with status 5. This run did not use the RTX 3060, and there is no matched 1080p run on the same adapter, so it does not establish NVIDIA VRAM savings or prove that 720p improved performance. Pipeline warm-up prepares known pipelines and may avoid shader-creation hitches; it does not by itself reduce the title's steady-state memory use. The 30 FPS cap remains a target, not an achieved rate.

### Experimental OptiScaler DLSS toggle

OptiScaler 0.9.5 can intercept the PC FidelityFX upscaler API used by this runtime and route it to DLSS. This is an experiment, not a supported NVIDIA path. Install the pinned, hash-verified release after `./setup.sh fsr4`. It places the proxy and its configuration beside the VIctory launcher in ignored build output; it does not modify The Game Folder or commit any OptiScaler files. The configuration forces DLSS Super Resolution and disables frame generation.

Use the **same** scene and remaining settings for both runs. For the RTX 3060 test setup:

```sh
./run.sh play \
  VK_DRIVER_FILES=/usr/share/vulkan/icd.d/nvidia_icd.json \
  VICTORY_D3D12_ADAPTER=NVIDIA \
  CONSOLE=series-s VICTORY_OUTPUT=1920x1080 \
  VICTORY_FIDELITYFX_HOST=1 VICTORY_OPTISCALER=0 \
  VICTORY_UNIFIED_VRAM=0 VICTORY_PHYSICAL_TO_CARD=0 \
  VICTORY_PREPARE_PIPELINES=0 VICTORY_EARLY_ALL=0 VICTORY_FRAME_INTERVAL_MS=0

./run.sh play \
  VK_DRIVER_FILES=/usr/share/vulkan/icd.d/nvidia_icd.json \
  VICTORY_D3D12_ADAPTER=NVIDIA \
  CONSOLE=series-s VICTORY_OUTPUT=1920x1080 \
  VICTORY_OPTISCALER=1 \
  VICTORY_UNIFIED_VRAM=0 VICTORY_PHYSICAL_TO_CARD=0 \
  VICTORY_PREPARE_PIPELINES=0 VICTORY_EARLY_ALL=0 VICTORY_FRAME_INTERVAL_MS=0
```

`VICTORY_OPTISCALER=0` forces Wine's built-in WinMM for the baseline; `=1` enables the native OptiScaler proxy and automatically enables the host FFX path. Frame generation remains off in both runs. Check `OptiScaler.log` beside the launcher for FFX input and DLSS initialization; `Insert` opens OptiScaler's overlay and `Page Up` toggles its performance statistics. A launcher-only smoke test confirmed the native proxy loads, but the FFX-to-DLSS dispatch still needs confirmation in a gameplay run. The 30 FPS target is not guaranteed by the frame cap or upscaler.

## Controls

- `F3`: show or hide the VIctory panel. `Shift+F3`: full or compact panel. Held with `F3`: an arrow key moves the panel to that corner, `+` or `-` resizes it, `0` resets its size. Those keys do not reach the title while `F3` is held.
- `Esc`: pause menu. `F2`, `F6` or `` ` ``: free the mouse cursor.
- Mouse look (`./play.sh`, `VICTORY_KBM_PC=1`): a left click into the window captures the mouse, `F2` or `Esc` frees it. The mouse turns the camera as in a PC game: each frame's movement goes through the inverse of the title's stick curve. `VICTORY_MOUSE_SENS` scales it (base 0.065 degrees a pixel).
- Key bindings: `config/native-keys.default.txt` (re-read while playing).

## Settings

Put them in `run.conf` or on the command line (`./run.sh play KEY=VAL`, `./play.sh KEY=VAL`). "Default" is what `./run.sh play` runs with.

| Setting | Default | Effect |
|---|---|---|
| `CONSOLE` | `series-x` | `series-s`: the Series S profile (`./play.sh` uses it) |
| `PROTON` | auto-detected | Proton folder (the one containing `files/bin/wine`) |
| `USE_SYSTEM_WINE` | `0` | `1`: system `wine` instead of Proton |
| `VICTORY_OUTPUT` | `2560x1440` on Series X | output size; unset on Series S, which stops at load at 2560x1440 |
| `VICTORY_RENDER_SCALE` | unset (2/3) | Series X: the title's upscaler's scale, `0.5` to `1.0` |
| `VICTORY_LEGACY_UI` | off | `1`: UI laid out on the 4K stage and scaled to the output |
| `VICTORY_WINDOW` | framed | `borderless`: frameless window over the primary screen |
| `VICTORY_FRAME_INTERVAL_MS` | `0` | frame cap in ms (`33`: 30 fps) |
| `VICTORY_FIDELITYFX_HOST` | off | `1`: the PC's FidelityFX upscaler serves the title's (needs `./setup.sh fsr4`) |
| `VICTORY_OPTISCALER` | `0` | `1`: experimental OptiScaler DLSS output on the NVIDIA test path (needs `./setup.sh fsr4` and `./setup.sh optiscaler`) |
| `VICTORY_FSR_4K` | unset | `performance`, `balanced` or `quality`: FSR to 4K (needs `./setup.sh fsr4`) |
| `VICTORY_UNIFIED_VRAM_MB` | `1024` | MiB of write-combined title memory in VRAM (`0`: no cap; `./play.sh`: `10240`) |
| `VICTORY_PHYSICAL_TO_CARD` | off | `1`: the pool of physical pages the title maps only for the card moves to VRAM (`./play.sh`: on; −1.8 ms a frame measured) |
| `VICTORY_KBM_PC` | off | `1`: mouse look (`./play.sh`: on); needs `VICTORY_NATIVE_INPUT=0` |
| `VICTORY_NATIVE_INPUT` | `1` (`run.sh`) | `1`: keys and mouse feed the title's own keyboard bindings and raw mouse motion turns the camera; `0` with `VICTORY_KBM_PC=1` for mouse look (`./play.sh`) |
| `VICTORY_ONE_PAD` | `0` (`run.sh`) | `1`: the keyboard, the mouse and every pad show as one pad (`./play.sh`); `0`: each pad a device of its own |
| `VICTORY_MOUSE_SENS` | `1` | mouse look sensitivity multiplier |
| `VICTORY_PAD_DEADZONE` | `0` | a dead zone on the pads' sticks, a share of their travel (0 to 1); `0`: only the title's own |
| `VICTORY_LAZY` | on | `0`: map the title's pages whole instead of lazily |
| `VICTORY_PORT_HEAP` | on | `0`: Windows heap instead of mimalloc |
| `VICTORY_QUAD_BRANCHES` | on | `0`: no quad-wide pixel shader branches under WQM |
| `VICTORY_EARLY_ALL` | off | `1`: prepare every pipeline when the title creates it (fewer hitches) |
| `VICTORY_NAN_GUARD` | off | `1`: clamp NaN and infinite pixel colours (re-run `./run.sh shaders`) |
| `VICTORY_EARLY_DEPTH` | off | `1`: early depth test on eligible pixel shaders (re-run `./run.sh shaders`) |
| `VICTORY_TEXTURE_ROOM_PERCENT` | `86` | texture admission ceiling, % of the VRAM budget |
| `VICTORY_AMBIENT_MOST` | `2.2` | most light from diffuse probes with ray tracing off |
| `VICTORY_DSTORAGE_CACHE_MB` | `2048` (`run.sh`) | MiB of the title's decoded file reads kept and copied again when asked for again (`0`: none); about 6,700 a second come from it while the camera turns |
| `VICTORY_RECORDS` | on | `0`: descriptor records off |
| `VICTORY_STAND_IN_REMAKE` | auto | stand-in views made anew, not copied (auto: where the host's views are 64 bytes) |
| `VICTORY_TITLE_WATCHDOG` | off | `1`: the title's hang handlers (a cross-queue wait's and its heartbeat watchdog) stop the run as on the console |
| `VICTORY_SKIP_BINK` | off | `1`: skip the title's movies that play once (logos, intro); `all`: the looping menu backgrounds too (they stay dark) |
| `VICTORY_BVH_BUILDER` | off | `1`: experimental ray tracing |
| `VICTORY_LOOP_CAPS` | off | `<hash>=<cap>[,…]`: a lower loop limit for the named shaders (16 hex digits from the log), e.g. `a1b20bc47e3c9597=512,e8c962358d862e3f=512` for the ray traversal lanes stuck on bad nodes; ray tracing only |
| `VICTORY_SWEEP_SETTLE` | off | `1`: the sweep of idle host objects first waits until the card has run everything sent (the card runs empty every 1.5 s, a long frame each time), as before |
| `VICTORY_PANEL` | `1` | `compact` or `0`: the panel's initial state |
| `SAFE` | `0` | `1`: conservative fallback switches |
| `MUTE` | `0` | `1`: no audio |

The switches of the shared memory are in [docs/unified-memory.md](docs/unified-memory.md#switches).

How frame times, GPU timings (RGP), GPU memory (RMV) and the kernel's GPU scheduler are measured: [docs/profiling.md](docs/profiling.md). Results: [PCIe traffic](docs/pcie-traffic-rgp.md), [where GPU memory lives](docs/gpu-memory-rmv.md), [driving frames](docs/rgp-driving.md), [long frames while streaming](docs/long-frames-trace.md).

## Known issues

- **Series S at 2560x1440.** Series S with `VICTORY_OUTPUT=2560x1440` stops at load: a memory pool of the title's is sized for 1080p. Use Series S at 1920x1080 (scaled by the window) or Series X.
- **`VICTORY_LAZY_CARD=1` is broken**: ground and buildings go missing or black. Off by default.
- **Ray tracing** (`VICTORY_BVH_BUILDER=1`) is experimental and costly; some ray-tracing shaders hang RADV's compiler and are skipped (`warm-bad.txt`).
- **Resolution does not buy speed** on PCIe 3.0: see [Measured](#measured).

## Patches

- `patches/mesa.patch`: Mesa 26.3.1 RADV: title memory mapped at the title's addresses and mirrored for the card (alias map, mirror arena, `HIDDEN`/`REVEAL` for lazy mapping), lazy L2 writeback.
- `patches/vkd3d.patch`: vkd3d-proton: the shader-visible descriptor heap's size without the Resizable-BAR gate.
- `patches/wine.patch`: wineserver mapped-view lookup in a red-black tree (Wine bug 60868), for system Wine only.

Edit under `deps/<name>`, rebuild with `./setup.sh <name>`, save with `tools/patch.sh <name>`.

## Credits

Every change carried here keeps its author in git; ported commits name their source commit in the message.

**Base**
- [Marvisak/VIctory](https://github.com/Marvisak/VIctory) by **Marvisak** and contributors: the runtime, shader translator and HLE, and the upstream fixes named in the code (after VIctory 13091f6e and 4243a96a; upstream pull requests #193, #413, #573, #657, #658, #682 and #3158).
- [lobomfz/VIctory-xmem](https://github.com/lobomfz/VIctory-xmem) by **lobomfz**: the unified-memory architecture and `patches/mesa.patch`, the faces fix, GPU texture copies, prepared pipelines, texture streaming and the mirror arena; later ported here: lazy mapping, quad-wide WQM branches, the export guard rule and the mimalloc heap above the title's addresses.
- [erry/coasting](https://codeberg.org/erry/coasting) by **erry** (commits as eric): the Linux and Proton setup and launcher (Proton detection, x86-64-v3 release build, `WINEFSYNC`, lazy L2 writeback), the TrueType panel, native keyboard and mouse, the VRAM fixes (pool heaps retired, ReBAR cap, eviction from the real budget), the RADV GPUVM fault fix, the black boot window fix, 8 MiB pipeline worker stacks and `warm-bad.txt`, reflection hold, `VICTORY_AMBIENT_BLUE_FILTER` and `VICTORY_AMBIENT_REFLECT_IN`, DirectStorage worker tuning, thin-thread priority and the opt-in `VICTORY_NAN_GUARD` and `VICTORY_EARLY_DEPTH`.

**Pull requests to coasting, carried here**
- #3 by **libs** ([LibsMQG/hle-d3d12-amd](https://github.com/LibsMQG/hle-d3d12-amd)): placed-view shapes keyed without a texture description's filler and the view words the host never reads (the placed-view shape leak). With the fixes it carries: **EatCodeSleep2** (stale descriptors on null CBV writes), **AscilCH** (`v_div_fixup_f32` infinities; fence COM references held in queue waits and signals), **David** (PSV0 semantic names, repeats included), **HailLucifer666** (exact placement page give-back), **avt0m4t** (gamepad state for non-gamepad readings). Ported to coasting by **PRBC**.
- #6 by **PRBC** (PedroRBC): 66 fixes ported from other forks, each naming its source commit:
  - [proneonn/Vertex](https://github.com/proneonn/Vertex): most shader fixes, many from [AnyXboxX](https://github.com/LooperSalty/AnyXboxX) pull requests, with test rows measured by the AnyPS5 project; texture, tile, descriptor, barrier, shader-cache, loader and shadow fixes;
  - [trustno1-coder/VIctory-NVIDIA](https://github.com/trustno1-coder/VIctory-NVIDIA) and [dfmbrollins/victory-linux-nvidia](https://github.com/dfmbrollins/victory-linux-nvidia): format, XMem, HLE, descriptor and shader fixes, with fixes from [fxceless/victory-fork](https://github.com/fxceless/victory-fork), [DexNom/VIctory](https://github.com/DexNom/VIctory), [avatarmanz/VIctory-7900XTX](https://github.com/avatarmanz/VIctory-7900XTX) and [uiliannn/VItoriaBr](https://github.com/uiliannn/VItoriaBr);
  - VIctory-BigCheese, after [rorodev6's AMD megafork](https://github.com/rorodev6/victory-amd-megafork): pipeline-worker and host-list fixes;
  - [maakiopus/Legendary](https://github.com/maakiopus/Legendary), from avatarmanz/VIctory-7900XTX: the hang handler and the pipeline worker watch;
  - libs: frame pacing (`VICTORY_FPS`).
- #2 by **PRBC**: `victory warm` does not count pipelines the host refuses as missing.

**Other ports**
- **v.victory** (Radicle `rad:z3wr7L98eUk2TF6PzAKFBSrsFJPg9`): `VICTORY_LEGACY_UI`, from trustno1-coder/VIctory-NVIDIA 01e35e4 and 0c0d466.
- **Some1sm** ([Some1sm/clankerVI](https://github.com/Some1sm/clankerVI)): `VICTORY_BVH_INPUT_SKIP`, from ZigZagBoi1/ScarlettPort #399.
- **Daniel** ([dfmbrollins](https://github.com/dfmbrollins/victory-linux-nvidia)): `VICTORY_WIDE_WORKERS`.
- **ryuki** ([YukiRyuu/RYUKI-7900XT](https://github.com/YukiRyuu/RYUKI-7900XT)), from Op-lite's OP-lite: the mimalloc build feature.
- **codec-d** (cool_fox fork): two presented planes composed into one image (`VICTORY_PLANES`).
- [PastiiJay/klbf-lab](https://github.com/PastiiJay/klbf-lab) (Op-lite's `VICTORY_PLANE_NOW`): the stale presented plane.
- **Skrills68** ([Skrills68/Valhalla-xmem](https://github.com/Skrills68/Valhalla-xmem) 23c507b25): mouse look (`VICTORY_KBM_PC`), the pad dead zone and scripted keys in release builds.
- [fxceless/victory-fork](https://github.com/fxceless/victory-fork) c36971b2, [DexNom/VIctory](https://github.com/DexNom/VIctory) bc3cd4b0, [Belobug/VIctory-Belobug-AMD](https://github.com/Belobug/VIctory-Belobug-AMD) 18e57db8, victory-amd 4436f8f1: the fixes named after them in the code.
- [XCL](https://github.com/ivall/xcl) by **ivall**: emulation of the console CPU's instructions a PC may lack (`crates/victory-loader/src/console_insn*.rs`; see License).
- [hotdaduska/hotscarlett](https://git.ctag-cf.com/hotdaduska/hotscarlett), [Neptune](https://github.com/zm0kiemedia/Neptune_VI) 25fbf69 and [myokex/victory-amd](https://github.com/myokex/victory-amd) c3723f3: `VICTORY_NAN_GUARD`, `VICTORY_EARLY_DEPTH` and DirectStorage worker tuning, through coasting; proneonn/Vertex: native keyboard and mouse, pool reclamation and VRAM tuning ideas, through coasting.
- Credited by the upstreams above: [avatarmanz](https://github.com/avatarmanz/VIctory-7900XTX), [fxceless](https://github.com/fxceless/victory-fork), [DexNom](https://github.com/DexNom/VIctory), [Belobug](https://github.com/Belobug/VIctory-Belobug-AMD), [FQY55kai](https://github.com/FQY55kai/ZJOU-VICTORY), [myokex](https://github.com/myokex/victory-amd), [triippywhale](https://github.com/triippywhale/VIctory-7900XTX), [trustno1-coder](https://github.com/trustno1-coder/VIctory-NVIDIA), [PastiiJay](https://github.com/PastiiJay/klbf-lab), SmokinDoinkV1, Geckomacabre and cxy0072019-sketch.

**This fork** (zocram4cc): descriptor records fixes (tables the card is not shown copied aside, reclaim and slot hold fixes, write-combined fences), stand-in views remade on RDNA 2, the PC FidelityFX upscaler for the title's own profile, card-copy switches (`VICTORY_GEOMETRY_COPIES`, `VICTORY_UM_BIG_ON_CARD`, `VICTORY_CARD_SEND_HASHED`), read counters, the card's side of lazy mapping shown eagerly, the legacy UI pool sized for the output and for Series S, the borderless window, `play.sh`, the merges and measurements above, and these docs.

## License

GPL-3.0-or-later. See [LICENSE](LICENSE). Exception: `crates/victory-loader/src/console_insn.rs` and `console_insn_decode.rs` are ported from XCL, which is GPL-2.0-only.
