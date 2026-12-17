open System
open System.IO
open System.Text
open System.Text.RegularExpressions
open System.Globalization

let heading = Regex(@"^\*+\s+(TODO|DONE)\s+(.+)$")
let deadline = Regex(@"DEADLINE:\s*[<\[](?<date>\d{4}-\d{2}-\d{2})")
let anyHeading = Regex(@"^\*+\s+")

let escape (s: string) =
    s.Replace("\\", "\\\\").Replace(";", "\\;").Replace(",", "\\,").Replace("\r\n", "\\n").Replace("\n", "\\n").Replace("\r", "\\n")

let foldLine (line: string) =
    let output = StringBuilder()
    let mutable bytes = 0
    for rune in line.EnumerateRunes() do
        let size = rune.Utf8SequenceLength
        if bytes + size > 75 then
            output.Append("\r\n ") |> ignore
            bytes <- 1
        output.Append(rune.ToString()) |> ignore
        bytes <- bytes + size
    output.ToString()

let readTasks path =
    let tasks = ResizeArray<string * string * DateTime>()
    let mutable current: (string * string * DateTime option) option = None
    let finish () =
        match current with
        | Some (status, title, Some date) -> tasks.Add((status, title, date))
        | Some (_, title, None) -> failwithf "Missing deadline: %s" title
        | None -> ()
        current <- None
    for line in File.ReadLines(path) do
        if anyHeading.IsMatch(line) then
            finish ()
            let m = heading.Match(line)
            if m.Success then
                current <- Some (m.Groups.[1].Value, m.Groups.[2].Value.Trim(), None)
        else
            match current with
            | Some (status, title, None) ->
                let m = deadline.Match(line)
                if m.Success then
                    let date = DateTime.ParseExact(m.Groups.["date"].Value, "yyyy-MM-dd", CultureInfo.InvariantCulture)
                    current <- Some (status, title, Some date)
            | _ -> ()
    finish ()
    tasks

let args = fsi.CommandLineArgs |> Array.skip 1
if args.Length <> 2 then failwith "Usage: dotnet fsi main.fsx input.org output.ics"
let tasks = readTasks args.[0]
let stamp = DateTime.UtcNow.ToString("yyyyMMdd'T'HHmmss'Z'", CultureInfo.InvariantCulture)
let formatDate (date: DateTime) = date.ToString("yyyyMMdd", CultureInfo.InvariantCulture)
let lines = seq {
    yield "BEGIN:VCALENDAR"
    yield "VERSION:2.0"
    yield "PRODID:-//Org Tasks//Calendar//EN"
    yield "CALSCALE:GREGORIAN"
    for i in 0 .. tasks.Count - 1 do
        let status, title, date = tasks.[i]
        yield "BEGIN:VEVENT"
        yield sprintf "UID:task-%d-%s@org.local" (i + 1) (formatDate date)
        yield "DTSTAMP:" + stamp
        yield "DTSTART;VALUE=DATE:" + formatDate date
        yield "DTEND;VALUE=DATE:" + formatDate (date.AddDays(1.0))
        yield "SUMMARY:" + escape title
        yield "X-ORG-STATUS:" + status
        yield "END:VEVENT"
    yield "END:VCALENDAR"
}
File.WriteAllText(args.[1], (lines |> Seq.map foldLine |> String.concat "\r\n") + "\r\n", UTF8Encoding(false))
printfn "Events: %d" tasks.Count
