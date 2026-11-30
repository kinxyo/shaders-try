# GUI: when and what to redraw

Snapshot of 2026-11-27, for picking the GUI library up later. Pixels, stride and
colour are in [graphics.md](graphics.md). Nothing here is a final spec, and the
damage tracking design **has not been built or measured**.

## The question

A window mostly sits still. Redrawing 2 million pixels (1920x1080) to show the
same picture wastes work. So: whoever changes something **reports it**, and the
renderer repaints only when told, and later only what it was told.

This is not the TUI approach of diffing old against new. Nothing compares pixels.
The code that makes a change says so. The catch: a change nobody reports never
appears.

| Situation | Redraw every frame | Track changes |
|---|---|---|
| Idle window | 2 million pixels each time, for nothing | nothing, asleep |
| Typing a letter | 2 million pixels | about 200 pixels and one note |
| Everything moving (Doom fire, `shade(x, y, time)`) | 2 million pixels | 2 million pixels plus bookkeeping |

Tracking pays when little changes. When everything changes, skip it and repaint
all. The renderer needs both paths.

## The event loop

`conn.dispatch()` is where the program sleeps. It flushes, blocks until the
compositor sends something, then runs the listeners. The loop does not spin.

- **`dispatch` runs on every iteration.** Guarding it with a flag gives a busy
  loop at 100% CPU that never hears Esc, close or ping.
- **Flush before you block.** A queued reply (`pong`, `ackConfigure`) must leave
  before sleeping, or each side waits for the other.
- **Flushing an empty queue costs no syscall.** The library returns early. The
  waste in a static window is the redraw and `present`, not the flush.
- **The compositor keeps showing the last buffer** while you sleep.
- `presenter.ready()` is false until the compositor says it is a good time for
  the next frame.

## Step 1: a dirty flag

One bool: the picture on screen is out of date.

```zig
if (state.configured and state.dirty and presenter.ready()) {
    if (try pool.acquire(state.width, state.height, .xrgb8888)) |buffer| {
        draw(buffer, state);
        try presenter.present(buffer, .{});
        state.dirty = false;
    }
}
_ = try conn.dispatch();
```

- It starts `true`. `configure`, key presses and animation ticks set it.
- Check it **before** `acquire`. A buffer that is acquired and not presented is
  never given back, and soon `acquire` returns only `null`.
- Clear it only after `present`.
- `draw` paints the **whole** picture from state, clearing first, because the
  buffer may be an old one.
- Put a change and its report in one function, so neither is forgotten.

## Step 2: damage tracking

The dirty flag says "something changed". A change list says "*this* changed".

```
caller -> renderer (change list + canvas) -> BufferPool -> compositor
```

- **A change is a rectangle with a colour,** not a pixel. A 10x10 square moving
  is 2 rectangles, or 200 pixel entries.
- **A queue, not a stack.** Apply oldest first: walk `items[0..len]`, then set
  `len = 0`. Popping runs "erase old, draw new" backwards.
- **A canvas that persists.** The pool hands out up to three buffers, so a change
  applied straight to one is missing from the others. Apply changes to an array
  you own, then copy it into whichever buffer you get. Reallocate on resize.
- **A full-redraw fallback:** first frame, resize, list full, or everything
  moving. A full list should cost one slower frame, not an error.
- **Capacity:** a guess of 64 is plenty (expected real use is under 10). Log
  `len` before draining to find the real peak.
- **Spikes, later:** `ArrayList` grows on demand, and `clearRetainingCapacity`
  keeps the memory.
- The same rectangles can go to `present` as `.damage`, so the compositor only
  rereads those parts.

A small surface to aim for, so the insides can change without callers noticing:

| Call | Meaning |
|---|---|
| `fill(rect, color)` | report a change |
| `invalidate()` | redraw everything |
| `flush(buffer)` | apply the changes, copy to the buffer |

Build step 1 first. Add step 2 behind the same places once measuring shows full
repaints are too slow.

## Why not inside the buffer pool

Moving `push` and `pop` into the pool does not remove the detour of writing a
change down and reading it back. The pool is also the dependency's code, and
answers a different question: which memory is free, not what changed.

The later upgrade that drops the canvas is **buffer age**: keep a history of
changes, track how far each buffer has got, and patch the buffer directly. Worth
it only if the copy is measured to be slow.

## Key input

- `Key` (`src/keys.zig`) names the Linux input codes. They identify physical
  keys, not printed characters. Wayland's `keymap` event is the layout file, not
  a list of shortcuts.
- The enum is non-exhaustive, so unnamed codes are safe.
- The library calls a listener with exactly four arguments, so extra behaviour
  travels in the context: `State` holds a `*const fn` that the app provides, and
  the keyboard listener calls it.
- For another OS, only the number-to-`Key` conversion changes.
- Not handled: key repeat, held keys, text input.

## State of the code at this snapshot

Half-way through an experiment, and **it does not build**.

- `src/Stack.zig`: generic fixed-capacity stack. Its methods need `pub` to be
  used from another file.
- `src/main.zig`: `putPixel` takes `T.Stack`, which is a function that makes
  types, not a type. The call and the signature also disagree.
- The change list is local to `main`, so the key handler cannot reach it.
- No dirty flag, no canvas.
- `src/keys.zig` was copied by hand from the kernel header and not compared with
  it by a script.
- The last commit predates the key and stack work.

## Open questions

- What a change can be besides a filled rectangle (text, images, outlines).
- Who owns the renderer: `State`, or its own object.
- How animation asks for the next frame.
- Frame cost at full resolution with and without tracking. Not measured.

Widget tree notes from the TUI work are below.

## Design notes to carry over from the TUI work

- **Placement is separate from drawing.** The container works out the origin;
  a widget draws in local coordinates from `(0, 0)`.
- **A `Surface` view holds the index math.** Buffer slice, stride, origin,
  clip size; its `put(x, y, value)` is the only place `y * stride + x` lives.
- **Widgets report `size()`.**
- **Widget tree nodes need stable addresses.** Don't hand out pointers into an
  `ArrayList` that can grow.
- **Raw-mode lesson from tuilip.** `tcsetattr(.FLUSH)` discards keys pressed
  during startup. Use `.NOW` if early input should count.
