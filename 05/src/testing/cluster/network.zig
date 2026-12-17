const std = @import("std");
const assert = std.debug.assert;
const Allocator = std.mem.Allocator;

const vsr = @import("vsr");

const MessageBuffer = vsr.MessageBuffer;
const MessagePool = vsr.MessagePool;
const Header = vsr.Header;
const Process = vsr.Process;
const MessageBus = @import("message_bus.zig").MessageBus(Network);
const TimeSim = @import("../time.zig").TimeSim;

pub const Network = struct {
    time: *const TimeSim,
    pool: *MessagePool,
    packets: []Packet,
    packets_count: u32,
    delivering: []Packet,
    delivering_remaining: u32,
    last_tick: u64,
    replicas: []?*MessageBus,
    clients: Clients,

    const Clients = std.AutoHashMapUnmanaged(u64, *MessageBus);

    pub const Options = struct {
        replica_count: u8,
        client_count: u32,
        packets_max: u32,
        message_size_max: u16,
    };

    pub const Path = struct {
        source: Process,
        target: Process,
    };

    const Packet = struct {
        message: *MessageBuffer,
        path: Path,
        sent_tick: u64,
    };

    pub fn init(gpa: Allocator, time: *const TimeSim, options: Options) Allocator.Error!Network {
        assert(options.replica_count > 0);
        assert(options.packets_max > 0);
        assert(options.message_size_max >= @sizeOf(Header));

        const pool = try MessagePool.init(gpa, options.packets_max, options.message_size_max);
        errdefer pool.deinit(gpa);

        const packets = try gpa.alloc(Packet, options.packets_max);
        errdefer gpa.free(packets);

        const delivering = try gpa.alloc(Packet, options.packets_max);
        errdefer gpa.free(delivering);

        const replicas = try gpa.alloc(?*MessageBus, options.replica_count);
        errdefer gpa.free(replicas);
        @memset(replicas, null);

        var clients: Clients = .empty;
        try clients.ensureTotalCapacity(gpa, options.client_count);

        return .{
            .time = time,
            .pool = pool,
            .packets = packets,
            .packets_count = 0,
            .delivering = delivering,
            .delivering_remaining = 0,
            .last_tick = time.ticks,
            .replicas = replicas,
            .clients = clients,
        };
    }

    pub fn deinit(self: *Network, gpa: Allocator) void {
        assert(self.delivering_remaining == 0);

        for (self.packets[0..self.packets_count]) |packet| {
            self.pool.release(packet.message);
        }

        self.clients.deinit(gpa);
        gpa.free(self.replicas);
        gpa.free(self.delivering);
        gpa.free(self.packets);
        self.pool.deinit(gpa);
        self.* = undefined;
    }

    pub fn link(self: *Network, process: Process, bus: *MessageBus) void {
        assert(bus.pool.buf_len >= self.pool.buf_len);
        switch (process) {
            .replica => |replica| {
                assert(replica < self.replicas.len);
                assert(self.replicas[replica] == null);
                self.replicas[replica] = bus;
            },
            .client => |client| {
                assert(client != 0);
                self.clients.putAssumeCapacityNoClobber(client, bus);
            },
        }
    }

    pub fn unlink(self: *Network, process: Process) void {
        switch (process) {
            .replica => |replica| {
                assert(replica < self.replicas.len);
                self.replicas[replica] = null;
            },
            .client => |client| {
                assert(client != 0);
                _ = self.clients.remove(client);
            },
        }
    }

    /// The network copies the message, a packet is dropped when the network is full
    pub fn send_message(self: *Network, message: *MessageBuffer, path: Path) void {
        assert(!std.meta.eql(path.source, path.target));
        assert(self.process_valid(path.source));
        assert(self.process_valid(path.target));
        assert(message.data_len >= @sizeOf(Header));
        assert(message.mtod(Header).valid());
        assert(message.data_len == message.mtod(Header).size);
        assert(message.data_len <= self.pool.buf_len);
        assert(self.packets_count + self.delivering_remaining <= self.packets.len);

        if (self.packets_count + self.delivering_remaining == self.packets.len) return;

        const packet = self.pool.alloc() catch unreachable;
        packet.copy_from(message);
        self.packets[self.packets_count] = .{
            .message = packet,
            .path = path,
            .sent_tick = self.time.ticks,
        };
        self.packets_count += 1;
    }

    /// Delivers staged packets to recipients
    /// Compacts still-waiting packets backward to keep `packets` dense
    /// A packet that is sent while delivering waits for the next tick
    /// Callers must advance `time` before calling `tick`
    pub fn tick(self: *Network) void {
        const now = self.time.ticks;
        assert(now >= self.last_tick);
        self.last_tick = now;

        var deliver_count: u32 = 0;
        var waiting_count: u32 = 0;
        for (self.packets[0..self.packets_count]) |packet| {
            assert(packet.sent_tick <= now);
            if (packet.sent_tick < now) {
                self.delivering[deliver_count] = packet;
                deliver_count += 1;
            } else {
                self.packets[waiting_count] = packet;
                waiting_count += 1;
            }
        }
        self.packets_count = waiting_count;
        self.delivering_remaining = deliver_count;

        for (self.delivering[0..deliver_count]) |packet| {
            self.delivering_remaining -= 1;
            self.deliver(packet);
        }
        assert(self.delivering_remaining == 0);
    }

    fn deliver(self: *Network, packet: Packet) void {
        const target = switch (packet.path.target) {
            .replica => |replica| self.replicas[replica],
            .client => |client| self.clients.get(client),
        };
        if (target) |bus| {
            const message = bus.receive(packet.message);
            self.pool.release(packet.message);
            if (message) |received| bus.dispatch(received);
        } else {
            self.pool.release(packet.message);
        }
    }

    fn process_valid(self: *const Network, process: Process) bool {
        return switch (process) {
            .replica => |replica| replica < self.replicas.len,
            .client => |client| client != 0,
        };
    }
};
