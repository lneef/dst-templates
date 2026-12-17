const std = @import("std");
const assert = std.debug.assert;

/// Feel free to adapt the interface to your needs
pub const Process = union(enum) { replica: u8, client: u64 };

pub const Command = enum(u8) {
    commit,
    reply,
    request,
    prepare,
    prepare_ok,
    get_state,
    new_state,
};

pub const Header = extern struct {
    op: u64 = 0, // op-number <n>
    commit: u64 = 0, // commit number <k>
    client: u64 = 0, // client id <c>
    request: u64 = 0, // request number
    size: u32 = @sizeOf(Header), // size of the whole message
    view: u32, // current view <v>
    replica: u8 = 0, // id of the sending replica
    command: Command, // VSR command -- see the list above
    reserved: [6]u8 = @splat(0), //padding

    comptime {
        assert(@offsetOf(Header, "op") == 0);
        assert(@sizeOf(Header) == 48);
        assert(std.meta.hasUniqueRepresentation(Header));
    }

    pub fn valid(self: Header) bool {
        return std.mem.allEqual(u8, &self.reserved, 0) and
            self.size >= @sizeOf(Header) and
            (self.command != .request or self.client != 0);
    }

    pub fn sender(self: Header) Process {
        assert(self.valid());
        return switch (self.command) {
            .request => .{ .client = self.client },
            .commit,
            .reply,
            .prepare,
            .prepare_ok,
            .get_state,
            .new_state,
            => .{ .replica = self.replica },
        };
    }

    pub fn format(self: Header, writer: *std.Io.Writer) std.Io.Writer.Error!void {
        try std.json.Stringify.value(self, .{}, writer);
    }

    pub fn jsonStringify(self: Header, json: *std.json.Stringify) std.json.Stringify.Error!void {
        try json.beginObject();
        const fields = .{
            "op",
            "commit",
            "client",
            "request",
            "size",
            "view",
            "replica",
            "command",
        };
        inline for (fields) |name| {
            try json.objectField(name);
            try json.write(@field(self, name));
        }
        try json.endObject();
    }
};
