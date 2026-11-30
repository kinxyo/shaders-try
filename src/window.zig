//! A Wayland window with a shared-memory pixel buffer. Everything that knows
//! about Wayland lives here.

const std = @import("std");
const linux = std.os.linux;
const Connection = @import("wayland-client").Connection;
const protocols = @import("wayland-protocols");
const wl = protocols.wl;
const xdg = protocols.xdg;
const Input = @import("input.zig");

const Window = @This();

pub const Options = struct {
    width: u32,
    height: u32,
    title: [:0]const u8,
};

// ---- for the program ----

/// `width * height` pixels, xrgb8888, row after row with no padding.
pixels: []u32,
width: u32,
height: u32,
input: Input = .{},
/// False once the compositor has asked the window to close.
running: bool = true,
/// True when the compositor wants the next frame. `present` clears it.
frame_ready: bool = true,

// ---- Wayland and shared memory ----

conn: Connection,
// Globals, filled in by the registry listener.
compositor: ?wl.Compositor = null,
shm: ?wl.Shm = null,
wm_base: ?xdg.WmBase = null,
seat: ?wl.Seat = null,
keyboard: ?wl.Keyboard = null,
/// The first configure has been acknowledged, so buffers may be attached.
configured: bool = false,

surface: wl.Surface = undefined,
memfd: linux.fd_t = undefined,
memory: []u8 = undefined,
pool: wl.ShmPool = undefined,
buffer: wl.Buffer = undefined,

/// Fills `self` in place. Listeners keep pointers to it, so it must not move
/// afterwards.
pub fn init(self: *Window, process: std.process.Init, options: Options) !void {
    self.* = .{
        .pixels = &.{},
        .width = options.width,
        .height = options.height,
        .conn = try .connect(process.gpa, process.io, process.environ_map),
    };
    errdefer self.conn.deinit();
    const s = &self.conn.session;

    const registry = try (wl.Display{ .id = .display }).getRegistry(s);
    try self.conn.setListener(registry, self, onRegistryEvent);
    try self.conn.roundtrip();

    const compositor = self.compositor orelse return error.NoCompositor;
    const wm_base = self.wm_base orelse return error.NoXdgWmBase;
    const shm = self.shm orelse return error.NoShm;

    try self.conn.setListener(wm_base, {}, onWmBaseEvent);

    // Give the surface its role: an app window.
    self.surface = try compositor.createSurface(s);
    const xdg_surface = try wm_base.getXdgSurface(s, self.surface);
    const toplevel = try xdg_surface.getToplevel(s);
    try self.conn.setListener(xdg_surface, self, onXdgSurfaceEvent);
    try self.conn.setListener(toplevel, self, onToplevelEvent);
    try toplevel.setTitle(s, options.title);
    // Nothing is attached: this asks the compositor for the first configure.
    try self.surface.commit(s);
    while (!self.configured) _ = try self.conn.dispatch();

    const stride = options.width * 4;
    const size: usize = @as(usize, stride) * options.height;

    const created = linux.memfd_create("cpushaders-pixels", 0);
    if (linux.errno(created) != .SUCCESS) return error.ShmFailed;
    self.memfd = @intCast(created);
    // Stays open until `deinit`: `createPool` only queues the descriptor.
    errdefer _ = linux.close(self.memfd);
    if (linux.errno(linux.ftruncate(self.memfd, @intCast(size))) != .SUCCESS) return error.TruncateFailed;

    const mapped = linux.mmap(null, size, .{ .READ = true, .WRITE = true }, .{ .TYPE = .SHARED }, self.memfd, 0);
    if (linux.errno(mapped) != .SUCCESS) return error.MmapFailed;
    self.memory = @as([*]u8, @ptrFromInt(mapped))[0..size];
    errdefer _ = linux.munmap(self.memory.ptr, self.memory.len);
    self.pixels = @ptrCast(@alignCast(self.memory));

    self.pool = try shm.createPool(s, self.memfd, @intCast(size));
    self.buffer = try self.pool.createBuffer(s, 0, @intCast(options.width), @intCast(options.height), @intCast(stride), .xrgb8888);
}

