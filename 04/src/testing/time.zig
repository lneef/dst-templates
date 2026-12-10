const std = @import("std");

pub const TimeSim = struct {
    ticks: u64 = 0,

    pub fn init() TimeSim {
        return .{};
    }

    pub fn tick(self: *TimeSim) void {
        self.ticks += 1;
    }
};

pub const tick_duration_us = std.time.us_per_ms;
