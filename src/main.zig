const std = @import("std");
const Io = std.Io;
const cpushaders = @import("cpushaders");
const T = @import("types.zig");
const Window = @import("window.zig");

const WIDTH: u32 = 1920;
const HEIGHT: u32 = 1080;

pub fn main(init: std.process.Init) !void {
    var window: Window = undefined;
    try window.init(
        init,
        WIDTH,
        HEIGHT,
        onKey,
        "cpushaders",
        "name.cpushaders.in",
    );
    defer window.deinit();

    while (window.isRunning()) {
        if (try window.acquire()) |buffer| {
            drawPixel(buffer, 10, 10, 0xFF0000);
            try window.present(buffer);
        }
        try window.dispatch();
    }
}

// TODO: translate tuilip's drawLine and drawRect here for GUI.

fn drawPixel(buffer: Window.Buffer, y: u32, x: u32, color: u32) void {
    const buf: []align(1) u32 = @ptrCast(buffer.buf);
    buf[y * buffer.stride / 4 + x] = color;
}

fn onKey(program_running: *bool, k: T.Key) void {
    switch (k) {
        .esc => program_running.* = false,
        .up => {
            std.debug.print("user press up arrow key", .{});
        },
        else => {},
    }
}
