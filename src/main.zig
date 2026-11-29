const std = @import("std");
const Connection = @import("wayland-client").Connection;
const protocols = @import("wayland-protocols");
const wl = protocols.wl;
const xdg = protocols.xdg;

const State = struct {
    compositor: ?wl.Compositor = null,
    wl_shm: ?wl.Shm = null,
    wm_base: ?xdg.WmBase = null,

    width: u32 = 640,
    height: u32 = 480,
    /// The first configure has been acknowledged, so buffers may be attached.
    configured: bool = false,
    running: bool = true,

    pub fn log(self: *const State) void {
        std.log.info("State:", .{});
        std.log.info("\tcompositor: {}", .{self.compositor != null});
        std.log.info("\tshm: {}", .{self.wl_shm != null});
        std.log.info("\twlbase: {}", .{self.wm_base != null});
        std.log.info("\twidth: {}", .{self.width});
        std.log.info("\theight: {}", .{self.height});
        std.log.info("\tconfigured: {}", .{self.configured});
        std.log.info("\trunning: {}", .{self.running});
    }
};

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;

    var conn: Connection = try .connect(gpa, init.io, init.environ_map);
    defer conn.deinit();
    const s = &conn.session;

    var state: State = .{};
    const registry = try (wl.Display{ .id = .display }).getRegistry(s);
    try conn.setListener(registry, &state, onRegistryEvent);
    try conn.roundtrip();

    state.log();

    const compositor = state.compositor orelse return error.NoCompositor;

    const surface = try compositor.createSurface(s);
    _ = surface;
}

fn onRegistryEvent(state: *State, conn: *Connection, registry: wl.Registry, event: wl.Registry.Event) !void {
    const global = switch (event) {
        .global => |g| g,
        .global_remove => return,
    };
    const s = &conn.session;
    if (std.mem.eql(u8, global.interface, "wl_compositor")) {
        state.compositor = try registry.bind(s, global.name, wl.Compositor, @min(global.version, 4));
    } else if (std.mem.eql(u8, global.interface, "wl_shm")) {
        state.wl_shm = try registry.bind(s, global.name, wl.Shm, 1);
    } else if (std.mem.eql(u8, global.interface, "xdg_wm_base")) {
        state.wm_base = try registry.bind(s, global.name, xdg.WmBase, @min(global.version, 2));
    }
}
