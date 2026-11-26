# Graphics: pixels to shaders

Anchor: tuilip's grid of cells, filled and then shown.

Rungs 1 to 4 and the topics after them are covered. **Rungs 5 onward have not
clicked yet** (they are at the end).

## 1. A dot of light

The screen is made of tiny lamps. One number says how bright a lamp is: `0` is
off, `255` is full. One number per dot only gives greys.

## 2. Colour

Each dot is really three lamps close together: red, green and blue. The eye
blends them. Red plus green looks yellow.

## 3. One number per dot

The three numbers each fit in a byte, so they are packed into a `u32`:
`0x00RRGGBB`. The dot and its number is a **pixel**: like a tuilip cell with no
character, only a background colour.

| Value | Colour |
|---|---|
| `0x00ff0000` | red |
| `0x0000ff00` | green |
| `0x000000ff` | blue |
| `0x00ffff00` | yellow |
| `0x00ffffff` | white |
| `0x00000000` | black |

## 4. A grid in a line

Memory is one long strip, so the rows of the screen are stored one after
another. The length of one row in bytes is the **stride**, and it may include
padding.

```zig
const row: []align(1) u32 = @ptrCast(buffer.pixels()[y * buffer.stride ..][0 .. buffer.width * 4]);
// row[x] is the pixel at (x, y)
```

## Stride (also called pitch)

Bytes from the start of one row to the start of the next. It is not the width
(which counts pixels), and there is no newline or delimiter in the buffer.

```
offset of (x, y) in bytes = y * stride + x * 4
```

- **Padding** is unused bytes at the end of a row, so rows start where the
  hardware likes. It is never on screen. Whoever allocates the buffer decides it.
- The Wayland buffers here only round rows up to 4 bytes, so `stride = width * 4`.
- For an array you made yourself, index by pixels: `y * WIDTH + x`.

## Bytes, pixels and formats

A byte is one channel. A pixel is 4 bytes. The buffer has no meaning of its own:
writer and reader agree on a format.

| Format | Number reads as |
|---|---|
| `XRGB8888` | `0x00RRGGBB` |
| `XBGR8888` | `0x00BBGGRR` (red shows as blue if you wrote RGB) |
| `ARGB8888` | `0xAARRGGBB`, the top byte is opacity |

In the `X` formats the top byte is ignored.

## Bit manipulation

For putting three channels into one number and taking them out again.

- `<< n` moves bits `n` places left (multiply by 2^n). `n` is the bit where a
  channel starts: blue 0, green 8, red 16.
- `|` merges channels.
- `>> n` slides a channel back down, `& 0xFF` keeps only the lowest 8 bits.

```c
uint32_t color = (r << 16) | (g << 8) | b;
uint32_t red   = (color >> 16) & 0xFF;
```

Shifting a channel the wrong way (`r >> 16`) gives 0.

## Overflow

A `uint8_t` keeps 8 bits: `255 + 1` is `0`, `0 - 1` is `255`. Defined for
unsigned types in C, undefined for signed ones. In Zig `+` panics in debug
builds, and `+%` wraps.

## Framebuffer in C

- Loop: erase the old spot, handle input, draw, hand the array to the screen.
- An array passed to a function becomes a bare address, with no length.
- Check all four edges before writing a pixel, including negatives.
- `memset` fills **bytes**, so it can clear to black but not fill a colour.
  `SDL_memset4` fills 4-byte items. Zig's `@memset` fills elements.

## Next to try

A fading trail: halve every channel of every pixel each frame, then draw the dot.
Then the Doom fire effect.

---

## Not understood yet

Kept as first explained, to be redone one step at a time.

5. **A rule instead of a list.** Visit every pixel and ask what colour it should
   be, given where it is.
6. **Positions that survive resizing.** Measure position from the window's
   centre, in window heights.
7. **Smooth instead of yes/no.** Turn distance from a shape into brightness.
8. **Movement.** Give the rule the elapsed time as another input.
9. **The name.** A function from position (and time) to colour is a **shader**.
10. **Why GPUs exist.** No pixel needs another's answer, so many can be computed
    at once.
