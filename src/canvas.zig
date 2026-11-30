//! Drawing into a block of pixels. Knows nothing about windows.

const std = @import("std");

const Canvas = @This();

/// `width * height` pixels, xrgb8888, row after row with no padding.
pixels: []u32,
width: u32,
height: u32,

pub const Color = struct {
    r: u8,
    g: u8,
    b: u8,

    pub fn new(r: u8, g: u8, b: u8) Color {
        return .{
            .r = r,
            .g = g,
            .b = b,
        };
    }

    pub fn value(self: *const Color) u32 {
        return (@as(u32, self.r) << 16) | (@as(u32, self.g) << 8) | @as(u32, self.b);
    }

    pub fn log(self: *const Color) void {
        std.debug.print("r: {d}, g: {d}, b: {d}\n", .{ self.r, self.g, self.b });
    }
};

/// Sets one pixel. Points outside the canvas are ignored.
pub fn drawPoint(self: Canvas, x: u32, y: u32, color: u32) void {
    if (x >= self.width or y >= self.height) return;
    self.pixels[y * self.width + x] = color;
}

pub fn drawHLine(self: Canvas, x: u32, y: u32, color: u32, len: u32) void {
    for (x..x + len) |i| {
        self.drawPoint(@intCast(i), y, color);
    }
}

pub fn drawVLine(self: Canvas, x: u32, y: u32, color: u32, len: u32) void {
    for (y..y + len) |i| {
        self.drawPoint(x, @intCast(i), color);
    }
}

test "lines land in the right pixels and stop at the edges" {
    var pixels: [4 * 3]u32 = @splat(0);
    const canvas: Canvas = .{ .pixels = &pixels, .width = 4, .height = 3 };

    canvas.drawHLine(2, 0, 1, 10); // runs off the right edge
    canvas.drawVLine(0, 1, 2, 10); // runs off the bottom

    try std.testing.expectEqualSlices(u32, &.{
        0, 0, 1, 1,
        2, 0, 0, 0,
        2, 0, 0, 0,
    }, &pixels);
}
