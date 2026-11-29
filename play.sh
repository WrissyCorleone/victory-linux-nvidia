#!/bin/bash
# play.sh: plays the title with the settings measured best on Linux (AMD, Proton): `./run.sh play` with them.
# ./play.sh --help explains each one and the 1440p choices.
root=$(dirname "$(readlink -f "$0")")
case "${1:-}" in -h|--help) cat <<'EOF'
usage: ./play.sh [VAR=value ...]

Plays the title (./run.sh play) with these settings; any VAR=value given
after them overrides one (e.g. ./play.sh VICTORY_FRAME_INTERVAL_MS=0).

  CONSOLE=series-s
      The Series S profile: much lighter on the card than Series X (about
      35 ms a frame against 50 ms at 1440p on an RX 6900 XT, PCIe 3.0).
  VICTORY_FIDELITYFX_HOST=1
      The title's FidelityFX upscaler served by the PC's (FSR 3.1 before
      RDNA 4, FSR 4.1 on RDNA 4): faster than the console's translated FSR.
      Needs ./setup.sh fsr4 once (deps/fsr4); without it the console's runs.
  VICTORY_UNIFIED_VRAM_MB=10240
      Up to 10 GiB of the title's write-combined memory in video memory
      (Resizable BAR needed). For a 16 GB card; use less on smaller ones.
  VICTORY_REC_BOUNDS=0
      Fixes broken faces in close-up cutscenes (a bounds check that zeroed
      bone data).
  VICTORY_EARLY_ALL=1
      Prepares every pipeline the title creates at once: about half the
      frames over 100 ms while driving into new areas.
  VICTORY_FRAME_INTERVAL_MS=33
      Caps the frame rate at 30 fps for even pacing (0: uncapped).
  VICTORY_WINDOW=borderless
      The window covers the primary screen without frame or title bar, and
      the picture is scaled to it (unset: a framed window).

On by default in the runtime, switches to turn them off:
  VICTORY_QUAD_BRANCHES=0   quad-wide branches of pixel shaders (correct
                            texture levels at cut-out edges) off
  VICTORY_PORT_HEAP=0       the mimalloc heap off
  VICTORY_LAZY=0            lazy mapping of the title's pages off

Playing at 1440p (a 2560x1440 screen):
  ./play.sh
      Series S at its own 1080p output, scaled to the screen by the
      borderless window: about 35 ms; the softest picture.
  ./play.sh CONSOLE=series-x VICTORY_OUTPUT=2560x1440 VICTORY_RENDER_SCALE=1.0 VICTORY_LEGACY_UI=1
      Series X rendering 1440p natively, menus and HUD laid out for 4K and
      scaled down (VICTORY_LEGACY_UI): about 50 ms; the sharpest picture.
      A lower VICTORY_RENDER_SCALE renders fewer pixels but is hardly faster:
      the card waits on memory, not on pixels.
  Series S with a 1440p output (VICTORY_OUTPUT=2560x1440 on Series S) does
  not load yet: the title runs out of a memory pool sized for 1080p.

First start after a new build or driver: the shader translations are checked
and the pipelines made again (a few minutes), before the menus.
EOF
exit 0;; esac
exec "$root/run.sh" play CONSOLE=series-s VICTORY_FIDELITYFX_HOST=1 VICTORY_UNIFIED_VRAM_MB=10240 \
  VICTORY_REC_BOUNDS=0 VICTORY_EARLY_ALL=1 VICTORY_FRAME_INTERVAL_MS=33 VICTORY_WINDOW=borderless "$@"
