:- table count_ways/3.
:- initialization(main, main).

shelf_end([Width|Rest], Capacity, Rest) :- Width =< Capacity.
shelf_end([Width|Rest], Capacity, Tail) :-
    Width =< Capacity,
    Remaining is Capacity - Width,
    shelf_end(Rest, Remaining, Tail).

count_ways([], _, 1).
count_ways([Width|Rest], Capacity, Count) :-
    findall(N, (shelf_end([Width|Rest], Capacity, Tail), count_ways(Tail, Capacity, N)), Counts),
    sum_list(Counts, Count).

positive_integer(N) :- integer(N), N > 0.

main :-
    current_prolog_flag(argv, Args),
    ( Args = [CapacityArg|WidthArgs],
      catch(maplist(atom_number, [CapacityArg|WidthArgs], [Capacity|Widths]), _, fail),
      positive_integer(Capacity), maplist(positive_integer, Widths)
    -> count_ways(Widths, Capacity, Count), format('Ways: ~d~n', [Count])
    ;  writeln('Usage: swipl -q -s main.pl -- capacity width1 width2 ...'), halt(1)
    ).
