//! Wayland backend. Setup steps follow zig-wayland-native's examples/window.zig.

const std = @import("std");
const T = @import("types.zig");

/// Namespace forwarding
pub const wl = protocols.wl;
pub const xdg = protocols.xdg;
pub const Connection = @import("wayland-client").Connection;
pub const wp = @import("wayland-present");
pub const protocols = @import("wayland-protocols");

// TODO: maybe renamed
const PlatformWayland = @This();
const Self = PlatformWayland;

// ---------------- States ---------------- |

gpa: std.mem.Allocator,
conn: Connection,
state: State,

/// Stateful store objects for wayland communication
const State = struct {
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
    keymap_fn: T.KeyMapFn,
    // memory states, filled in by createWindow
    memory: struct {
        shm: *wp.Shm,
        pool: *wp.BufferPool,
        presenter: *wp.Presenter,
    } = undefined,
};

/// A buffer to draw into. `native` is the library's buffer the pixels belong
/// to, which `present` hands back to the compositor.
pub const Buffer = struct {
    buf: []u8,
    stride: u32,
    native: *wp.Buffer,
};

// ---------------- Methods ---------------- |

pub fn deinit(self: *Self) void {
    self.state.memory.presenter.destroy();
    self.state.memory.pool.destroy();
    self.state.memory.shm.destroy();
    self.conn.deinit();
}

/// Fills `self` in place, so the addresses handed to listeners stay valid.
pub fn init(self: *Self, gpa: std.mem.Allocator, io: std.Io, env: *const std.process.Environ.Map, width: u32, height: u32, keymap_fn: T.KeyMapFn) !void {
    // 1. Open connection to wayland socket
    self.* = .{
        .gpa = gpa,
        .conn = try .connect(gpa, io, env),
        .state = .{
            .height = height,
            .width = width,
            .keymap_fn = keymap_fn,
        },
    };
    errdefer self.conn.deinit();

    // 2. SELECT display capabililty and store wayland response in `State`.
    // From here on, &self.conn and &self.state are their final addresses.
    const registry = try (wl.Display{ .id = .display }).getRegistry(&self.conn.session);
    try self.conn.setListener(registry, &self.state, callbacks.onRegistryEvent);
    try self.conn.roundtrip();
}

pub fn createWindow(self: *Self, title: [:0]const u8, appId: [:0]const u8) !void {
    // Session
    const s = &self.conn.session;
    const state = &self.state;

    const compositor = state.compositor orelse return error.NoCompositor;
    const wm_base = state.wm_base orelse return error.NoXdgWmBase;

    // 3. Answer the compositor's pings, so it knows the app is still responsive.
    try self.conn.setListener(wm_base, {}, callbacks.onWmBaseEvent);

    // 4. Create shared memory and buffer pool instances
    const shm: *wp.Shm = try .create(self.gpa, &self.conn, state.wl_shm orelse return error.NoShm);
    errdefer shm.destroy();
    const pool: *wp.BufferPool = try .create(self.gpa, &self.conn, shm, .{});
    errdefer pool.destroy();

    // 5. create surface (rect where pixel will be draw; bare bone app) and presenter (rendering logic)
    const surface = try compositor.createSurface(s);
    const presenter: *wp.Presenter = try .create(self.gpa, &self.conn, surface);
    errdefer presenter.destroy();

    const xdg_surface = try wm_base.getXdgSurface(s, surface);
    const toplevel = try xdg_surface.getToplevel(s);
    try self.conn.setListener(xdg_surface, state, callbacks.onXdgSurfaceEvent);
    try self.conn.setListener(toplevel, state, callbacks.onToplevelEvent);
    try toplevel.setTitle(s, title);
    try toplevel.setAppId(s, appId);
    // Nothing may be attached until the compositor has sent the first
    // configure, and it sends that in reply to this empty commit.
    try surface.commit(s);
    // ACTIVE INPUT +++
    if (state.wl_seat) |seat| try self.conn.setListener(seat, state, callbacks.onSeatEvent);

    std.log.info("Width: {d}, Height: {d}\n", .{ state.width, state.height });

    state.memory = .{ .shm = shm, .pool = pool, .presenter = presenter };
}

