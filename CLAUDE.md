# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A product: CPU "shaders" in Zig. A function `(x, y, time) -> color` runs for every pixel of a framebuffer drawn into a Wayland window. The direction is a game engine heading for CPU ray tracing (a still image first, then live at low resolution), so the loop redraws every frame. A CPU-rendered GUI library is a later, separate goal; its redraw and damage-tracking notes are parked in `docs/notes/gui.md`. The path is `docs/notes/roadmap.md`.

No spec exists yet. The first sprint's spec is drafted and finalized with the author before any code is written.

## Commands

Zig 0.17.x. A `Makefile` wraps the usual steps.

- `make run` (`zig build run`): debug build, then run. Extra args pass through to the binary.
- `make prod`: ReleaseFast build, copied to `~/bin`.
- `make test` (`zig build test`): runs tests for both the `cpushaders` module (`src/root.zig`) and the executable root (`src/main.zig`).
- `make deps`: lists the `@import`s in `src/*.zig`.
- Single test: `zig build test --test-filter "<substring>"`.
- Benchmark by running `zig-out/bin/cpushaders` directly. `zig build run` adds about 60 ms of build-runner overhead per launch.

## Architecture

- Everything that runs is in `src/main.zig`, written directly against the protocol. The project restarted from this on 2026-11-29 so that each layer is written by hand instead of through the library's `present` module.
- `build.zig` defines two modules: `cpushaders` (`src/root.zig`) and the executable (`src/main.zig`). The Wayland modules `wayland-protocols`, `wayland-client` and `wayland-present` are imported into the executable's root module only. They come from the `zig-wayland-native` dependency, pinned by commit in `build.zig.zon`. `main.zig` uses only the first two.
- Setup order: connect, registry roundtrip (bind `wl_compositor` up to 4, `wl_shm` 1, `xdg_wm_base` up to 2), surface, `xdg_surface` and `xdg_toplevel`, empty commit, `dispatch` until the first `configure` is acknowledged.
- Shared memory, by hand: `memfd_create`, `ftruncate`, `mmap`, `wl_shm.create_pool`, `create_buffer`, then `attach`, `damage_buffer`, `commit`. One buffer, one frame; `wl_buffer.release` is not handled.
- `dispatch` flushes queued requests, sleeps until events arrive and runs the listeners.
- The buffer is `WIDTH` x `HEIGHT` (1920x1080) whatever size `configure` asks for.
- Pixels are `xrgb8888` (`0x00RRGGBB`), 4 bytes each; stride is `WIDTH * 4` bytes.

## State of the code

Builds. Opens a window with a black buffer, since nothing writes pixels yet. It quits when the window is closed, or when a 3-second timer (`quitAfter`, started with `io.concurrent`) clears the atomic `state.running`. The timer does not wake `dispatch`, so that exit waits for the next compositor event. No key input, and the `mmap` result is not checked.

Next: write pixels, then `shade(x, y)` in place of a solid colour.

`src/old_main.zig`, `window.zig`, `platform_wayland.zig`, `types.zig`, `tools.zig`, `keys.zig`, `Stack.zig` and `callbacks.zig` are from before the restart and are not imported by `main.zig`. `src/root.zig` is still the `zig init` sample. `zig-pkg/`, `.zig-cache/` and `zig-out/` are gitignored.
