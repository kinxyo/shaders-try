//! Namespace forwaring and custom shared types

pub const wl = protocols.wl;
pub const xdg = protocols.xdg;
pub const Connection = @import("wayland-client").Connection;
pub const present = @import("wayland-present");
pub const protocols = @import("wayland-protocols");
pub const Key = @import("keys.zig").Key; // Forwarding
pub const Stack = @import("Stack.zig").Stack; // Forwarding

/// Stateful store for wayland communication
pub const State = struct {};

pub const Pixel = struct {
    /// row
    y: u32,
    /// col
    x: u32,
    /// color
    color: u32,
};
