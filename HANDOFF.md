# Handoff: cpushaders

Last updated 2026-11-26.

## Goal

Learn CPU shaders in Zig: a function `(x, y, time) -> color` run for every
pixel of a framebuffer, drawn into a Wayland window. This is a learning
project and also the first piece of a planned from-scratch, CPU-rendered GUI
framework. The CPU route is deliberate: it should stay smooth while a game
holds the GPU, and it avoids depending on scarce VRAM.

No spec has been written yet. The first sprint's spec gets drafted and
finalized before it starts.

**Current focus: learning how drawing works, by hand, from the very bottom.**
Wayland is parked. Shaders are the destination, not the current step.

## Where to resume

`draw` in `src/main.zig` is empty (a black window). The next step is to **put
one pixel on screen**, then a 10x10 square. Written by the author, not the
agent.

```zig
fn putPixel(buffer: *T.present.Buffer, x: usize, y: usize, color: u32) void {
    if (x >= buffer.width or y >= buffer.height) return;

    const arr: []align(1) u32 = @ptrCast(buffer.pixels());
    const row_len = buffer.stride / 4; // row length in pixels, padding included
    arr[y * row_len + x] = color;
}
```

After that, roughly in order: half and half colours, a centred square that
stays centred on resize, the moving dot with keys, a fading trail, Doom fire,
then `shade(x, y, time)`, threads and `@Vector`, and measuring.

## What has clicked, and what has not

Clicked:

- A pixel is 4 bytes, one per channel. A buffer means whatever writer and
  reader agree on (`xrgb8888`, `0x00RRGGBB`).
- Memory is one line. A grid is arithmetic on top of it. A 2D array is the
  compiler doing `y * width + x`.
- **Stride: width is how far you may go in a row, stride is how far you jump
  to the next one.** `y * width + x` only fails when the two differ (padding,
  or drawing into part of a bigger buffer). This framing is what made it land.
- Shift, OR and mask for packing channels. `uint8_t` wraps on overflow.

Still shaky:

- Seeing byte numbering under the grid, and the one-line row slice with
  `@ptrCast`. Splitting it into named steps helps.
- Why padding exists (there is a TODO about it in `src/main.zig`).
- Shader ideas beyond "ask each pixel for its colour".
- The pool hands out up to three buffers, so an acquired buffer is not
  necessarily the last frame. Either repaint everything from state, or draw
  into an own array and copy it in.

Notes: `docs/notes/graphics.md` and `docs/notes/wayland.md`.

## State of the code

- Zig 0.17.1. `zig build` succeeds. **Nothing committed yet.**
- `src/main.zig`: connect, bind, create window, frame loop with `dispatch`.
  Starts at a requested 1920x1080. The `Width/Height` log runs before the
  first `configure`, so it prints the requested size, not the granted one.
- `src/window.zig`, `src/callbacks.zig`, `src/types.zig`: Wayland setup,
  listeners and shared types.
- Keyboard works through `wl_seat`. Esc quits. Key codes are Linux input
  codes, and key repeat is not handled.
- `src/root.zig` is still the `zig init` sample, and the `cpushaders` and `Io`
  imports in `main.zig` are unused.
- The header comment in `src/window.zig` contains a local path. Replace it
  with the upstream project name before the first commit.
- The "State of the code" section in `CLAUDE.md` is out of date.

## Decisions

- **Stay on `zig-wayland-native`** (pinned to commit `3348c3a`,
  `wayland-0.2.0`). Shared memory means no GPU context in our process.
- **No SDL3 for this project.** The Zig package failed to fetch FreeType, and
  a small C experiment outside this repo showed SDL3 holding VRAM: 26 MiB with
  the OpenGL renderer, 31 MiB with the software renderer.

## How the frame loop works

1. Connect to the compositor.
2. Read the registry and bind `wl_compositor`, `wl_shm`, `wl_seat` and
   `xdg_wm_base`. A `roundtrip` waits for the answers.
3. Create shared memory (`present.Shm`) and a `BufferPool`.
4. Create a surface, give it the `xdg_toplevel` role, send an empty commit.
5. Wait for the first `configure` and acknowledge it.
6. Each frame: when `presenter.ready()`, `acquire` a free buffer, `draw`,
   `present`.
7. `dispatch` flushes, blocks until events arrive and runs the listeners.

Rows start at `y * buffer.stride` bytes. This library only rounds rows up to 4
bytes, so for `xrgb8888` the stride equals `width * 4`.

## Design notes to carry over from the TUI work

These came out of porting tuilip to Rust and apply to the GUI framework:

- **Placement is separate from drawing.** The canvas, or the container, works
  out the origin. A widget draws in local coordinates starting at `(0, 0)`.
- **A `Surface` view holds the index math.** It bundles the buffer slice, the
  stride, the origin and the clip size. Its `put(x, y, value)` adds the
  origin, clips or rejects anything outside, and computes the index. It is
  the only place `y * stride + x` lives.
- **Widgets report `size()`.** That size drives alignment and the
  all-or-nothing bounds check before drawing.
- **Redraw every frame instead of erasing.** Clear, draw the tree, present.
  Later, skip frames where nothing changed and add damage tracking.
- **Widget tree nodes need stable addresses.** Don't hand out pointers into an
  `ArrayList` that can grow. Allocate nodes separately, or use indices.
- **Raw-mode lesson from tuilip.** `tcsetattr(.FLUSH)` discards keys pressed
  during startup. Use `.NOW` if early input should count.

## Measuring (later)

Define the metric before claiming speed: time per frame at the monitor's
resolution, idle CPU, memory, launch to first frame. Run binaries directly,
not through `zig build run`, which adds about 60 ms per launch.
