# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A learning project: CPU "shaders" in Zig. A function `(x, y, time) -> color` runs for every pixel of a framebuffer drawn into a Wayland window. It is also the first piece of a planned from-scratch, CPU-rendered GUI framework (CPU on purpose: stays smooth while a game holds the GPU). Read `HANDOFF.md` first. It holds the current state, next steps, and design notes carried over from the author's TUI work.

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
- Frame loop shape: connect, registry roundtrip (bind `wl_compositor`, `wl_shm`, `xdg_wm_base`), `present.Shm` plus `BufferPool`, `xdg_toplevel` surface, first `configure` ack, then per frame `acquire`, `draw`, `present` when `presenter.ready()`, with `dispatch` running the event listeners. Details are in `HANDOFF.md`.
- Pixels are `xrgb8888` (`0x00RRGGBB`). Rows start at `y * buffer.stride` **bytes**, and `stride` can exceed `width * 4`.

## State of the code

`src/main.zig` and `src/root.zig` are still the `zig init` template. `main.zig` has a stale `@import("sdl3")` (SDL3 was dropped because its FreeType dependency fetch fails over Zig's TLS client). It should be deleted. `zig-pkg/`, `.zig-cache/` and `zig-out/` are gitignored.
