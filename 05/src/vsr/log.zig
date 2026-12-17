const std = @import("std");
const constants = @import("../constants.zig");
const assert = std.debug.assert;

/// Log holding Prepare Requests sorted by `op`
/// Feel free to adapt the interface to your needs
pub const Log = struct {
    /// Each log entry stores the full prepare message
    const Entry = [constants.max_log_entry_size]u8;

    entries: []Entry,
    /// the op of the most recent entry
    op_number: u64,
    /// The commit-number <k>: the highest op that is committed
    commit_number: u64,
    /// The highest op-number that fits into the log.
    op_max: u64,

    pub fn init(gpa: std.mem.Allocator, capacity: usize, op_max: u64) !Log {
        assert(std.math.isPowerOfTwo(capacity));
        assert(op_max <= capacity);
        const entries = try gpa.alloc(Entry, capacity);
        return .{
            .entries = entries,
            .op_number = 0,
            .commit_number = 0,
            .op_max = op_max,
        };
    }

    pub fn deinit(self: *Log, gpa: std.mem.Allocator) void {
        gpa.free(self.entries);
    }

    /// The slot that holds `op`
    fn get_entry(self: *const Log, op: u64) *Entry {
        assert(op >= constants.min_op);
        assert(op <= self.op_max);
        return &self.entries[op - 1];
    }

    fn write(self: *Log, op: u64, comptime T: type, value: *const T) void {
        comptime assert(@sizeOf(T) <= constants.max_log_entry_size);
        const entry = self.get_entry(op);
        @memcpy(entry[0..@sizeOf(T)], std.mem.asBytes(value));
    }

    /// Whether `op` is in the log, i.e. this replica has prepared it.
    pub fn contains(self: *const Log, op: u64) bool {
        return op <= self.op_number;
    }

    /// Whether the next op-number would not fit into the log.
    pub fn full(self: *const Log) bool {
        return self.op_number == self.op_max;
    }

    /// Appends the next prepare message in op-order
    pub fn append(self: *Log, op: u64, comptime T: type, value: *const T) void {
        assert(op == self.op_number + 1);
        self.write(op, T, value);
        self.op_number = op;
    }

    /// Marks `op` as committed
    pub fn commit(self: *Log, op: u64) void {
        assert(op == self.commit_number + 1);
        assert(self.contains(op));
        self.commit_number = op;
    }

    /// Get the logged entry for `op`
    pub fn get(self: *const Log, op: u64, comptime T: type) T {
        assert(self.contains(op));
        comptime {
            assert(@sizeOf(T) <= 256); // Should not be insanely big
        }
        return std.mem.bytesToValue(T, self.get_entry(op)[0..@sizeOf(T)]);
    }
};
