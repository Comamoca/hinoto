-module(hinoto_cli_prompt_ffi).
-export([prompt/1]).

%% Reads one line from stdin after printing Message. Returns <<>> when stdin
%% is closed, printing a newline so the next output starts on its own line.
prompt(Message) ->
    case io:get_line(Message) of
        eof ->
            io:put_chars("\n"),
            <<>>;
        {error, _} ->
            io:put_chars("\n"),
            <<>>;
        Line ->
            string:trim(unicode:characters_to_binary(Line))
    end.
