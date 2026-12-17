-module(temperature).
-export([server/1, client/2]).

server(Port) ->
    {ok, Listen} = gen_tcp:listen(Port, [list, {packet, line}, {active, false}, {reuseaddr, true}]),
    Hub = spawn(fun() -> hub(#{}) end),
    io:format("Listening on ~p~n", [Port]),
    accept(Listen, Hub).

accept(Listen, Hub) ->
    {ok, Socket} = gen_tcp:accept(Listen),
    Pid = spawn(fun() -> receive {socket, S} -> connection(S, Hub) end end),
    ok = gen_tcp:controlling_process(Socket, Pid),
    Pid ! {socket, Socket},
    accept(Listen, Hub).

hub(Subscriptions) ->
    receive
        {subscribe, Pid, Threshold} ->
            Pid ! {reply, "OK subscribed"},
            hub(maps:put(Pid, Threshold, Subscriptions));
        {temperature, Pid, Value} ->
            maps:foreach(fun(Subscriber, Threshold) ->
                case Value > Threshold of
                    true -> Subscriber ! {alert, Value};
                    false -> ok
                end
            end, Subscriptions),
            Pid ! {reply, "OK temperature accepted"},
            hub(Subscriptions);
        {remove, Pid} -> hub(maps:remove(Pid, Subscriptions))
    end.

number(Text) ->
    case string:to_float(Text) of
        {Float, ""} -> {ok, Float};
        _ -> case string:to_integer(Text) of
            {Integer, ""} -> {ok, Integer};
            _ -> error
        end
    end.

command(Line, Hub) ->
    case string:lexemes(string:trim(Line), " \t") of
        ["SUB", Text] ->
            case number(Text) of
                {ok, Threshold} -> Hub ! {subscribe, self(), Threshold}, continue;
                error -> self() ! {reply, "ERROR invalid threshold"}, continue
            end;
        ["TEMP", Text] ->
            case number(Text) of
                {ok, Value} -> Hub ! {temperature, self(), Value}, continue;
                error -> self() ! {reply, "ERROR invalid temperature"}, continue
            end;
        ["QUIT"] -> stop;
        _ -> self() ! {reply, "ERROR use SUB, TEMP or QUIT"}, continue
    end.

connection(Socket, Hub) ->
    ok = inet:setopts(Socket, [{active, once}]),
    try loop(Socket, Hub)
    after Hub ! {remove, self()}, gen_tcp:close(Socket) end.

loop(Socket, Hub) ->
    receive
        {tcp, Socket, Line} ->
            case command(Line, Hub) of
                stop -> gen_tcp:send(Socket, "BYE\n");
                continue -> inet:setopts(Socket, [{active, once}]), loop(Socket, Hub)
            end;
        {reply, Message} ->
            case gen_tcp:send(Socket, [Message, "\n"]) of
                ok -> loop(Socket, Hub);
                _ -> ok
            end;
        {alert, Value} ->
            case gen_tcp:send(Socket, io_lib:format("ALERT ~p~n", [Value])) of
                ok -> loop(Socket, Hub);
                _ -> ok
            end;
        {tcp_closed, Socket} -> ok;
        {tcp_error, Socket, _} -> ok
    end.

client(Host, Port) ->
    {ok, Socket} = gen_tcp:connect(Host, Port, [list, {packet, line}, {active, true}], 3000),
    io:format("Commands: SUB threshold, TEMP value, QUIT~n"),
    Parent = self(),
    Input = spawn(fun() -> read_commands(Parent) end),
    try client_loop(Socket)
    after exit(Input, kill), gen_tcp:close(Socket) end.

read_commands(Parent) ->
    case io:get_line("") of
        eof -> Parent ! input_closed;
        Line -> Parent ! {input, Line}, read_commands(Parent)
    end.

client_loop(Socket) ->
    receive
        {input, Line} ->
            case gen_tcp:send(Socket, Line) of
                ok -> client_loop(Socket);
                _ -> ok
            end;
        {tcp, Socket, Line} -> io:put_chars(Line), client_loop(Socket);
        {tcp_closed, Socket} -> ok;
        {tcp_error, Socket, _} -> ok;
        input_closed -> gen_tcp:send(Socket, "QUIT\n"), wait_closed(Socket)
    end.

wait_closed(Socket) ->
    receive
        {tcp, Socket, Line} -> io:put_chars(Line), wait_closed(Socket);
        {tcp_closed, Socket} -> ok;
        {tcp_error, Socket, _} -> ok
    after 3000 -> ok end.
