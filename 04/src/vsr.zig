const header = @import("vsr/header.zig");
const message_pool = @import("message_pool.zig");

pub const Header = header.Header;
pub const Process = header.Process;
pub const MessageBuffer = message_pool.MessageBuffer;
pub const MessagePool = message_pool.MessagePool;

test {
    const testing = @import("std").testing;
    inline for (.{ Header, MessageBuffer, MessagePool }) |T| testing.refAllDecls(T);
    _ = @import("testing/cluster/message_bus_echo_test.zig");
}
