-module(embed_templates_script_ffi).

-export([run/1]).

run(Command) ->
    unicode:characters_to_binary(os:cmd(unicode:characters_to_list(Command))).
