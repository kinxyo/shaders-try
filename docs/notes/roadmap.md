# Roadmap: pixels to ray tracing

A ray tracer is a `shade(x, y, time)` where each pixel asks "what does a line
from my eye through this pixel hit?" Most of the path is the shader steps; the
one new layer is 3D vector maths.

## 0. Fixes to make the window abstraction build

From the review of 2026-11-27. Builds as of 2026-11-28.

- [x] Delete the second `State`, `Connection`, `wl`, `xdg` declarations at the
      bottom of `platform_wayland.zig`. Listeners live in a `callbacks`
      namespace struct.
- [x] `&` only on arguments that should be changed. Never in front of a call,
      in a condition, or before `orelse`.
- [x] `self: *Self` for every method that changes the struct or hands out
      addresses inside it.
- [x] Init in place: `init` sets `self.* = .{...}` first, then registers
      listeners with `&self.state` and `&self.conn.session`. `createWindow`
      stayed a separate step.
- [x] `shm`, `pool`, `presenter` stored in `State.memory`, which defaults to
      `undefined`.
- [x] Window picks the backend at compile time with `builtin.os.tag` and
      stores `backend: Backend`. No `anyopaque`.
- [x] Window forwards `init`, `deinit`, `isRunning`, `acquire`, `present`,
      `dispatch`, and re-exports `Buffer`.
- [x] The backend's `Buffer` is `{ buf, stride, native }`; `present` passes
      `buffer.native`. `dispatch` returns `!void`. The `wayland-present`
      import is `wp`, so it doesn't clash with `present`.
- [x] `title` and `app_id` are `[:0]const u8` all the way down.
- [x] `deinit` returns `void`.
- [x] `drawPixel` takes `Window.Buffer` and draws red.
- [x] Header comment moved to `platform_wayland.zig`.
- [ ] Delete the unused `src/callbacks.zig`.
- [ ] Keys reach app data: collect them in the backend for `main` to read, or
      pass a `ctx: *anyopaque` to the callback. The callback currently gets
      only `*bool` (running). `Stack` methods need `pub` for the first option.

## A. Drawing

- [ ] Window abstraction builds, and one visible pixel appears
- [ ] Clear the screen, fill a square, two half-and-half colours
- [ ] A centred square that stays centred on resize
- [ ] A dot moved with the keys, redrawn every frame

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
