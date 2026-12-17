# dst-templates

Exercise templates for the course **Designing, Specifying, and Testing Distributed
Systems** (DST), written in [Zig](https://ziglang.org/).

## Templates

| #    | Topic         | Task                                                                        | Entry point                                                |
| ---- | ------------- | --------------------------------------------------------------------------- | ---------------------------------------------------------- |
| `01` | Zig intro     | Implement a hash table with open addressing                                 | [`01/src/hashtable.zig`](01/src/hashtable.zig)             |
| `02` | State machine | Implement a key-value state machine: hash table, wire format, apply         | [`02/src/kv.zig`](02/src/kv.zig)                           |
| `03` | Message bus   | Implement a message pool and its buffers                                    | [`03/src/vsr/message_bus.zig`](03/src/message_pool.zig)    |
| `04` | Deterministic Message bus | Implement the Deterministic Message Bus | [`04/src/testing`](04/src/testing/) | 
| `05` | Viewstamped Replication | Implement the replica: normal operation and state transfer(You dont need to implement the up-call) | [`05/src/vsr/replica.zig`](05/src/vsr/replica.zig) |
