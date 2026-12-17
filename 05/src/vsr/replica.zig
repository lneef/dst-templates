const std = @import("std");
const msg = @import("../message_pool.zig");
const wire = @import("../kv/wire.zig");
const constants = @import("../constants.zig");
const Command = @import("header.zig").Command;
const Header = @import("header.zig").Header;
const Log = @import("log.zig").Log;
const Body = @import("../kv.zig").Body;
const assert = std.debug.assert;

pub const Request = extern struct {
    header: Header,
    body: Body,

    comptime {
        assert(@sizeOf(Request) == 72);
        assert(std.meta.hasUniqueRepresentation(Request));
    }
};

pub const Prepare = Request;

pub fn Replica(comptime _: type, comptime _: type) type {
    return struct {};
}
