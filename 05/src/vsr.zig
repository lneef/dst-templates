const header = @import("vsr/header.zig");
const message_pool = @import("message_pool.zig");
const replica = @import("vsr/replica.zig");
const log = @import("vsr/log.zig");

pub const constants = @import("constants.zig");
pub const Header = header.Header;
pub const Process = header.Process;
pub const MessageBuffer = message_pool.MessageBuffer;
pub const MessagePool = message_pool.MessagePool;
pub const Replica = replica.Replica;
pub const Request = replica.Request;

test {
    const testing = @import("std").testing;
    const Network = @import("testing/cluster/network.zig").Network;
    const MessageBus = @import("testing/cluster/message_bus.zig").MessageBus(Network);
    const TimeSim = @import("testing/time.zig").TimeSim;
    inline for (.{
        Header,
        MessageBuffer,
        MessagePool,
        log.Log,
        Replica(MessageBus, TimeSim),
    }) |T| testing.refAllDecls(T);
    _ = @import("testing/cluster/message_bus_echo_test.zig");
}
