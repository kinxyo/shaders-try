const std = @import("std");
const Connection = @import("wayland-client").Connection;
const protocols = @import("wayland-protocols");
const wl = protocols.wl;
const xdg = protocols.xdg;
const linux = std.os.linux;

const WIDTH: u32 = 1920;
const HEIGHT: u32 = 1080;

const State = struct {
    compositor: ?wl.Compositor = null,
    wl_shm: ?wl.Shm = null,
    wm_base: ?xdg.WmBase = null,
    seat: ?wl.Seat = null,
    keyboard: ?wl.Keyboard = null,

    width: u32,
    height: u32,
    /// The first configure has been acknowledged, so buffers may be attached.
    configured: bool = false,
    running: std.atomic.Value(bool) = .init(true),

    pub fn log(self: *const State) void {
        std.log.info("State:", .{});
        std.log.info("\tcompositor: {}", .{self.compositor != null});
        std.log.info("\tshm: {}", .{self.wl_shm != null});
        std.log.info("\twlbase: {}", .{self.wm_base != null});
        std.log.info("\twidth: {}", .{self.width});
        std.log.info("\theight: {}", .{self.height});
        std.log.info("\tconfigured: {}", .{self.configured});
        std.log.info("\trunning: {}", .{self.running.load(.acquire)});
    }
};

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const io = init.io;

    var conn: Connection = try .connect(gpa, init.io, init.environ_map);
    defer conn.deinit();
    const s = &conn.session;

    var state: State = .{
        .height = HEIGHT,
        .width = WIDTH,
    };
    const registry = try (wl.Display{ .id = .display }).getRegistry(s);
    try conn.setListener(registry, &state, onRegistryEvent);
    try conn.roundtrip();

    state.log();

    const compositor = state.compositor orelse return error.NoCompositor;

    const surface = try compositor.createSurface(s);

    // Answer the compositor's pings, or the app is treated as hung.
    const wm_base = state.wm_base orelse return error.NoXdgWmBase;
    try conn.setListener(wm_base, {}, onWmBaseEvent);

    // Give the surface its role: an app window.
    const xdg_surface = try wm_base.getXdgSurface(s, surface);
    const toplevel = try xdg_surface.getToplevel(s);
    try conn.setListener(xdg_surface, &state, onXdgSurfaceEvent);
    try conn.setListener(toplevel, &state, onToplevelEvent);
    try toplevel.setTitle(s, "cpushaders");
    // Nothing is attached: this asks the compositor for the first configure.
    try surface.commit(s);

    while (!state.configured) _ = try conn.dispatch();

    const r = linux.memfd_create("idk", 0);
    if (linux.errno(r) != .SUCCESS) return error.ShmFailed;
    const memfd: i32 = @intCast(r);
    defer _ = linux.close(memfd);
    const size = WIDTH * HEIGHT * 4;
    if (linux.errno(linux.ftruncate(memfd, size)) != .SUCCESS) return error.TruncateFailed;

    const rc = linux.mmap(null, size, .{ .READ = true, .WRITE = true }, .{ .TYPE = .SHARED }, memfd, 0);
    const bytes = @as([*]u8, @ptrFromInt(rc))[0..size];
    defer _ = linux.munmap(bytes.ptr, bytes.len);

    const shm = state.wl_shm orelse return error.CompositorRefusedShm;
    const pool = try shm.createPool(s, memfd, size);
    defer pool.destroy(s) catch {};

    const buf = try pool.createBuffer(s, 0, WIDTH, HEIGHT, WIDTH * 4, .xrgb8888);
    defer buf.destroy(s) catch {};

    const pixels: []u32 = @ptrCast(@alignCast(bytes));
    @memset(pixels, 0x00FF0000);

    try surface.attach(s, buf, 0, 0);
    try surface.damageBuffer(s, 0, 0, WIDTH, HEIGHT);
    try surface.commit(s);

    var timer = try io.concurrent(quitAfter, .{ io, &state.running });
    defer timer.cancel(io);

    var count: usize = 0;
    while (state.running.load(.acquire)) {
        _ = try conn.dispatch();
        count += 1;
    }
    std.debug.print("\ncount: {d}\n ", .{count});
}

fn quitAfter(io: std.Io, running: *std.atomic.Value(bool)) void {
    io.sleep(.fromSeconds(3), .awake) catch return; // cancelled
    running.store(false, .release);
}

fn onWmBaseEvent(_: void, conn: *Connection, wm_base: xdg.WmBase, event: xdg.WmBase.Event) !void {
    switch (event) {
        .ping => |p| try wm_base.pong(&conn.session, p.serial),
    }
}

fn onXdgSurfaceEvent(state: *State, conn: *Connection, xdg_surface: xdg.Surface, event: xdg.Surface.Event) !void {
    switch (event) {
        .configure => |c| {
            try xdg_surface.ackConfigure(&conn.session, c.serial);
            state.configured = true;
        },
    }
}

fn onToplevelEvent(state: *State, _: *Connection, _: xdg.Toplevel, event: xdg.Toplevel.Event) void {
    switch (event) {
        // 0 means "you choose", so keep the current size.
        .configure => |c| {
            if (c.width > 0) state.width = @intCast(c.width);
            if (c.height > 0) state.height = @intCast(c.height);
        },
        .close => state.running.store(false, .release),
        else => {},
    }
}

fn onRegistryEvent(state: *State, conn: *Connection, registry: wl.Registry, event: wl.Registry.Event) !void {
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
        const seat = try registry.bind(s, global.name, wl.Seat, 1);
        try conn.setListener(seat, state, onSeatEvent);
        state.seat = seat;
    } else if (std.mem.eql(u8, global.interface, "xdg_wm_base")) {
        state.wm_base = try registry.bind(s, global.name, xdg.WmBase, @min(global.version, 2));
    }
}

fn onSeatEvent(state: *State, conn: *Connection, seat: wl.Seat, event: wl.Seat.Event) !void {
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

fn onKeyboardEvent(state: *State, _: *Connection, _: wl.Keyboard, event: wl.Keyboard.Event) void {
    switch (event) {
        .keymap => |k| _ = linux.close(k.fd), // the layout file, unused
        .key => |k| {
            if (k.state != .pressed) return;
            std.log.info("key {d}", .{k.key});
            if (k.key == 1) state.running.store(false, .release); // Esc
        },
        else => {},
    }
}
