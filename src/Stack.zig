pub fn Stack(comptime CAP: usize, comptime T: type) type {
    return struct {
        const Self = @This();

        buf: [CAP]T = undefined,
        len: usize = 0,

        fn isEmpty(self: *const Self) bool {
            return self.len == 0;
        }

        fn push(self: *Self, item: T) !void {
            if (self.len == CAP) return error.Overloaded;
            self.buf[self.len] = item;
            self.len += 1;
        }

        fn pop(self: *Self) ?T {
            if (self.len > 0) {
                self.len -= 1;
                return self.buf[self.len];
            } else {
                return null;
            }
        }
    };
}
