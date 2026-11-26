//! This is probably the worst thing to do -- separating callbacks from their sibiling logic
//! but here it makes sense since they are boilerplate and i dont really understand or care what they do.

const std = @import("std");
const T = @import("types.zig");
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
            // std.debug.print("key {d} {t}\n", .{ k.key, k.state });
            if (k.key == 1 and k.state == .pressed) state.running = false; // Esc
        },
        else => {},
    }
}
