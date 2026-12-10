const std = @import("std");
const assert = std.debug.assert;

pub const Process = union(enum) { replica: u8, client: u64 };

pub const Header = extern struct {
    client: u64 = 0,
    size: u32 = @sizeOf(Header),
    replica: u8 = 0,
    reserved: [3]u8 = @splat(0),

    comptime {
        assert(@sizeOf(Header) == 16);
        assert(std.meta.hasUniqueRepresentation(Header));
    }

    pub fn valid(self: Header) bool {
        return std.mem.allEqual(u8, &self.reserved, 0) and
            self.size >= @sizeOf(Header) and
            !(self.client != 0 and self.replica != 0);
    }

    pub fn sender(self: Header) Process {
        assert(self.valid());
        return if (self.client == 0)
            .{ .replica = self.replica }
        else
            .{ .client = self.client };
    }
};