pub fn deinit(self: *Window) void {
    const s = &self.conn.session;
    // If these fail the connection is gone, and the compositor drops them anyway.
    self.buffer.destroy(s) catch {};
    self.pool.destroy(s) catch {};
    _ = linux.munmap(self.memory.ptr, self.memory.len);
    _ = linux.close(self.memfd);
    self.conn.deinit();
}

/// Queues `pixels` to be shown. The next `dispatch` sends it.
pub fn present(self: *Window) !void {
    const s = &self.conn.session;
    // Ask to be told when to draw again. It takes effect with the commit.
    const callback = try self.surface.frame(s);
    try self.conn.setListener(callback, self, onFrameEvent);
    self.frame_ready = false;
    try self.surface.attach(s, self.buffer, 0, 0);
    try self.surface.damageBuffer(s, 0, 0, @intCast(self.width), @intCast(self.height));
    try self.surface.commit(s);
}

/// Sends what is queued, sleeps until the compositor says something, and
/// handles it.
pub fn dispatch(self: *Window) !void {
    _ = try self.conn.dispatch();
}

pub fn putPixel(self: *Window, row: u32, col: u32, color: u32) void {
    self.pixels[row * self.width / 4 + col] = color;
}

// ---- listeners ----

fn onRegistryEvent(self: *Window, conn: *Connection, registry: wl.Registry, event: wl.Registry.Event) !void {
    const global = switch (event) {
        .global => |g| g,
        .global_remove => return,
    };
    const s = &conn.session;
    if (std.mem.eql(u8, global.interface, "wl_compositor")) {
        self.compositor = try registry.bind(s, global.name, wl.Compositor, @min(global.version, 4));
    } else if (std.mem.eql(u8, global.interface, "wl_shm")) {
        self.shm = try registry.bind(s, global.name, wl.Shm, 1);
    } else if (std.mem.eql(u8, global.interface, "wl_seat")) {
        const seat = try registry.bind(s, global.name, wl.Seat, 1);
        try conn.setListener(seat, self, onSeatEvent);
        self.seat = seat;
    } else if (std.mem.eql(u8, global.interface, "xdg_wm_base")) {
        self.wm_base = try registry.bind(s, global.name, xdg.WmBase, @min(global.version, 2));
    }
}

fn onWmBaseEvent(_: void, conn: *Connection, wm_base: xdg.WmBase, event: xdg.WmBase.Event) !void {
    switch (event) {
        .ping => |p| try wm_base.pong(&conn.session, p.serial),
    }
}

fn onXdgSurfaceEvent(self: *Window, conn: *Connection, xdg_surface: xdg.Surface, event: xdg.Surface.Event) !void {
    switch (event) {
        .configure => |c| {
            try xdg_surface.ackConfigure(&conn.session, c.serial);
            self.configured = true;
        },
    }
}

fn onToplevelEvent(self: *Window, _: *Connection, _: xdg.Toplevel, event: xdg.Toplevel.Event) void {
    switch (event) {
        .close => self.running = false,
        // The size the compositor asks for is ignored: the buffer is fixed.
        else => {},
    }
}

fn onFrameEvent(self: *Window, _: *Connection, _: wl.Callback, event: wl.Callback.Event) void {
    switch (event) {
        .done => self.frame_ready = true,
    }
}

fn onSeatEvent(self: *Window, conn: *Connection, seat: wl.Seat, event: wl.Seat.Event) !void {
    switch (event) {
        .capabilities => |c| {
            if (c.capabilities.keyboard and self.keyboard == null) {
                const keyboard = try seat.getKeyboard(&conn.session);
                try conn.setListener(keyboard, self, onKeyboardEvent);
                self.keyboard = keyboard;
            }
        },
        .name => {},
    }
}

fn onKeyboardEvent(self: *Window, _: *Connection, _: wl.Keyboard, event: wl.Keyboard.Event) void {
    switch (event) {
        .keymap => |k| _ = linux.close(k.fd), // the layout file, unused
        .key => |k| self.input.set(keyFromLinux(k.key), k.state == .pressed),
        // Releases are not sent once focus is gone.
        .leave => self.input.clear(),
        else => {},
    }
}

/// Wayland sends Linux input codes. `Key` uses the same numbers, so this is a
/// plain conversion; another backend would need a real mapping here.
fn keyFromLinux(code: u32) Input.Key {
    return @fromBackingInt(code);
}
