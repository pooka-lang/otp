%% SPDX-License-Identifier: Apache-2.0

%% Run After when Work raises or exits, then let the failure continue, so a
%% test can look at the process after a scope unwound. The library keeps its
%% stdlib range at 0.3, which predates pooka/cleanup.
-module(pooka_otp_dictionary_test).
-export([on_crash/2]).

on_crash(Work, After) ->
    try Work()
    catch Class:Reason:Stack ->
        After(),
        erlang:raise(Class, Reason, Stack)
    end.
