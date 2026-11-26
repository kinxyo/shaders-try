//! Boilerplate copied from zig-wayland-native's examples/window.zig

const std = @import("std");
const T = @import("types.zig");
const callbacks = @import("callbacks.zig");

/// Will throw error if compositor or wm_base remain null.
/// Get wayland registry (create a response payload: State, generate registry id, set listener then wait for message)
/// core Wayland only gives you wl_surface, a rectangle of pixels that the compositor can show.
/// It has no title, no resize, no close button and no idea of "window".
/// A cursor image or a popup menu is also a wl_surface.
/// Window behaviour was split out into a separate protocol, xdg-shell, and xdg_wm_base is its entry point.
/// ("wm" is window management.) If you skip it, you can have pixels but no window.
pub fn init_state(conn: *T.Connection, state: *T.State) !void {
    const s = &conn.session;
    const registry = try (T.wl.Display{ .id = .display }).getRegistry(s);
    try conn.setListener(registry, state, callbacks.onRegistryEvent);
    try conn.roundtrip();
}

/// Pings the active wm_base connection to make sure app is still repsonseive?
pub fn ping(conn: *T.Connection, wm_base: T.xdg.WmBase) !void {
    try conn.setListener(wm_base, {}, callbacks.onWmBaseEvent);
}

pub fn activeInput(conn: *T.Connection, state: *T.State) !void {
    if (state.wl_seat) |seat| try conn.setListener(seat, state, callbacks.onSeatEvent);
}

/// Set Xdg config and commit
pub fn setXdg(conn: *T.Connection, state: *T.State, surface: T.protocols.wl.Surface, title: [:0]const u8, appId: [:0]const u8) !void {
    const s = &conn.session;

    const xdg_surface = try state.wm_base.?.getXdgSurface(s, surface);
    const toplevel = try xdg_surface.getToplevel(s);
    try conn.setListener(xdg_surface, state, callbacks.onXdgSurfaceEvent);
    try conn.setListener(toplevel, state, callbacks.onToplevelEvent);
    try toplevel.setTitle(s, title);
    try toplevel.setAppId(s, appId);
    // Nothing may be attached until the compositor has sent the first
    // configure, and it sends that in reply to this empty commit.
    try surface.commit(s);
}

// var window: Window = undefined;
// try window.init(gpa, init.io, init.environ_map, "cpushaders");
// defer window.deinit();

// while (window.running) {
//     if (try window.acquire()) |buffer| {
//         draw(buffer, time);
//         try window.present(buffer);
//     }
//     try window.dispatch();
// }
