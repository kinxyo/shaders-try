# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A learning project: CPU "shaders" in Zig. A function `(x, y, time) -> color` runs for every pixel of a framebuffer drawn into a Wayland window. The direction is a game engine heading for CPU ray tracing (a still image first, then live at low resolution), so the loop redraws every frame. A CPU-rendered GUI library is a later, separate goal; its redraw and damage-tracking notes are parked in `docs/notes/gui.md`. The path is `docs/notes/roadmap.md`.

Read `HANDOFF.md` first. It holds the current state, next steps, and design notes carried over from the author's TUI work. `HANDOFF.md` is local only: never commit or push it.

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

- `build.zig` defines two modules. `cpushaders` is the library (`src/root.zig`), imported by the executable (`src/main.zig`). The Wayland modules are imported into the **executable's** root module only: `wayland-protocols`, `wayland-client`, `wayland-present`. They come from the `zig-wayland-native` dependency (pinned by commit in `build.zig.zon`) via `wayland.addProtocols` and `wayland.addPresent`.
- The upstream `examples/window.zig` imports `@import("client")` and `@import("present")`. Here those names are `wayland-client` and `wayland-present`, so rename one side when porting it.
- Layers: `src/main.zig` (frame loop, drawing, `onKey`) uses `src/window.zig`, which picks a backend with `switch (builtin.os.tag)` and forwards to it. `src/platform_wayland.zig` is the only backend; it imports `wayland-present` as `wp`. `main` contains no Wayland code.
- The backend initialises **in place** (`init(self: *Self, ...)` sets `self.* = .{...}`, then registers listeners with `&self.state` and `&self.conn.session`). `Window` must not move after `init`, so `main` declares `var window: Window = undefined;` and calls `window.init(...)`.
- Frame loop shape: connect, registry roundtrip (bind `wl_compositor`, `wl_shm`, `wl_seat`, `xdg_wm_base`), `wp.Shm` plus `BufferPool`, `xdg_toplevel` surface, first `configure` ack, then per frame `acquire`, draw, `present` when `presenter.ready()`, with `dispatch` running the event listeners.
- `Window.Buffer` is `{ buf: []u8, stride, native }`; `native` is the library buffer `present` needs. The pool hands out up to three buffers, so repaint the whole frame.
- Pixels are `xrgb8888` (`0x00RRGGBB`). Rows start at `y * buffer.stride` **bytes**, and `stride` can exceed `width * 4`.

## State of the code

Builds. Draws one red pixel; Esc quits through `onKey(program_running: *bool, key)`. `src/keys.zig` names Linux key codes 1 to 248. `src/Stack.zig` is a generic fixed-capacity stack (methods not `pub`). `src/callbacks.zig` is an unused leftover and `src/root.zig` is still the `zig init` sample. `zig-pkg/`, `.zig-cache/` and `zig-out/` are gitignored.
