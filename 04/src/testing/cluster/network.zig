const std = @import("std");
const assert = std.debug.assert;
const Allocator = std.mem.Allocator;

const vsr = @import("vsr");
const MessageBus = @import("message_bus.zig").MessageBus(Network);
const TimeSim = @import("../time.zig").TimeSim;

pub const Network = struct {};
