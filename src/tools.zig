const std = @import("std");
const T = @import("types.zig");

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

    pub fn give(self: *const Color) u32 {
        return (@as(u32, self.r) << 16) | (@as(u32, self.g) << 8) | @as(u32, self.b);
    }

    pub fn log(self: *const Color) void {
        std.debug.print("r: {d}, g: {d}, b: {d}\n", .{ self.r, self.g, self.b });
    }
};

pub fn drawHLine(buffer: T.Buffer, y: u32, x: u32, color: u32, len: u32) void {
    for (x..x + len) |i| {
        drawPoint(buffer, y, @intCast(i), color);
    }
}

pub fn drawVLine(buffer: T.Buffer, y: u32, x: u32, color: u32, len: u32) void {
    for (y..y + len) |i| {
        drawPoint(buffer, @intCast(i), x, color);
    }
}

pub fn drawPoint(buffer: T.Buffer, y: u32, x: u32, color: u32) void {
    const buf: []align(1) u32 = @ptrCast(buffer.buf);
    buf[y * buffer.stride / 4 + x] = color;
}
