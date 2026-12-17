const std = @import("std");
const testing = std.testing;

const vsr = @import("vsr");

const MessageBuffer = vsr.MessageBuffer;
const MessagePool = vsr.MessagePool;
const Header = vsr.Header;
const Network = @import("network.zig").Network;
const MessageBus = @import("message_bus.zig").MessageBus(Network);
const TimeSim = @import("../time.zig").TimeSim;
const Process = vsr.Process;

const client_id = 100;
const server_replica = 0;
const packets_max = 2;
const messages_max = 2;
const message_size_max = 64;
const message_size = @sizeOf(Header) + @sizeOf(u64);

const Node = struct {
    bus: MessageBus,
    reply: ?u64 = null,

    fn init(gpa: std.mem.Allocator, bus: MessageBus) !*Node {
        const node = try gpa.create(Node);
        node.* = .{ .bus = bus };
        return node;
    }

    fn on_message(bus: *MessageBus, message: *MessageBuffer) void {
        const self: *Node = @fieldParentPtr("bus", bus);
        switch (bus.process) {
            .client => self.reply = message.mtod_offset(u64, @sizeOf(Header)).*,
            .replica => {
                const header = message.mtod(Header);
                const client = header.sender().client;
                header.client = 0;
                header.replica = server_replica;
                header.command = .reply;
                bus.send_to_client(client, message);
            },
        }
    }

    fn tick(self: *Node) !void {
        try self.bus.tick();
    }

    fn deinit(self: *Node, gpa: std.mem.Allocator) void {
        self.bus.deinit(gpa);
        gpa.destroy(self);
    }
};

fn tick(time: *TimeSim, network: *Network, client: *Node, server: *Node) !void {
    time.tick();
    network.tick();
    try client.tick();
    try server.tick();
}

test "the client sends a packet to the server and the server echoes it back" {
    const gpa = testing.allocator;

    var time: TimeSim = .init();
    var network: Network = try .init(gpa, &time, .{
        .replica_count = 1,
        .client_count = 1,
        .packets_max = packets_max,
        .message_size_max = message_size_max,
    });
    defer network.deinit(gpa);

    var client: *Node = try .init(gpa, try .init(
        gpa,
        try MessagePool.init(gpa, messages_max, message_size_max),
        .{ .client = client_id },
        Node.on_message,
        .{ .network = &network },
    ));
    defer client.deinit(gpa);

    var server: *Node = try .init(gpa, try .init(
        gpa,
        try MessagePool.init(gpa, messages_max, message_size_max),
        .{ .replica = server_replica },
        Node.on_message,
        .{ .network = &network },
    ));
    defer server.deinit(gpa);

    try client.bus.start();
    try server.bus.start();

    const payload: u64 = 42;
    {
        const message = try client.bus.pool.alloc();
        defer client.bus.pool.release(message);

        message.mtod(Header).* = .{
            .client = client_id,
            .size = message_size,
            .view = 0,
            .command = .request,
        };
        message.mtod_offset(u64, @sizeOf(Header)).* = payload;
        message.data_len = message_size;
        client.bus.send_to_replica(server_replica, message);
    }

    // The packet reaches the server with the first tick, the echo is then on its way.
    try tick(&time, &network, client, server);
    try testing.expectEqual(null, client.reply);
    try testing.expectEqual(1, network.packets_count);

    // The echo reaches the client with the second tick.
    try tick(&time, &network, client, server);
    try testing.expectEqual(payload, client.reply);
    try testing.expectEqual(0, network.packets_count);
}

test {
    inline for (.{ Network, MessageBus, TimeSim }) |T| testing.refAllDecls(T);
}
