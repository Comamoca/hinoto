-module(hinoto_body_ffi).
-export([identity/1, mark_as_read/1, decode_json/1]).

identity(Value) -> Value.

%% @doc Marks a request body as read. Returns false if it was marked before.
%% A connection process handles one request at a time, so remembering the last
%% request is enough and nothing piles up on keep-alive connections.
mark_as_read(Id) ->
    put(hinoto_body_read, Id) =/= Id.

decode_json(Bits) ->
    try
        {ok, json:decode(Bits)}
    catch
        error:unexpected_end ->
            {error, <<"Unexpected end of JSON input">>};
        error:{invalid_byte, Byte} ->
            {error, iolist_to_binary(io_lib:format("Invalid byte 0x~2.16.0B in JSON", [Byte]))};
        error:{unexpected_sequence, _} ->
            {error, <<"Invalid string in JSON">>}
    end.