/// Get Buffer from pool, or null when it is too early or none is free.
pub fn acquire(self: *Self) !?Buffer {
    if (!self.state.running or !self.state.configured or !self.state.memory.presenter.ready()) return null;

    // TODO: format hardcoded for now
    if (try self.state.memory.pool.acquire(self.state.width, self.state.height, .xrgb8888)) |b| {
        return .{ .buf = b.pixels(), .stride = b.stride, .native = b };
    }
    return null;
}

pub fn present(self: *Self, buffer: Buffer) !void {
    try self.state.memory.presenter.present(buffer.native, .{});
}

pub fn isRunning(self: *const Self) bool {
    return self.state.running;
}

/// Flush, then sleep until the compositor sends something and run the listeners.
pub fn dispatch(self: *Self) !void {
    _ = try self.conn.dispatch();
}

// ---------------- CALLBACKS ---------------- |

const callbacks = struct {
    pub fn onRegistryEvent(state: *State, conn: *Connection, registry: wl.Registry, event: wl.Registry.Event) !void {
        const global = switch (event) {
            .global => |g| g,
            .global_remove => return,
        };
        const s = &conn.session;
        if (std.mem.eql(u8, global.interface, "wl_compositor")) {
            state.compositor = try registry.bind(s, global.name, wl.Compositor, @min(global.version, 4));
        } else if (std.mem.eql(u8, global.interface, "wl_shm")) {
            state.wl_shm = try registry.bind(s, global.name, wl.Shm, 1);
        } else if (std.mem.eql(u8, global.interface, "wl_seat")) {
            state.wl_seat = try registry.bind(s, global.name, wl.Seat, 1);
        } else if (std.mem.eql(u8, global.interface, "xdg_wm_base")) {
            state.wm_base = try registry.bind(s, global.name, xdg.WmBase, @min(global.version, 2));
        }
    }

    pub fn onWmBaseEvent(_: void, conn: *Connection, wm_base: xdg.WmBase, event: xdg.WmBase.Event) !void {
        switch (event) {
            .ping => |ping| try wm_base.pong(&conn.session, ping.serial),
        }
    }

    pub fn onToplevelEvent(state: *State, _: *Connection, _: xdg.Toplevel, event: xdg.Toplevel.Event) void {
        switch (event) {
            // Zero means the compositor has no opinion, and the window keeps the
            // size it has.
            .configure => |c| {
                if (c.width > 0) state.width = @intCast(c.width);
                if (c.height > 0) state.height = @intCast(c.height);
            },
            .close => state.running = false,
            else => {},
        }
    }

    pub fn onXdgSurfaceEvent(state: *State, conn: *Connection, xdg_surface: xdg.Surface, event: xdg.Surface.Event) !void {
        switch (event) {
            .configure => |c| {
                try xdg_surface.ackConfigure(&conn.session, c.serial);
                state.configured = true;
            },
        }
    }

    pub fn onSeatEvent(state: *State, conn: *Connection, seat: wl.Seat, event: wl.Seat.Event) !void {
        switch (event) {
            .capabilities => |c| {
                if (c.capabilities.keyboard and state.keyboard == null) {
                    const keyboard = try seat.getKeyboard(&conn.session);
                    try conn.setListener(keyboard, state, onKeyboardEvent);
                    state.keyboard = keyboard;
                }
            },
            .name => {},
        }
    }

    pub fn onKeyboardEvent(state: *State, _: *Connection, _: wl.Keyboard, event: wl.Keyboard.Event) void {
        switch (event) {
            .keymap => |k| _ = std.os.linux.close(k.fd),
            .key => |k| {
                // std.log.info("key {d} {t}\n", .{ k.key, k.state });
                if (k.state != .pressed) return;
                state.keymap_fn(&state.running, @as(T.Key, @fromBackingInt(@intCast(k.key))));
            },
            else => {},
        }
    }
};

// ---------------- END ---------------- |
