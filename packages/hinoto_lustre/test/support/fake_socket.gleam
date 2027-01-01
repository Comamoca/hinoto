//// Helpers for tests that need a WebSocket without a network connection.

@target(javascript)
import gleam/dynamic.{type Dynamic}

@target(javascript)
/// Creates a fake socket handle that records the text frames sent to it.
@external(javascript, "./fake_socket_ffi.mjs", "create")
pub fn new() -> Dynamic

@target(javascript)
/// Returns the text frames sent to the fake socket, in order.
@external(javascript, "./fake_socket_ffi.mjs", "sent")
pub fn sent(socket: Dynamic) -> List(String)

@target(javascript)
/// Tells whether the server closed the fake socket.
@external(javascript, "./fake_socket_ffi.mjs", "isClosed")
pub fn is_closed(socket: Dynamic) -> Bool
