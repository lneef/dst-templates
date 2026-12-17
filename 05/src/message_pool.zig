const std = @import("std");
const assert = std.debug.assert;
const Allocator = std.mem.Allocator;
const List = std.SinglyLinkedList;

pub const MessageBuffer = struct {
    head_room: u16,
    data_len: u16,
    data_off: u16,
    refcnt: u16,
    next: List.Node,

    pub const data_alignment = 16;

    comptime {
        assert(@sizeOf(MessageBuffer) == 16);
        assert(@sizeOf(MessageBuffer) % data_alignment == 0);
    }

    pub fn mtod(self: *MessageBuffer, comptime T: type) *T {
        return self.mtod_offset(T, 0);
    }

    pub fn mtod_offset(self: *MessageBuffer, comptime T: type, offset: u16) *T {
        comptime assert(@alignOf(T) <= data_alignment);
        assert(self.refcnt > 0);
        assert(self.data_off >= @sizeOf(MessageBuffer));
        const bytes: [*]u8 = @ptrCast(self);
        return @ptrCast(@alignCast(bytes + self.data_off + offset));
    }

    pub fn copy_from(self: *MessageBuffer, source: *const MessageBuffer) void {
        assert(self != source);
        assert(self.refcnt > 0);
        assert(source.refcnt > 0);
        assert(self.data_off >= @sizeOf(MessageBuffer));
        assert(source.data_off >= @sizeOf(MessageBuffer));

        const dst: [*]u8 = @ptrCast(self);
        const src: [*]const u8 = @ptrCast(source);
        @memcpy(
            dst[self.data_off..][0..source.data_len],
            src[source.data_off..][0..source.data_len],
        );
        self.data_len = source.data_len;
    }

    pub fn ref(self: *MessageBuffer) void {
        assert(self.refcnt > 0);
        self.refcnt += 1;
    }
};

pub const MessagePool = struct {
    buffer: []align(MessageBuffer.data_alignment) u8,
    free_list: List,
    mbuf_size: usize,
    buf_len: u16,

    pub fn init(gpa: Allocator, size: u32, buf_len: u16) Allocator.Error!*MessagePool {
        assert(size > 0);
        assert(buf_len > 0);

        const mbuf_size = std.mem.alignForward(
            usize,
            @sizeOf(MessageBuffer) + @as(usize, buf_len),
            MessageBuffer.data_alignment,
        );
        const total_bytes = std.math.mul(usize, size, mbuf_size) catch return error.OutOfMemory;

        const self = try gpa.create(MessagePool);
        errdefer gpa.destroy(self);

        const buffer = try gpa.alignedAlloc(
            u8,
            .fromByteUnits(MessageBuffer.data_alignment),
            total_bytes,
        );

        var free_list: List = .{};
        for (0..size) |index| {
            const mbuf: *MessageBuffer = @ptrCast(@alignCast(&buffer[index * mbuf_size]));
            mbuf.refcnt = 0;
            free_list.prepend(&mbuf.next);
        }

        self.* = .{
            .buffer = buffer,
            .free_list = free_list,
            .mbuf_size = mbuf_size,
            .buf_len = buf_len,
        };
        return self;
    }

    pub fn deinit(self: *MessagePool, gpa: Allocator) void {
        var offset: usize = 0;
        while (offset < self.buffer.len) : (offset += self.mbuf_size) {
            const mbuf: *const MessageBuffer = @ptrCast(@alignCast(&self.buffer[offset]));
            assert(mbuf.refcnt == 0);
        }

        gpa.free(self.buffer);
        self.* = undefined;
        gpa.destroy(self);
    }

    pub fn contains(self: *const MessagePool, mbuf: *const MessageBuffer) bool {
        const addr = @intFromPtr(mbuf);
        const base = @intFromPtr(self.buffer.ptr);
        return addr >= base and
            addr < base + self.buffer.len and
            (addr - base) % self.mbuf_size == 0;
    }

    pub fn alloc(self: *MessagePool) error{OutOfBuffers}!*MessageBuffer {
        const node = self.free_list.popFirst() orelse return error.OutOfBuffers;
        const mbuf: *MessageBuffer = @fieldParentPtr("next", node);
        assert(mbuf.refcnt == 0);
        mbuf.* = .{
            .head_room = 0,
            .data_len = 0,
            .data_off = @sizeOf(MessageBuffer),
            .refcnt = 1,
            .next = .{},
        };
        return mbuf;
    }

    pub fn release(self: *MessagePool, mbuf: *MessageBuffer) void {
        assert(self.contains(mbuf));
        assert(mbuf.refcnt > 0);

        mbuf.refcnt -= 1;
        if (mbuf.refcnt == 0) {
            const bytes: [*]u8 = @ptrCast(mbuf);
            @memset(bytes[@sizeOf(MessageBuffer)..][0..self.buf_len], undefined);
            mbuf.head_room = undefined;
            mbuf.data_len = undefined;
            mbuf.data_off = undefined;
            self.free_list.prepend(&mbuf.next);
        }
    }
};
