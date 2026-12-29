////
//// WebSocket support for Hinoto.
////
//// This module provides runtime-agnostic WebSocket types and helpers.
//// Runtime-specific upgrade functions live in each runtime module.
////

import gleam/dynamic.{type Dynamic}
import gleam/javascript/promise.{type Promise}

@target(erlang)
import gleam/erlang/process.{type Pid, type Subject}
@target(erlang)
import mist

/// Opaque type representing a WebSocket connection.
///
/// The internal representation differs by runtime, but the public API is the same
/// across all supported targets.
pub opaque type WebSocket {
  WebSocket(inner: Dynamic)
}

/// Represents an incoming WebSocket message.
pub type WebSocketMessage {
  /// Text message payload.
  Text(String)

  /// Binary message payload.
  Binary(BitArray)

  /// Close event with status code and reason.
  Close(code: Int, reason: String)

  /// Ping frame.
  Ping

  /// Pong frame.
  Pong
}

/// Promise-based WebSocket handler for JavaScript runtimes.
pub type WebSocketHandler(state, ctx) {
  WebSocketHandler(
    on_open: fn(WebSocket, state, ctx) -> Promise(state),
    on_message: fn(WebSocket, state, ctx, WebSocketMessage) -> Promise(state),
    on_close: fn(WebSocket, state, ctx) -> Promise(Nil),
  )
}

/// Synchronous WebSocket handler for Erlang/Mist runtime.
pub type SyncWebSocketHandler(state, ctx) {
  SyncWebSocketHandler(
    on_open: fn(WebSocket, state, ctx) -> state,
    on_message: fn(WebSocket, state, ctx, WebSocketMessage) -> state,
    on_close: fn(WebSocket, state, ctx) -> Nil,
  )
}

/// Creates a promise-based WebSocket handler for JavaScript runtimes.
pub fn handler(
  on_open on_open: fn(WebSocket, state, ctx) -> Promise(state),
  on_message on_message: fn(WebSocket, state, ctx, WebSocketMessage) ->
    Promise(state),
  on_close on_close: fn(WebSocket, state, ctx) -> Promise(Nil),
) -> WebSocketHandler(state, ctx) {
  WebSocketHandler(on_open:, on_message:, on_close:)
}

/// Creates a synchronous WebSocket handler for Erlang/Mist runtime.
pub fn sync_handler(
  on_open on_open: fn(WebSocket, state, ctx) -> state,
  on_message on_message: fn(WebSocket, state, ctx, WebSocketMessage) -> state,
  on_close on_close: fn(WebSocket, state, ctx) -> Nil,
) -> SyncWebSocketHandler(state, ctx) {
  SyncWebSocketHandler(on_open:, on_message:, on_close:)
}

@target(javascript)
/// Turns a synchronous handler into a promise-based one.
///
/// Handlers written with `sync_handler` can then be shared between Erlang and
/// JavaScript, as long as they do not need to wait for a promise.
pub fn from_sync(
  handler: SyncWebSocketHandler(state, ctx),
) -> WebSocketHandler(state, ctx) {
  WebSocketHandler(
    on_open: fn(socket, state, ctx) {
      promise.resolve(handler.on_open(socket, state, ctx))
    },
    on_message: fn(socket, state, ctx, message) {
      promise.resolve(handler.on_message(socket, state, ctx, message))
    },
    on_close: fn(socket, state, ctx) {
      promise.resolve(handler.on_close(socket, state, ctx))
    },
  )
}

/// Wraps a runtime-specific socket into the common WebSocket type.
pub fn wrap(inner: Dynamic) -> WebSocket {
  WebSocket(inner)
}

@target(javascript)
/// Sends a text frame over the WebSocket.
@external(javascript, "./websocket_ffi.mjs", "sendText")
pub fn send_text(socket: WebSocket, text: String) -> Nil

@target(erlang)
/// Sends a text frame over the WebSocket.
///
/// This may be called from any process. It does nothing once the connection is
/// closed.
pub fn send_text(socket: WebSocket, text: String) -> Nil {
  send(socket, SendText(text))
}

