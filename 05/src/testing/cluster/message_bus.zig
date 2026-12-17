const std = @import("std");
const assert = std.debug.assert;
const Allocator = std.mem.Allocator;

const vsr = @import("vsr");

const MessageBuffer = vsr.MessageBuffer;
const MessagePool = vsr.MessagePool;
const Header = vsr.Header;
const Process = vsr.Process;

pub fn MessageBus(comptime Network: type) type {
    return struct {
        pool: *MessagePool,
        process: Process,
        on_message: OnMessage,
        network: *Network,

        const Self = @This();
        pub const OnMessage = *const fn (bus: *Self, message: *MessageBuffer) void;

        pub const Options = struct {
            network: *Network,
        };

        pub fn init(
            _: Allocator,
            pool: *MessagePool,
            process: Process,
            on_message: OnMessage,
            options: Options,
        ) Allocator.Error!Self {
            assert(pool.buf_len >= options.network.pool.buf_len);
            switch (process) {
                .replica => |replica| assert(replica < options.network.replicas.len),
                .client => |client| assert(client != 0),
            }

            return .{
                .pool = pool,
                .process = process,
                .on_message = on_message,
                .network = options.network,
            };
        }

        pub fn deinit(self: *Self, gpa: Allocator) void {
            self.network.unlink(self.process);
            self.pool.deinit(gpa);
            self.* = undefined;
        }

        pub fn start(self: *Self) Allocator.Error!void {
            self.network.link(self.process, self);
        }

        pub fn tick(_: *Self) Allocator.Error!void {}

        pub fn send_to_replica(self: *Self, replica: u8, message: *MessageBuffer) void {
            assert(replica < self.network.replicas.len);
            assert(self.pool.contains(message));
            assert(message.data_len >= @sizeOf(Header));
            if (self.process == .replica) assert(replica != self.process.replica);

            self.network.send_message(message, .{
                .source = self.process,
                .target = .{ .replica = replica },
            });
        }

        pub fn send_to_client(self: *Self, client: u64, message: *MessageBuffer) void {
            assert(self.process == .replica);
            assert(client != 0);
            assert(message.data_len >= @sizeOf(Header));
            assert(message.data_len == message.mtod(Header).size);

            self.network.send_message(message, .{
                .source = self.process,
                .target = .{ .client = client },
            });
        }

        pub fn receive(self: *Self, packet: *MessageBuffer) ?*MessageBuffer {
            assert(packet.data_len >= @sizeOf(Header));
            assert(packet.mtod(Header).valid());
            assert(packet.data_len == packet.mtod(Header).size);
            assert(packet.data_len <= self.pool.buf_len);

            const message = self.pool.alloc() catch return null;
            // Copies the network packet into this bus's pool
            message.copy_from(packet);
            return message;
        }

        /// Called by the network after releasing its packet buffer.
        pub fn dispatch(self: *Self, message: *MessageBuffer) void {
            assert(self.pool.contains(message));
            defer self.pool.release(message);

            self.on_message(self, message);
        }

        pub fn deliver(self: *Self, packet: *MessageBuffer) void {
            if (self.receive(packet)) |message| self.dispatch(message);
        }
    };
}
