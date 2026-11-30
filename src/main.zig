const std = @import("std");
const Window = @import("window.zig");
const Canvas = @import("canvas.zig");

pub fn main(init: std.process.Init) !void {
    var window: Window = undefined;
    try window.init(init, .{ .width = 1920, .height = 1080, .title = "cpushaders" });
    defer window.deinit();

    const canvas: Canvas = .{ .pixels = window.pixels, .width = window.width, .height = window.height };

    const length = 100;
    const speed = 10; // pixels per frame
    var pos_x: u32 = 0;
    var pos_y: u32 = 0;

    var r: u8 = 0;
    var g: u8 = 0;
    var b: u8 = 0;

    while (window.running) {
        if (window.frame_ready) {
            // `-|` stops at 0 and `@min` stops at the far edge.
            if (window.input.isDown(.left)) pos_x -|= speed;
            if (window.input.isDown(.right)) pos_x = @min(pos_x + speed, window.width - length);
            if (window.input.isDown(.up)) pos_y -|= speed;
            if (window.input.isDown(.down)) pos_y = @min(pos_y + speed, window.height - 1);

            const color: Canvas.Color = .new(r, g, b);
            @memset(canvas.pixels, 0); // or the old line stays behind
            canvas.drawHLine(pos_x, pos_y, color.value(), length);
            try window.present();
        }

        try window.dispatch();
        if (window.input.isDown(.esc)) break;
        if (window.input.isDown(.q)) r +%= 50;
        if (window.input.isDown(.w)) g +%= 50;
        if (window.input.isDown(.e)) b +%= 50;
    }
}

test {
    _ = @import("input.zig");
    _ = @import("canvas.zig");
}