@target(javascript)
/// Sends a binary frame over the WebSocket.
@external(javascript, "./websocket_ffi.mjs", "sendBinary")
pub fn send_binary(socket: WebSocket, data: BitArray) -> Nil

@target(erlang)
/// Sends a binary frame over the WebSocket.
///
/// This may be called from any process. It does nothing once the connection is
/// closed.
pub fn send_binary(socket: WebSocket, data: BitArray) -> Nil {
  send(socket, SendBinary(data))
}

@target(javascript)
/// Closes the WebSocket connection.
@external(javascript, "./websocket_ffi.mjs", "close")
pub fn close(socket: WebSocket) -> Nil

@target(erlang)
/// Closes the WebSocket connection.
///
/// This may be called from any process. The connection closes after the callback
/// that is currently running, and `on_close` is called as usual.
pub fn close(socket: WebSocket) -> Nil {
  process.send(to_mist_socket(socket).commands, CloseSocket)
}

@target(erlang)
/// Something to do in the process that owns a Mist connection.
@internal
pub type Command {
  SendText(String)
  SendBinary(BitArray)
  CloseSocket
}

@target(erlang)
/// Mist can only write to a WebSocket from the process that owns it, so other
/// processes send it a `Command` instead.
type MistSocket {
  MistSocket(
    owner: Pid,
    commands: Subject(Command),
    connection: mist.WebsocketConnection,
  )
}

@target(erlang)
/// Wraps a Mist connection. Must be called from the process that owns it, which
/// then has to pass everything sent to `commands` to `run_command`.
@internal
pub fn from_mist(
  connection: mist.WebsocketConnection,
  commands: Subject(Command),
) -> WebSocket {
  MistSocket(owner: process.self(), commands:, connection:)
  |> unsafe_coerce
  |> wrap
}

@target(erlang)
/// Marks the connection owned by this process as closed.
///
/// Mist frees the compression context before it calls `on_close`, and writing
/// after that would crash the process.
@external(erlang, "websocket_ffi", "mark_closed")
@internal
pub fn mark_closed() -> Nil

@target(erlang)
@external(erlang, "websocket_ffi", "is_closed")
fn is_closed() -> Bool

@target(erlang)
fn send(socket: WebSocket, command: Command) -> Nil {
  let MistSocket(owner:, commands:, connection:) = to_mist_socket(socket)
  case process.self() == owner {
    False -> process.send(commands, command)
    True ->
      case is_closed() {
        True -> Nil
        False -> write(connection, command)
      }
  }
}

@target(erlang)
fn write(connection: mist.WebsocketConnection, command: Command) -> Nil {
  // A failed write means that the peer is gone. Mist then calls `on_close`.
  let _ = case command {
    SendText(text) -> mist.send_text_frame(connection, text)
    SendBinary(data) -> mist.send_binary_frame(connection, data)
    CloseSocket -> Ok(Nil)
  }
  Nil
}

@target(erlang)
/// Runs a command that another process sent. Returns False if the connection
/// should be closed.
@internal
pub fn run_command(socket: WebSocket, command: Command) -> Bool {
  case command {
    CloseSocket -> False
    SendText(_) | SendBinary(_) -> {
      send(socket, command)
      True
    }
  }
}

@target(erlang)
fn to_mist_socket(socket: WebSocket) -> MistSocket {
  let WebSocket(inner) = socket
  from_dynamic(inner)
}

@target(erlang)
@external(erlang, "websocket_ffi", "unsafe_coerce")
fn from_dynamic(inner: Dynamic) -> MistSocket

@target(erlang)
/// Casts an Erlang term to `Dynamic`.
///
/// Erlang is dynamically typed, so this is a no-op at runtime. It exists so
/// runtime modules can pass opaque values (such as Mist's
/// `WebsocketConnection`) through the common `WebSocket` wrapper.
@external(erlang, "websocket_ffi", "unsafe_coerce")
pub fn unsafe_coerce(value: a) -> Dynamic
