-module(server_component_ffi).
-export([await_idle/2]).

%% Erlang FFI for closing a server component. The module avoids a runtime
%% dependency on `gleam_erlang` so the package can keep it as a dev dependency.

%% Waits until the runtime process has handled the messages it had, or until
%% `Timeout` milliseconds pass.
%%
%% A server component runtime queues its `on_disconnect` update to itself while
%% it handles the deregistration, so a shutdown sent after this returns lands
%% behind that update. Observing the process keeps the barrier free of any
%% registration, which would run `on_connect` again. Runtimes that are not a
%% plain subject, such as a named one, cannot be observed and return at once.
await_idle(Runtime, Timeout) ->
    case runtime_pid(Runtime) of
        undefined ->
            nil;
        Pid ->
            Deadline = erlang:monotonic_time(millisecond) + Timeout,
            poll(Pid, Deadline)
    end.

runtime_pid({subject, Pid, _Tag}) -> Pid;
runtime_pid(_) -> undefined.

%% A runtime in `waiting` has an empty mailbox and is blocked in `receive`, so
%% everything queued before, including the `on_disconnect` update, is done.
poll(Pid, Deadline) ->
    case erlang:process_info(Pid, status) of
        {status, waiting} ->
            nil;
        undefined ->
            %% The runtime is gone, so there is nothing left to wait for.
            nil;
        _ ->
            case erlang:monotonic_time(millisecond) >= Deadline of
                true ->
                    nil;
                false ->
                    timer:sleep(1),
                    poll(Pid, Deadline)
            end
    end.
