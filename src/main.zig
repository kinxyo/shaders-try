const std = @import("std");
const Io = std.Io;
const cpushaders = @import("cpushaders");
const T = @import("types.zig");
const win = @import("window.zig");

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const io = init.io;
    const env = init.environ_map;

    // 1. Connect to wayland (read env, form a path and open a socket connection on it)
    var conn: T.Connection = try .connect(gpa, io, env);
    defer conn.deinit();

    // 2. Memory for storing wayland responses
    var state: T.State = .{ .width = 1920, .height = 1080 };
    try win.init_state(&conn, &state);
    const compositor = state.compositor orelse return error.NoCompositor;
    const wm_base = state.wm_base orelse return error.NoXdgWmBase;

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

    var count: usize = 0;

    while (state.running) {
        if (state.configured and presenter.ready()) {
            if (try pool.acquire(state.width, state.height, .xrgb8888)) |buffer| {
                draw(buffer, y, x);
                try presenter.present(buffer, .{});
                std.debug.print("drawn and flushed {d} times!\n", .{count});
                count += 1; // TODO: remove unnecessary writes and flushes
            }
        }
        _ = try conn.dispatch();
    }
}

fn draw(buffer: *T.present.Buffer, y: u32, x: u32) void {
    var color: u32 = 0;
    color = (0xFF << 16);

    var buf: []align(1) u32 = @ptrCast(buffer.pixels());
    buf[y * buffer.stride / 4 + x] = color;
}
