-module(websocket_ffi).
-export([mark_closed/0, is_closed/0, unsafe_coerce/1]).

%% @doc Marks the WebSocket owned by this process as closed.
mark_closed() ->
    put(hinoto_websocket_closed, true),
    nil.

is_closed() ->
    get(hinoto_websocket_closed) =:= true.

%% @doc Unsafe cast for Erlang/Dynamic values. Erlang is dynamically typed,
%% so this is a no-op at runtime.
unsafe_coerce(Value) -> Value.
