const constants = @import("../constants.zig");
pub const TimeSim = struct {
    ticks: u64 = 0,

    pub fn init() TimeSim {
        return .{};
    }

    pub fn tick(self: *TimeSim) void {
        self.ticks += 1;
    }

    pub fn now(self: *const TimeSim) u64 {
        return self.ticks * constants.tick_duration_us;
    }
};
