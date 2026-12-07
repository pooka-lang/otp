%% SPDX-License-Identifier: Apache-2.0

%%% Persistent terms under fresh reference keys, so no two slots collide.
-module(pooka_otp_persistent).

-export([identity/0, put/2, get/1, erase/1]).

identity() -> {pooka_otp_persistent, make_ref()}.

put(Identity, Value) -> persistent_term:put(Identity, {stored, Value}), nil.

get(Identity) ->
    case persistent_term:get(Identity, none) of
        {stored, Value} -> {some, Value};
        none -> none
    end.

erase(Identity) -> persistent_term:erase(Identity).
