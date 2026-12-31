-module(server_component_ffi).
-export([current_pid/0, new_ref/0, notify/2, await_notify/2]).

%% Erlang FFI for closing a server component. The module avoids a runtime
%% dependency on `gleam_erlang` so the package can keep it as a dev dependency.

%% The pid of the calling process.
current_pid() ->
    erlang:self().

new_ref() ->
    erlang:make_ref().

%% Tells the process that owns `Pid` that `Ref` was reached.
notify(Pid, Ref) ->
    Pid ! {hinoto_lustre_ack, Ref},
    nil.

%% Waits for `notify/2` to reach this process, or for `Timeout` milliseconds to
%% pass, whichever comes first.
await_notify(Ref, Timeout) ->
    receive
        {hinoto_lustre_ack, Ref} ->
            nil
    after Timeout ->
        nil
    end.
