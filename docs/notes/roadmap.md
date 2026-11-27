# Roadmap: pixels to ray tracing

A ray tracer is a `shade(x, y, time)` where each pixel asks "what does a line
from my eye through this pixel hit?" Most of the path is the shader steps; the
one new layer is 3D vector maths.

## 0. Fixes to make the window abstraction build

From the review of 2026-11-27. Rebuild after each one.

- [x] Delete the second `State`, `Connection`, `wl`, `xdg` declarations at the
      bottom of `platform_wayland.zig`; delete the unused `callbacks.zig`. Call
      listeners by name (or `Callbacks.x` if grouped in a struct), and use
      `wl`/`present` instead of `T.wl`/`T.present`.
- [ ] `&` only on arguments that should be changed. Never in front of a call
      (`self.conn.deinit()`), in a condition, or before `orelse`.
- [ ] `self: *Self` for every method that changes the struct or hands out
      addresses inside it (`deinit`, `init`, `createWindow`, Window's `init`).
- [ ] Init in place: `pub fn init(self: *Self, ...)` sets `self.* = .{...}`
      first, then registers listeners with `&self.state` and `&self.conn`.
      Never return or copy the struct after that. Merge `createWindow` into
      `init`, read everything from `self` (`self.state.wm_base`, not `wm_base`).
- [ ] `shm`, `pool`, `presenter`, `surface` as plain fields with `= undefined`;
      `State` keeps only what listeners touch. `shm` is `*present.Shm`.
- [ ] Window picks the backend at compile time:
      `switch (@import("builtin").os.tag) { .linux => @import("platform_wayland.zig"), else => @compileError(...) }`
      and stores `backend: Backend`. No `anyopaque`, no `running: *bool`,
      no `setRunnerStatus`. `isRunning()` reads `self.backend.state.running`.
- [ ] Window forwards `init`, `deinit`, `isRunning`, `acquire`, `present`,
      `dispatch`. `main` calls `window.isRunning()`.
- [ ] Each backend defines `Buffer { pixels: []u8, width, height, stride, native }`.
      `acquire` unwraps the pool's optional with `orelse return null`;
      `present` passes `buffer.native`. `dispatch` returns `!void`.
- [ ] `title` and `app_id` are `[:0]const u8` all the way down.
- [ ] Keys: backend collects them (push into the list, clear at the start of
      `dispatch`), `Window.keys()` returns `buf[0..len]`, `main` loops over
      them. Removes the function pointer. (Alternative: callback plus a
      `ctx: *anyopaque`.) `Stack` methods need `pub`.
- [ ] `deinit` returns `void`; remove the dead code after `return` in `init`.
- [ ] `drawPixel` takes `Window.Buffer`, uses `buffer.pixels`, and draws a
      colour that isn't black.
- [ ] Move the "Boilerplate copied from zig-wayland-native" header to
      `platform_wayland.zig`.

## A. Drawing

- [ ] Window abstraction builds, and one visible pixel appears
- [ ] Clear the screen, fill a square, two half-and-half colours
- [ ] A centred square that stays centred on resize
- [ ] A dot moved with the keys, redrawn only when `dirty`

## B. CPU shaders

- [ ] `shade(x, y)` called for every pixel
- [ ] Positions as floats from 0 to 1, shown as a red/green gradient
- [ ] A circle from distance, then a soft edge instead of a hard one
- [ ] Movement, by passing `time`
- [ ] Measure milliseconds per frame at full size
- [ ] Threads (each drawing a strip of rows), then `@Vector`, measured again

## C. 3D vectors

- [ ] `Vec3` with add, scale, dot, length and normalise
- [ ] What dot means in use: how much two directions point the same way.
      Lighting depends on it.

## D. Ray tracing

- [ ] Camera: one ray per pixel, its direction shown as colour (a sky
      gradient). Proves the rays are right.
- [ ] A sphere: does the ray hit it? Flat red on sky. First real milestone.
- [ ] Lighting: surface direction at the hit, dotted with the light
      direction, gives brightness. Now it looks 3D.
- [ ] Several objects and a floor, using the nearest hit
- [ ] Shadows: a second ray towards the light
- [ ] Reflections: the ray bounces and asks again

## E. Beyond (optional)

- [ ] Soft light and random bounces, averaged over frames (path tracing)
- [ ] Ray marching with distance functions (Shadertoy style)

## Notes

- Render small (around 320x180) and scale up. A CPU gets slow fast at full
  size, which is why measuring in B comes first.
- *Ray Tracing in One Weekend* builds part D step by step. It writes an image
  file; draw into the window instead.
