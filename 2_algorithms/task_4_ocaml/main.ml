let read_events path =
  let channel = open_in path in
  let rec loop acc =
    match input_line channel with
    | line ->
        let line = String.trim line in
        if line = "" then loop acc else
        let a, b, load = Scanf.sscanf line "%d %d %d" (fun a b l -> (a, b, l)) in
        if a >= b || load < 0 then failwith "Invalid interval";
        loop ((a, load) :: (b, -load) :: acc)
    | exception End_of_file -> List.sort compare acc
  in
  Fun.protect ~finally:(fun () -> close_in channel) (fun () -> loop [])

let add_segment a b load segments =
  if a >= b then segments else
  match segments with
  | (start, finish, old_load) :: rest when finish = a && old_load = load ->
      (start, b, load) :: rest
  | _ -> (a, b, load) :: segments

let profile events =
  let rec group time delta = function
    | (t, d) :: rest when t = time -> group time (delta + d) rest
    | rest -> (delta, rest)
  in
  let rec sweep previous load segments = function
    | [] -> List.rev segments
    | (time, delta) :: rest ->
        let segments = add_segment previous time load segments in
        let change, remaining = group time delta rest in
        sweep time (load + change) segments remaining
  in
  match events with
  | [] -> []
  | (time, _) :: _ -> sweep time 0 [] events

let () =
  if Array.length Sys.argv <> 2 then failwith "Usage: ./profile intervals.txt";
  read_events Sys.argv.(1) |> profile |> List.iter (fun (a, b, load) ->
    Printf.printf "[%d, %d): %d\n" a b load)
