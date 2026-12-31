-module(lustre_tcp_client).
-export([request/2, connect/2, send_text/2, send_close/1, receive_frame/2]).

%% A small HTTP and WebSocket client, so that the Mist tests go through a real
%% socket.

%% Sends a raw request and returns everything up to the end of the connection.
request(Port, Data) ->
    Socket = open(Port),
    ok = gen_tcp:send(Socket, Data),
    read_all(Socket, <<>>).

read_all(Socket, Acc) ->
    case gen_tcp:recv(Socket, 0, 3000) of
        {ok, Data} -> read_all(Socket, <<Acc/binary, Data/binary>>);
        {error, closed} -> Acc
    end.

open(Port) ->
    {ok, Socket} = gen_tcp:connect({127, 0, 0, 1}, Port, [binary, {active, false}]),
    Socket.

%% Opens a WebSocket. The frames use permessage-deflate if Deflate is true.
connect(Port, Deflate) ->
    Socket = open(Port),
    Extension = case Deflate of
        true -> <<"Sec-WebSocket-Extensions: permessage-deflate\r\n">>;
        false -> <<>>
    end,
    ok = gen_tcp:send(Socket, [
        <<"GET /ws HTTP/1.1\r\nHost: localhost\r\nUpgrade: websocket\r\n",
          "Connection: Upgrade\r\nSec-WebSocket-Version: 13\r\n",
          "Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\n">>,
        Extension, <<"\r\n">>]),
    <<"HTTP/1.1 101", _/binary>> = Head = read_head(Socket, <<>>),
    Deflate = binary:match(Head, <<"permessage-deflate">>) =/= nomatch,
    Inflate = zlib:open(),
    ok = zlib:inflateInit(Inflate, -15),
    {client, Socket, Inflate}.

read_head(Socket, Acc) ->
    case binary:longest_common_suffix([Acc, <<"\r\n\r\n">>]) of
        4 -> Acc;
        _ ->
            {ok, Byte} = gen_tcp:recv(Socket, 1, 3000),
            read_head(Socket, <<Acc/binary, Byte/binary>>)
    end.

send_text(Client, Text) -> send_frame(Client, 1, Text).

send_close(Client) -> send_frame(Client, 8, <<1000:16>>).

%% A zero mask leaves the payload as it is.
send_frame({client, Socket, _}, Opcode, Payload) when byte_size(Payload) < 126 ->
    ok = gen_tcp:send(Socket,
        <<1:1, 0:3, Opcode:4, 1:1, (byte_size(Payload)):7, 0:32, Payload/binary>>),
    nil.

receive_frame({client, Socket, Inflate}, Timeout) ->
    case gen_tcp:recv(Socket, 2, Timeout) of
        {ok, <<1:1, Compressed:1, 0:2, Opcode:4, 0:1, 126:7>>} ->
            {ok, <<Size:16>>} = gen_tcp:recv(Socket, 2, 3000),
            finish_frame(Socket, Inflate, Opcode, Compressed,
                read_payload(Socket, Size));
        {ok, <<1:1, Compressed:1, 0:2, Opcode:4, 0:1, 127:7>>} ->
            {ok, <<Size:64>>} = gen_tcp:recv(Socket, 8, 3000),
            finish_frame(Socket, Inflate, Opcode, Compressed,
                read_payload(Socket, Size));
        {ok, <<1:1, Compressed:1, 0:2, Opcode:4, 0:1, Size:7>>} ->
            finish_frame(Socket, Inflate, Opcode, Compressed,
                read_payload(Socket, Size));
        {error, closed} -> disconnected
    end.

finish_frame(_Socket, Inflate, Opcode, Compressed, Payload) ->
    Data = case Compressed of
        0 -> Payload;
        1 -> iolist_to_binary(
            zlib:inflate(Inflate, <<Payload/binary, 0, 0, 255, 255>>))
    end,
    case Opcode of
        1 -> {text_frame, Data};
        2 -> {binary_frame, Data};
        8 -> close_frame
    end.

read_payload(_, 0) -> <<>>;
read_payload(Socket, Size) ->
    {ok, Payload} = gen_tcp:recv(Socket, Size, 3000),
    Payload.
