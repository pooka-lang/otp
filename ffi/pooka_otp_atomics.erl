%% SPDX-License-Identifier: Apache-2.0

%%% One-slot signed atomics. The Pooka side never sees the reference's shape.
-module(pooka_otp_atomics).

-export([create/0, get/1, put/2, add/2, add_get/2, exchange/2, compare_exchange/3]).

create() -> atomics:new(1, [{signed, true}]).

get(Cell) -> atomics:get(Cell, 1).

put(Cell, Value) -> atomics:put(Cell, 1, wrap(Value)), nil.

add(Cell, Amount) -> atomics:add(Cell, 1, wrap(Amount)), nil.

add_get(Cell, Amount) -> atomics:add_get(Cell, 1, wrap(Amount)).

exchange(Cell, Value) -> atomics:exchange(Cell, 1, wrap(Value)).

compare_exchange(Cell, Expected, Value) ->
    case atomics:compare_exchange(Cell, 1, wrap(Expected), wrap(Value)) of
        ok -> {ok, nil};
        Found -> {error, Found}
    end.

%% atomics raises badarg outside the 64-bit range; reduce to the same
%% two's-complement value the counter would hold after wrapping.
wrap(Value) when Value >= -16#8000000000000000, Value =< 16#7FFFFFFFFFFFFFFF -> Value;
wrap(Value) ->
    Low = Value band 16#FFFFFFFFFFFFFFFF,
    case Low > 16#7FFFFFFFFFFFFFFF of
        true -> Low - 16#10000000000000000;
        false -> Low
    end.
