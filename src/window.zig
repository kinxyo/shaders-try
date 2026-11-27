//! Boilerplate copied from zig-wayland-native's examples/window.zig

const std = @import("std");
const T = @import("types.zig");
const Window = @This();
const pwl = @import("platform_wayland.zig");

const KeyMapFn = *const fn (*Window, k: T.Key) void;

compositor: ?T.wl.Compositor = null,
wl_shm: ?T.wl.Shm = null,
wm_base: ?T.xdg.WmBase = null,
wl_seat: ?T.wl.Seat = null,
keyboard: ?T.wl.Keyboard = null,
/// User provided.
width: u32,
/// User provided.
height: u32,
/// The first configure has been acknowledged, so buffers may be attached.
configured: bool = false,
running: bool = true,
keymap_fn: KeyMapFn,

pub fn init(
    gpa: std.mem.Allocator,
    io: std.Io,
    env: *const std.process.Environ.Map,
    width: u32,
    height: u32,
    keymap_fn: KeyMapFn,
) !void {
    // 1. Connect to wayland (read env, form a path and open a socket connection on it)
    var conn: T.Connection = try .connect(gpa, io, env);
    defer conn.deinit();

    // 2. Memory for storing wayland responses
    var state: T.State = .{
        .width = width,
        .height = height,
        .keymap_fn = keymap_fn,
    };

    try win.init_state(&conn, &state);
    const compositor = state.compositor orelse return error.NoCompositor;
    const wm_base = state.wm_base orelse return error.NoXdgWmBase;
}
