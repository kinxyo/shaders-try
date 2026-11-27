const std = @import("std");
const Io = std.Io;
const cpushaders = @import("cpushaders");
const T = @import("types.zig");
const win = @import("window.zig");

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const io = init.io;
    const env = init.environ_map;

    var window: Window = undefined;
    try window.init(gpa, init.io, init.environ_map, "cpushaders");
    defer window.deinit();

    while (window.running) {
        if (try window.acquire()) |buffer| {
            draw(buffer, time);
            try window.present(buffer);
        }
        try window.dispatch();
    }
}

pub fn main(init: std.process.Init) !void {
    try win.ping(&conn, wm_base);
    try win.activeInput(&conn, &state);

    // 3. Create shared memory and buffer pool instances
    const shm: *T.present.Shm = try .create(gpa, &conn, state.wl_shm orelse return error.NoShm);
    defer shm.destroy();
    const pool: *T.present.BufferPool = try .create(gpa, &conn, shm, .{});
    defer pool.destroy();

    // 5. create surface (rect where pixel will be draw; bare bone app) and presenter (rendering logic)
    const surface = try compositor.createSurface(&conn.session);
    const presenter: *T.present.Presenter = try .create(gpa, &conn, surface);
    defer presenter.destroy();

    try win.setXdg(
        &conn,
        &state,
        surface,
        "Test",
        "kinxyo.cpushaders.in",
    );

    std.log.info("Width: {d}, Height: {d}\n", .{ state.width, state.height });

    const y = 10;
    const x = 10;

    // I don't know why I'm counting this.
    var render_count: usize = 0;

    while (state.running) {
        if (state.configured and presenter.ready()) {
            if (try pool.acquire(state.width, state.height, .xrgb8888)) |buffer| {
                drawPixel(buffer, y, x);
                if (!damage.isEmpty()) {
                    try presenter.present(buffer, .{});
                }
                // std.debug.print("drawn and flushed {d} times!\n", .{count});
                render_count += 1;
            }
        }
        _ = try conn.dispatch();
    }
}

// Provide origin point and color integer in u32
// (y, x) = (row, col)
fn drawPixel(buffer: *T.present.Buffer, y: u32, x: u32, color: u32) void {
    var buf: []align(1) u32 = @ptrCast(buffer.pixels());
    buf[y * buffer.stride / 4 + x] = color;
}

fn onKey(state: *T.State, k: T.Key) void {
    switch (k) {
        .esc => state.running = false,
        .up => {
            std.debug.print("working", .{});
        },
        else => {},
    }
}
