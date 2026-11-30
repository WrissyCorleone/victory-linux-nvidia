# Profiling

How the measurements in [pcie-traffic-rgp.md](pcie-traffic-rgp.md) and [gpu-memory-rmv.md](gpu-memory-rmv.md) were taken, so that they can be taken again. All of it on Linux with the patched RADV (`./setup.sh mesa`); the tools are AMD's Radeon Developer Tool Suite (RGP, RMV).

## Frame times in the log

Every 5 seconds the runtime logs a frame line (`victory_gpu::host`, info): averages of the frames since the last line. Averages hide hitches, so each frame line is followed by one for the frames themselves:

```
frame times over the line: 152 frames, p50 32.1 ms, p90 38.0, p99 64.0, most 65.4; 4 of 50 ms or more, 0 of 100 ms or more
```

For comparisons, use the same build, the same save and scene, and runs back to back; repeat the control. A scripted walk (diagnostics builds: `VICTORY_KEYS=<from>-<to>:W` holds a key for that time; see `gameinput.rs`) gives a repeatable moving scene, which a standing one does not: hitches come with movement.

## Timeline of a few frames

`VICTORY_TIMELINE=<s>[+<s>..],<frames>,<file>` (diagnostics builds) records from the first present after each time: every span of ours, every wait and what woke it, slow kernel calls and the card's submissions. It writes a Chrome/Perfetto trace and a text summary with the chain of work and waits each present came out of. A window holds at most 60 frames, and writing one takes seconds, so windows at fixed times miss rare hitches. For those, add `VICTORY_TIMELINE_LONG=<ms>[,<files>]`: from the first time on, windows of `<frames>` are recorded one after another and only those holding a frame of `<ms>` or more are written (at most `<files>`, 5), with the second they ended at in the file name. The recording itself slows frames (every wait is wrapped, the title's submitting threads are sampled every quarter millisecond), so use it to see what a long frame is made of, not to count them.

## RGP (where the card's time goes)

1. **Power state.** RADV cancels a capture unless the card is at `profile_peak`: `echo profile_peak > /sys/class/drm/card<N>/device/power_dpm_force_performance_level` (root). Tools that manage the power level (CoreCtrl) set it back within seconds; close them for the capture, and set `auto` again after.
2. **Pipelines.** In trace mode the driver builds pipelines differently: warm once with `MESA_VK_TRACE=rgp`, and play with `VICTORY_PREPARE_PIPELINES=0`.
3. **Capture.** `MESA_VK_TRACE=rgp MESA_VK_TRACE_TRIGGER=<file>`; touching the file captures the next frame. RADV writes `<process>_<date>_frame<N>.rgp` to `/tmp` (0.4-0.5 GB each here; `/tmp` may be memory).
4. **Reading.** Events > Wavefront occupancy has the memory counters (fetch, local video memory, write, **PCIe bytes**). Dragging a time range and hovering that row gives the counters summed over the range; the frame's PCIe bytes are the whole range. Splitting the frame into narrow ranges gives PCIe bytes over time; the event timeline above it says what ran then.

Both trace buffers (thread trace and counter samples) are in VRAM (`radv_sqtt_init_bo`, `radv_spm_init_bo`), so the capture adds no PCIe traffic of its own during the frame.

Reported elsewhere (lobomfz/VIctory-xmem issue #14): when the runtime's own Vulkan device takes the profiling state first, the second device can fail to be made (`failed to set new pstate (-16)`). Not seen on the reference box.

## RMV (where memory lives)

1. **Kernel tracing.** RADV records the card's page-table events through a tracefs instance it expects to find: `/sys/kernel/tracing/instances/amd_rmv`, which only root can make. For the capture:

   ```
   sudo mkdir /sys/kernel/tracing/instances/amd_rmv
   sudo chmod o+x /sys/kernel/tracing /sys/kernel/tracing/instances
   sudo chmod -R a+rwX /sys/kernel/tracing/instances/amd_rmv
   ```

   and after it, `sudo rmdir /sys/kernel/tracing/instances/amd_rmv` and `sudo chmod o-x /sys/kernel/tracing /sys/kernel/tracing/instances`. Without it the log says `radv: Couldn't initialize memory tracing: Can't access the tracing instance directory (Permission denied)` and no file is written.
2. **Capture.** `MESA_VK_TRACE=rmv MESA_VK_TRACE_TRIGGER=<file>`; touching the file writes every memory event since the device was made to `/tmp/<process>_<date>.rmv` (166 MB after some minutes in the open world). Writing it takes a while: keep the title running a minute or two after the trigger, until `RMV capture saved to` is logged.
3. **Reading.** In RMV, a snapshot at the end of the trace lists every allocation and resource with the heap it was asked for and the heap it is in (VRAM, invisible VRAM, system memory).
