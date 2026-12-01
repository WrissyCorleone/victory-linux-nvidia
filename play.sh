#!/bin/bash
# play.sh: ./run.sh play with the settings measured best on Linux (AMD, Proton). ./play.sh --help explains them.
root=$(dirname "$(readlink -f "$0")")
settings=(
  "CONSOLE=series-s|Series S: ~35 ms/frame, Series X ~50"
  "VICTORY_FIDELITYFX_HOST=1|PC FidelityFX upscaler, not the console's"
  "VICTORY_UNIFIED_VRAM_MB=10240|MiB of title memory in VRAM (ReBAR)"
  "VICTORY_PHYSICAL_TO_CARD=1|card-only physical pages in VRAM (-1.8 ms)"
  "VICTORY_EARLY_ALL=1|pipelines prepared at creation: fewer hitches"
  "VICTORY_FRAME_INTERVAL_MS=33|30 fps cap, even pacing (0: uncapped)"
  "VICTORY_WINDOW=borderless|frameless, covers the primary screen"
  "VICTORY_KBM_PC=1|mouse look: the mouse turns the camera as in a PC game"
  "VICTORY_NATIVE_INPUT=0|run.sh's native keyboard and mouse mode off (mouse look needs it off)"
  "VICTORY_ONE_PAD=1|keyboard, mouse and any pad act as one pad (run.sh: one device each)"
)
usage() {
  cat <<'EOF'
Usage: ./play.sh [--low-vram] [--resolution=WIDTHxHEIGHT] [-h | --help] [VAR=value ...]

Starts the title with ./run.sh play and the settings below. Each VAR=value
argument is passed on after them, so it overrides a setting or adds one.
run.conf is read as for ./run.sh; the arguments win over it.

Options:
  --low-vram    warm recorded pipelines, then use Series S at 1280x720
  --resolution=SIZE
                set output size: 1280x720, 1664x936, 1920x1080,
                2560x1440, or 3840x2160 (overrides --low-vram's 720p)
  -h, --help    print this help and exit

Settings:
EOF
  local s
  for s in "${settings[@]}"; do printf '  %-31s %s\n' "${s%%|*}" "${s#*|}"; done
  cat <<'EOF'

  VICTORY_FIDELITYFX_HOST needs ./setup.sh fsr4 once (FSR 3.1 before RDNA 4,
  FSR 4.1 on RDNA 4); without it the console's upscaler runs translated.
  VICTORY_UNIFIED_VRAM_MB is sized for a 16 GB card; give less on smaller ones.
  Frame generation is not supported by this runtime; it remains disabled.

On by default in the runtime; =0 turns each off:
  VICTORY_QUAD_BRANCHES           quad-wide pixel shader branches under WQM
  VICTORY_PORT_HEAP               mimalloc heap above the title's addresses
  VICTORY_LAZY                    lazy mapping of the title's memory

Playing on a 2560x1440 screen:
  ./play.sh
      Series S output (1080p) scaled to the screen by the borderless
      window: ~35 ms/frame, the softest picture.
  ./play.sh CONSOLE=series-x VICTORY_OUTPUT=2560x1440 \
            VICTORY_RENDER_SCALE=1.0 VICTORY_LEGACY_UI=1
      Series X rendering 1440p, menus laid out for 4K and scaled down:
      ~50 ms/frame, the sharpest picture. A lower render scale is hardly
      faster: the card waits on memory, not on pixels.
  Series S with VICTORY_OUTPUT=2560x1440 does not load yet (a title memory
  pool sized for 1080p runs out).

Frame times: RX 6900 XT, PCIe 3.0, Ryzen 7 5800X3D, open world.

Examples:
  ./play.sh                               play with the settings above
  ./play.sh --low-vram --resolution=1664x936
                                          warm pipelines, then play at 936p
  ./play.sh --resolution=1920x1080       choose 1080p output
  ./play.sh VICTORY_FRAME_INTERVAL_MS=0   uncapped
  ./play.sh VICTORY_WINDOW=               framed window

The first start after a new build or driver checks the shader translations
and makes the pipelines again (a few minutes) before the menus.
EOF
}
low_vram=0
resolution=
overrides=()
for a in "$@"; do
  case "$a" in
    -h|--help) usage; exit 0;;
    --low-vram) low_vram=1;;
    --resolution=*)
      resolution=${a#*=}
      case "$resolution" in
        1280x720|1664x936|1920x1080|2560x1440|3840x2160) ;;
        *)
          echo "play.sh: unsupported resolution: $resolution (./play.sh --help)" >&2
          exit 2
          ;;
      esac
      ;;
    *=*) overrides+=("$a");;
    *) echo "play.sh: not an option or VAR=value: $a (./play.sh --help)" >&2; exit 2;;
  esac
done
profile=("${settings[@]%%|*}")
if (( low_vram )); then
  profile+=(VICTORY_OUTPUT=1280x720 VICTORY_LEGACY_UI=1)
fi
if [[ -n "$resolution" ]]; then
  profile+=("VICTORY_OUTPUT=$resolution")
fi
if (( low_vram )); then
  if ! "$root/run.sh" warm "${profile[@]}" "${overrides[@]}"; then
    echo "play.sh: pipeline warm-up failed; not starting the game" >&2
    exit 1
  fi
  exec "$root/run.sh" play "${profile[@]}" "${overrides[@]}"
fi
exec "$root/run.sh" play "${profile[@]}" "${overrides[@]}"
