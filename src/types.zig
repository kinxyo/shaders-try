//! Namespace forwaring and custom shared types

pub const wp = @import("wayland-present");

pub const Stack = @import("Stack.zig").Stack; // Forwarding
pub const Key = @import("keys.zig").Key; // Forwarding
pub const KeyMapFn = *const fn (program_running: *bool, k: Key) void;

pub const Pixel = struct {
    /// row
    row: u32,
    /// col
    col: u32,
    /// color
    color: u32,
};

/// A buffer to draw into. `native` is the library's buffer the pixels belong
/// to, which `present` hands back to the compositor.
pub const Buffer = struct {
    buf: []u8,
    stride: u32,
    native: *wp.Buffer,
};
