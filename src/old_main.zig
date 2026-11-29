const std = @import("std");
const Io = std.Io;
const cpushaders = @import("cpushaders");
const T = @import("types.zig");
const t = @import("tools.zig");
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

    // Save somewhere
    // Golden Yellow Orange IDK (255, 125, 100)
    // Golden Yellow Orange IDK (255, 125, 100)

    var c: t.Color = .new(255, 255, 0);

    while (window.isRunning()) {
        if (try window.acquire()) |buffer| {
            t.drawVLine(buffer, 50, 50, c.give(), 500);
            t.drawHLine(buffer, 50, 50, c.give(), 500);
            t.drawVLine(buffer, 50, 550, c.give(), 500);
            t.drawHLine(buffer, 550, 50, c.give(), 500);
            try window.present(buffer);
        }
        try window.dispatch();
    }
}

// TODO: translate tuilip's drawLine and drawRect here for GUI.

fn onKey(program_running: *bool, k: T.Key) void {
    switch (k) {
        .esc => program_running.* = false,
        .up => {
            std.debug.print("user press up arrow key", .{});
        },
        else => {},
    }
}
