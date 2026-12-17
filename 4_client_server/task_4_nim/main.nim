import std/[asyncdispatch, asyncnet, strutils, os, net]

const operations = ["FRAME", "MOTOR", "WIRING", "TEST"]

proc handle(client: AsyncSocket) {.async.} =
  var position = 0
  try:
    await client.send("NEXT " & operations[0] & "\r\n")
    while true:
      let line = await client.recvLine()
      if line.len == 0:
        break
      let operation = line.strip().toUpperAscii()
      if operation == "QUIT":
        await client.send("BYE\r\n")
        break
      elif position == operations.len:
        await client.send("COMPLETE\r\n")
      elif operation != operations[position]:
        await client.send("ERROR expected " & operations[position] & "\r\n")
      else:
        inc position
        if position == operations.len:
          await client.send("OK COMPLETE\r\n")
        else:
          await client.send("OK NEXT " & operations[position] & "\r\n")
  except CatchableError:
    discard
  finally:
    client.close()

proc serve(port: Port) {.async.} =
  let server = newAsyncSocket()
  server.setSockOpt(OptReuseAddr, true)
  server.bindAddr(port)
  server.listen()
  echo "Listening on ", int(port)
  while true:
    let client = await server.accept()
    asyncCheck handle(client)

proc connectClient(host: string, port: Port) =
  let socket = newSocket()
  try:
    socket.connect(host, port)
    echo socket.recvLine()
    var line: string
    while stdin.readLine(line):
      if line.strip().len == 0:
        continue
      socket.send(line & "\r\n")
      let response = socket.recvLine()
      if response.len == 0:
        break
      echo response
      if response == "BYE":
        break
  finally:
    socket.close()

let args = commandLineParams()
if args.len == 2 and args[0] == "server":
  waitFor serve(Port(parseInt(args[1])))
elif args.len == 3 and args[0] == "client":
  connectClient(args[1], Port(parseInt(args[2])))
else:
  quit("Usage: ./assembly server port | client host port", 1)
