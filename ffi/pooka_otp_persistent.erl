%% SPDX-License-Identifier: Apache-2.0

%%% Persistent terms under fresh reference keys, so no two slots collide, or
%%% under a label for slots that modules find by name. A label stays a binary:
%%% naming a slot never creates an atom.
-module(pooka_otp_persistent).

-export([identity/0, named/1, put/2, get/1, erase/1, once/2]).

identity() -> {pooka_otp_persistent, make_ref()}.

named(Label) -> {pooka_otp_persistent, named, Label}.

put(Identity, Value) -> persistent_term:put(Identity, {stored, Value}), nil.

get(Identity) ->
    case persistent_term:get(Identity, none) of
        {stored, Value} -> {some, Value};
        none -> none
    end.

erase(Identity) -> persistent_term:erase(Identity).

%% The stored value, or the one Make returns, stored first. The lock is held
%% only on this node, where persistent terms live, so concurrent first callers
%% run Make once and agree on its value. If Make raises, the lock is released
%% and the slot stays empty.
once(Identity, Make) ->
    case get(Identity) of
        {some, Value} -> Value;
        none ->
            global:trans({{pooka_otp_persistent, Identity}, self()}, fun() ->
                case get(Identity) of
                    {some, Value} -> Value;
                    none ->
                        Value = Make(),
                        put(Identity, Value),
                        Value
                end
            end, [node()])
    end.
