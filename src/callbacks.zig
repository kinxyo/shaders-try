//! This is probably the worst thing to do -- separating callbacks from their sibiling logic
//! but here it makes sense since they are boilerplate and i dont really understand or care what they do.

const std = @import("std");
const T = @import("types.zig");
const Key = @import("keys.zig").Key;
