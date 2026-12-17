const hashtable = @import("kv/hashtable.zig");
const wire = @import("kv/wire.zig");
const constants = @import("constants.zig");
const std = @import("std");
const assert = std.debug.assert;

pub const StateMachine = @import("kv/state_machine.zig").StateMachine;

pub const Hashtable = hashtable.Hashtable;
pub const Key = hashtable.Key;
pub const Value = hashtable.Value;

pub const Operation = wire.Operation;

pub const Put = wire.Put;
pub const Get = wire.Get;
pub const Remove = wire.Remove;

pub const PutResult = wire.PutResult;
pub const PutStatus = wire.PutStatus;
pub const GetResult = wire.GetResult;
pub const GetStatus = wire.GetStatus;
pub const RemoveResult = wire.RemoveResult;
pub const RemoveStatus = wire.RemoveStatus;

pub const Body = extern struct {
    operation: wire.Operation,
    reserved: [7]u8 = @splat(0),
    event: [constants.event_size_max]u8,

    comptime {
        assert(@sizeOf(Body) == 24);
        assert(std.meta.hasUniqueRepresentation(Body));
    }

    pub fn valid(self: *const Body) bool {
        return std.mem.allEqual(u8, &self.reserved, 0) and
            std.mem.allEqual(u8, self.event[self.operation.event_size()..], 0);
    }
};
