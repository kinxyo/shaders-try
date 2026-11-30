const std = @import("std");
const protocols = @import("wayland-protocols");
const wl = protocols.wl;
const xdg = protocols.xdg;

pub const State = struct {
    compositor: ?wl.Compositor = null,
    wl_shm: ?wl.Shm = null,
    wm_base: ?xdg.WmBase = null,
    seat: ?wl.Seat = null,
    keyboard: ?wl.Keyboard = null,
    input: @import("input.zig") = .{},

    width: u32,
    height: u32,
    /// The first configure has been acknowledged, so buffers may be attached.
    configured: bool = false,
    running: std.atomic.Value(bool) = .init(true),

    pub fn log(self: *const State) void {
        std.log.debug("State:", .{});
        std.log.debug("\tcompositor: {}", .{self.compositor != null});
        std.log.debug("\tshm: {}", .{self.wl_shm != null});
        std.log.debug("\twlbase: {}", .{self.wm_base != null});
        std.log.debug("\twidth: {}", .{self.width});
        std.log.debug("\theight: {}", .{self.height});
        std.log.debug("\tconfigured: {}", .{self.configured});
        std.log.debug("\trunning: {}", .{self.running.load(.acquire)});
    }
};
