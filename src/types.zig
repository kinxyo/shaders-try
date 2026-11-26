//! Namespace forwaring and custom shared types

pub const wl = protocols.wl;
pub const xdg = protocols.xdg;
pub const Connection = @import("wayland-client").Connection;
pub const present = @import("wayland-present");
pub const protocols = @import("wayland-protocols");

/// Memory for storing wayland responses
pub const State = struct {
    compositor: ?wl.Compositor = null,
    wl_shm: ?wl.Shm = null,
    wm_base: ?xdg.WmBase = null,
    wl_seat: ?wl.Seat = null,
    keyboard: ?wl.Keyboard = null,
    /// User provided.
    width: u32,
    /// User provided.
    height: u32,
    /// The first configure has been acknowledged, so buffers may be attached.
    configured: bool = false,
    running: bool = true,
};
