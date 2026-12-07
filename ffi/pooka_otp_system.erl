%% SPDX-License-Identifier: Apache-2.0

%%% Read-only runtime introspection. An application name arrives as text and
%%% becomes an atom only after its .app file is found on the code path, so
%%% arbitrary input cannot fill the atom table.
-module(pooka_otp_system).

-export([release/0, node_name/0, uptime/0, schedulers/0, logical_processors/0,
         counts/0, memory/0, load/0, processes/0, process_info/1,
         applications/0, application_version/1, private_directory/1,
         script_path/0]).

release() ->
    {text(erlang:system_info(otp_release)), text(erlang:system_info(version))}.

node_name() -> atom_to_binary(node()).

uptime() ->
    {Milliseconds, _} = erlang:statistics(wall_clock),
    Milliseconds.

schedulers() -> erlang:system_info(schedulers_online).

logical_processors() ->
    case erlang:system_info(logical_processors_available) of
        unknown -> none;
        Count -> {some, Count}
    end.

counts() ->
    {erlang:system_info(process_count), erlang:system_info(process_limit),
     erlang:system_info(port_count), erlang:system_info(port_limit),
     erlang:system_info(atom_count), erlang:system_info(atom_limit),
     erlang:system_info(ets_count), erlang:system_info(ets_limit)}.

memory() ->
    M = maps:from_list(erlang:memory()),
    {maps:get(total, M), maps:get(processes, M), maps:get(system, M),
     maps:get(binary, M), maps:get(ets, M), maps:get(atom, M), maps:get(code, M)}.

load() ->
    {{input, Input}, {output, Output}} = erlang:statistics(io),
    {Collections, Reclaimed, _} = erlang:statistics(garbage_collection),
    {Reductions, _} = erlang:statistics(reductions),
    {erlang:statistics(total_run_queue_lengths), Reductions, Collections,
     Reclaimed * erlang:system_info(wordsize), Input, Output}.

processes() -> erlang:processes().

process_info(Pid) when node(Pid) =:= node() ->
    Keys = [registered_name, memory, reductions, message_queue_len,
            current_function, initial_call, status],
    case erlang:process_info(Pid, Keys) of
        undefined -> none;
        Info ->
            Get = fun(Key) -> proplists:get_value(Key, Info) end,
            Name = case Get(registered_name) of
                [] -> label(Pid, Get(initial_call));
                Registered -> atom_to_binary(Registered)
            end,
            {some, {Name, Get(memory), Get(reductions), Get(message_queue_len),
                    atom_to_binary(Get(status)), mfa(Get(current_function))}}
    end;
process_info(_) -> none.

%% A proc_lib process names the function it was started with; a bare spawn
%% only names the runtime's own entry point.
label(Pid, Initial) ->
    case proc_lib:translate_initial_call(Pid) of
        {proc_lib, init_p, 5} -> mfa(Initial);
        Call -> mfa(Call)
    end.

mfa({M, F, A}) -> text(io_lib:format("~ts:~ts/~b", [M, F, A]));
mfa(_) -> <<"?">>.

applications() ->
    [{atom_to_binary(Name), text(Description), text(Version)}
     || {Name, Description, Version} <- application:which_applications()].

application_version(Name) ->
    case existing(Name) of
        none -> none;
        {some, App} ->
            _ = application:load(App),
            case application:get_key(App, vsn) of
                {ok, Version} -> {some, text(Version)};
                undefined -> none
            end
    end.

private_directory(Name) ->
    case existing(Name) of
        none -> none;
        {some, App} ->
            case code:priv_dir(App) of
                {error, _} -> none;
                Path -> {some, text(Path)}
            end
    end.

script_path() ->
    try {some, text(filename:absname(escript:script_name()))}
    catch _:_ -> none
    end.

existing(Name) ->
    Chars = unicode:characters_to_list(Name),
    Plain = lists:all(fun(C) -> (C >= $a andalso C =< $z) orelse (C >= $0 andalso C =< $9) orelse C =:= $_ end, Chars),
    case Plain andalso Chars =/= [] andalso code:where_is_file(Chars ++ ".app") of
        Path when is_list(Path) -> {some, list_to_atom(Chars)};
        _ -> none
    end.

text(Chars) -> unicode:characters_to_binary(Chars).
