# cpushaders

CPU "shaders" in Zig: a function `(x, y, time) -> color` run for every pixel of
a framebuffer, drawn into a Wayland window. No GPU context in the process: pixels
go through shared memory. The goal is a CPU ray tracer, and a game on top of it.

A learning project.

## Status

- Opens a Wayland window and draws one pixel.
- `Window` picks a backend per OS at compile time; only Wayland exists.
- Esc quits. Key codes are named in `src/keys.zig`.

Next: fill the screen through a `shade(x, y)` function, then rays. See
[docs/notes/roadmap.md](docs/notes/roadmap.md).

## Build

Zig 0.17.

| Command | Does |
|---|---|
| `make run` | debug build, then run |
| `make prod` | ReleaseFast build, copied to `~/bin` |
| `make test` | run the tests |
| `make deps` | list each file's `@import`s |

Benchmark by running `zig-out/bin/cpushaders` directly; `zig build run` adds
build-runner overhead to every launch.

## Layout

| File | Holds |
|---|---|
| `src/main.zig` | the frame loop and drawing |
| `src/window.zig` | platform-independent window, forwards to the backend |
| `src/platform_wayland.zig` | Wayland setup, buffers and event listeners |
| `src/keys.zig` | names for Linux input key codes |
| `src/Stack.zig` | a fixed-capacity generic stack |

Wayland comes from `zig-wayland-native`, pinned by commit in `build.zig.zon`.

## Notes

- [docs/notes/roadmap.md](docs/notes/roadmap.md): pixels to ray tracing
- [docs/notes/graphics.md](docs/notes/graphics.md): pixels, colour, stride
- [docs/notes/wayland.md](docs/notes/wayland.md): the Wayland side
- [docs/notes/gui.md](docs/notes/gui.md): redraw and damage tracking, parked
  for a later GUI library

## Padding

TODO: learn on yt or wherever how padding makes reading faster by the art of
wasting space.

```
             x = 0     x = 1     x = 2     x = 3     x = 4
          ┌─────────┬─────────┬─────────┬─────────┬─────────┐
y = 0     │  0..3   │  4..7   │  8..11  │ 12..15  │ 16..19  │
          ├─────────┼─────────┼─────────┼─────────┼─────────┤
y = 1     │ 20..23  │ 24..27  │ 28..31  │ 32..35  │ 36..39  │
          ├─────────┼─────────┼─────────┼─────────┼─────────┤
y = 2     │ 40..43  │ 44..47  │ 48..51  │ 52..55  │ 56..59  │
          └─────────┴─────────┴─────────┴────▲────┴─────────┘
```
