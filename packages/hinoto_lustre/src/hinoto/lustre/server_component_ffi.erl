-module(server_component_ffi).
-export([shutdown_when_idle/2]).

%% Erlang FFI for closing a server component. The module avoids a runtime
%% dependency on `gleam_erlang` so the package can keep it as a dev dependency.

%% Sends `Shutdown` once the runtime has handled the messages it already had,
%% which includes the `on_disconnect` update it queues to itself while handling
%% a deregistration. The wait runs in its own process, so a runtime busy with an
%% update does not hold up closing the socket, and no timeout can cut the wait
%% short.
%%
%% Returns whether it took over the shutdown. A runtime that cannot be found,
%% for example a name that is not registered, cannot be watched, so the caller
%% sends the shutdown itself.
shutdown_when_idle(Runtime, Shutdown) ->
    case runtime_pid(Runtime) of
        undefined ->
            false;
        Pid ->
            spawn(fun() ->
                await_idle(Pid),
                send(Runtime, Shutdown)
            end),
            true
    end.

runtime_pid({subject, Pid, _Tag}) ->
    Pid;
runtime_pid({named_subject, Name}) ->
    erlang:whereis(Name);
runtime_pid(_) ->
    undefined.

send({subject, Pid, Tag}, Message) ->
    Pid ! {Tag, Message},
    nil;
send({named_subject, Name}, Message) ->
    case erlang:whereis(Name) of
        Pid when is_pid(Pid) ->
            Pid ! {Name, Message},
            nil;
        _ ->
            nil
    end.

%% A runtime in `waiting` with an empty mailbox has handled every message it
%% had, including the `on_disconnect` update. Both conditions matter: a runtime
%% sleeping in an update is `waiting` too, and its mailbox then still holds the
%% deregistration.
await_idle(Pid) ->
    case erlang:process_info(Pid, [status, message_queue_len]) of
        [{status, waiting}, {message_queue_len, 0}] ->
            nil;
        undefined ->
            %% The runtime is gone, so there is nothing left to wait for.
            nil;
        _ ->
            timer:sleep(1),
            await_idle(Pid)
    end.
