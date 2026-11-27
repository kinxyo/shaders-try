//! Platform-independent window. Picks the backend for the OS at compile time
//! and forwards to it.

const std = @import("std");
const builtin = @import("builtin");
const T = @import("types.zig");

const Window = @This();

const Backend = switch (builtin.os.tag) {
    .linux => @import("platform_wayland.zig"),
    else => @compileError("unsupported OS"),
};

pub const Buffer = Backend.Buffer;

backend: Backend,

// window
// |
// ---- backend (platform)

/// Sets the window up in place: `self` must not move afterwards, because the
/// backend hands addresses inside it to its listeners.
pub fn init(
    self: *Window,
    _init: std.process.Init,
    width: u32,
    height: u32,
    keymap_fn: T.KeyMapFn,
    title: [:0]const u8,
    appId: [:0]const u8,
) !void {
    try self.backend.init(_init.gpa, _init.io, _init.environ_map, width, height, keymap_fn);
    errdefer self.backend.conn.deinit();
    try self.backend.createWindow(title, appId);
}

pub fn deinit(self: *Window) void {
    self.backend.deinit();
}

pub fn dispatch(self: *Window) !void {
    try self.backend.dispatch();
}

pub fn isRunning(self: *const Window) bool {
    return self.backend.isRunning();
}

pub fn acquire(self: *Window) !?Buffer {
    return self.backend.acquire();
}

pub fn present(self: *Window, buffer: Buffer) !void {
    try self.backend.present(buffer);
}
