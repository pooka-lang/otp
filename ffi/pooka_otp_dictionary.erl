%% SPDX-License-Identifier: Apache-2.0

%%% Values in the calling process's dictionary under labelled keys. Keys are
%%% tuples tagged with this module, so they never meet keys other code puts in
%%% the dictionary, and a label stays a binary: no atoms are created.
%%% Values are wrapped so that a stored `undefined` is still a value.
-module(pooka_otp_dictionary).

-export([get/1, put/2, erase/1, restore/2, scoped/3]).

get(Label) -> found(erlang:get({?MODULE, Label})).

%% Returns the value replaced, so a caller can put it back.
put(Label, Value) -> found(erlang:put({?MODULE, Label}, {value, Value})).

erase(Label) -> found(erlang:erase({?MODULE, Label})).

restore(Label, {some, Value}) -> put(Label, Value), nil;
restore(Label, none) -> erase(Label), nil.

%% Value under Label while Work runs, then what was there before, even when
%% Work raises or the process is asked to exit from inside it.
scoped(Label, Value, Work) ->
    Previous = put(Label, Value),
    try Work()
    after restore(Label, Previous)
    end.

found(undefined) -> none;
found({value, Value}) -> {some, Value}.
