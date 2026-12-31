-module(probe).
-export([process_count/0]).

%% Counts the processes in the VM, so a test can check that a server component
%% stops after its connection closes.
process_count() ->
    erlang:system_info(process_count).
