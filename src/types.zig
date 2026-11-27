//! Namespace forwaring and custom shared types

pub const Stack = @import("Stack.zig").Stack; // Forwarding
pub const Key = @import("keys.zig").Key; // Forwarding
pub const KeyMapFn = *const fn (program_running: *bool, k: Key) void;

pub const Pixel = struct {
    /// row
    y: u32,
    /// col
    x: u32,
    /// color
    color: u32,
};
