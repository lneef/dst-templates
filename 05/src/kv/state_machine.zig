const std = @import("std");
const assert = std.debug.assert;
const Allocator = std.mem.Allocator;

const Hashtable = @import("hashtable.zig").Hashtable;
const wire = @import("wire.zig");

pub const StateMachine = struct {
    table: Hashtable,

    pub const Operation = wire.Operation;

    pub fn init(gpa: Allocator, bucket_count: usize, node_count: u32) Allocator.Error!StateMachine {
        return .{ .table = try .init(gpa, bucket_count, node_count) };
    }

    pub fn deinit(self: *StateMachine, gpa: Allocator) void {
        self.table.deinit(gpa);
        self.* = undefined;
    }

    pub fn input_valid(operation: Operation, input: []const u8) bool {
        return input.len == operation.event_size();
    }

    pub fn apply(self: *StateMachine, operation: Operation, input: []const u8, output: []u8) usize {
        assert(input_valid(operation, input));

        switch (operation) {
            inline else => |op| {
                const Event = op.EventType();
                const Result = op.ResultType();
                assert(input.len == @sizeOf(Event));
                assert(output.len >= @sizeOf(Result));

                const event = std.mem.bytesToValue(Event, input);
                const result: Result = switch (op) {
                    .put => if (self.table.put(event.key, event.value))
                        .{ .status = .ok }
                    else |err| switch (err) {
                        error.OutOfNodes => .{ .status = .full },
                    },
                    .get => if (self.table.get(event.key)) |value|
                        .{ .status = .ok, .value = value }
                    else
                        .{ .status = .not_found },
                    .remove => .{
                        .status = if (self.table.remove(event.key)) .ok else .not_found,
                    },
                };
                assert(result.valid());

                @memcpy(output[0..@sizeOf(Result)], std.mem.asBytes(&result));
                return @sizeOf(Result);
            },
        }
    }
};
