//! For hooking up to wayland platform wayland

const std = @import("std");
const T = @import("types.zig");
const Key = T.Key;
const callbacks = @import("callbacks.zig");

// ---------------- CALLBACKS ---------------- |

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

// ---------------- CALLBACKS ---------------- |

const State = T.State;
const Connection = T.Connection;
const wl = T.wl;
const xdg = T.xdg;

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
            state.*.keymap_fn(state, (@as(Key, @fromBackingInt(@intCast(k.key)))));
        },
        else => {},
    }
}
