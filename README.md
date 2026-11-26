- Create a native window and rendering surface.
- Render shapes and textures using the GPU.
- Experiment with shaders and visual effects.
- Handle input, resizing, and frame pacing.
- Measure performance and document the architecture.

// TODO: learn on yt or wherver how padding make reading faster by the art of wasting spaces
//              x = 0     x = 1     x = 2     x = 3     x = 4
//           ┌─────────┬─────────┬─────────┬─────────┬─────────┐
// y = 0     │  0..3   │  4..7   │  8..11  │ 12..15  │ 16..19  │
//           ├─────────┼─────────┼─────────┼─────────┼─────────┤
// y = 1     │ 20..23  │ 24..27  │ 28..31  │ 32..35  │ 36..39  │
//           ├─────────┼─────────┼─────────┼─────────┼─────────┤
// y = 2     │ 40..43  │ 44..47  │ 48..51  │ 52..55  │ 56..59  │
//           └─────────┴─────────┴─────────┴────▲────┴─────────┘
