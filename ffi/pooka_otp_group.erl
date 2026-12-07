%% SPDX-License-Identifier: Apache-2.0

%%% Process groups in one pg scope. A group is a fresh reference; its topics
%%% are pg groups named {Reference, Topic}. Every topic of a group delivers
%%% {Reference, Message}, the shape a subject tagged with the reference reads.
-module(pooka_otp_group).

-export([identity/0, join/2, leave/2, members/3, topics/1, broadcast/4]).

-define(SCOPE, pooka_otp_group).

identity() -> make_ref().

scope() ->
    case whereis(?SCOPE) of
        undefined ->
            case pg:start(?SCOPE) of
                {ok, _} -> ok;
                {error, {already_started, _}} -> ok
            end;
        _ -> ok
    end.

join(Group, Topic) ->
    scope(),
    Key = {Group, Topic},
    case lists:member(self(), pg:get_local_members(?SCOPE, Key)) of
        true -> ok;
        false -> pg:join(?SCOPE, Key, self())
    end,
    nil.

leave(Group, Topic) ->
    scope(),
    Key = {Group, Topic},
    case lists:member(self(), pg:get_local_members(?SCOPE, Key)) of
        true -> pg:leave(?SCOPE, Key, self());
        false -> ok
    end,
    nil.

members(Group, Topic, true) -> scope(), pg:get_local_members(?SCOPE, {Group, Topic});
members(Group, Topic, false) -> scope(), pg:get_members(?SCOPE, {Group, Topic}).

topics(Group) ->
    scope(),
    [Topic || {Found, Topic} <- pg:which_groups(?SCOPE), Found =:= Group].

%% A negative backlog sends to everyone. Otherwise a local member with that
%% many messages waiting is skipped and reported instead.
broadcast(Group, Topic, Message, Backlog) ->
    scope(),
    lists:foldl(fun(Pid, {Sent, Slow}) ->
        case Backlog >= 0 andalso node(Pid) =:= node() andalso
             erlang:process_info(Pid, message_queue_len) of
            {message_queue_len, Waiting} when Waiting >= Backlog ->
                {Sent, [Pid | Slow]};
            undefined ->
                {Sent, Slow};
            _ ->
                Pid ! {Group, Message},
                {Sent + 1, Slow}
        end
    end, {0, []}, pg:get_members(?SCOPE, {Group, Topic})).
