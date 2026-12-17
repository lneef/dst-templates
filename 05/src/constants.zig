const std = @import("std");
const wire = @import("kv/wire.zig");

// timeouts for a prepare_ok quorum in clock ticks
pub const prepare_timeout_ticks = 5;

// `op` 0 is reserved
pub const min_op: u64 = 1;

// number of replicas
pub const number_replicas = 3;

// maximal message size
pub const max_message_size: usize = 1400;

// maximal size of a request
pub const event_size_max = @max(@sizeOf(wire.Put), @sizeOf(wire.Get), @sizeOf(wire.Remove));

// maximal number of log entries (considered trace)
pub const max_log_entry_size = 128;

// duration of one simulated clock tick
pub const tick_duration_us = std.time.us_per_ms;

// prepare_ok timeout in ms
pub const prepare_timeout = tick_duration_us * prepare_timeout_ticks;

// timeout for one quorum heartbeat
pub const heartbeat_timeout_max = tick_duration_us * 500;

// send interval for `commit` messages
pub const heartbeat_interval = tick_duration_us * 100;
