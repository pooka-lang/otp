%% SPDX-License-Identifier: Apache-2.0

%% Whether an atom with this text exists, without creating one. Tests run
%% side by side and load modules, so the node's atom count is not a reliable
%% witness; this asks about the very names under test.
-module(pooka_otp_system_test).
-export([atom_exists/1]).

atom_exists(Text) ->
    try binary_to_existing_atom(Text, utf8) of
        _ -> true
    catch error:badarg -> false
    end.
