import java.net.{ServerSocket, Socket}
import java.io.{BufferedReader, InputStreamReader, PrintWriter, OutputStreamWriter}
import java.nio.charset.StandardCharsets
import java.util.Locale

object Books {
  case class Book(title: String, author: String, year: Int) {
    def row: String = s"$title | $author | $year"
  }

  val catalog = Vector(
    Book("The Hobbit", "J. R. R. Tolkien", 1937),
    Book("The Lord of the Rings", "J. R. R. Tolkien", 1954),
    Book("Dune", "Frank Herbert", 1965),
    Book("Foundation", "Isaac Asimov", 1951)
  )

  def reader(socket: Socket): BufferedReader =
    new BufferedReader(new InputStreamReader(socket.getInputStream, StandardCharsets.UTF_8))

  def writer(socket: Socket): PrintWriter =
    new PrintWriter(new OutputStreamWriter(socket.getOutputStream, StandardCharsets.UTF_8), true)

  def handle(socket: Socket): Unit = {
    try {
      val in = reader(socket)
      val out = writer(socket)
      val line = in.readLine()
      if (line != null) {
        val parts = line.split("\t", 2)
        if (parts.length != 2 || parts(1).trim.isEmpty || !Set("title", "author", "year").contains(parts(0))) {
          out.println("ERROR invalid query")
        } else {
          val query = parts(1).trim.toLowerCase(Locale.ROOT)
          val result = catalog.filter { book =>
            parts(0) match {
              case "title" => book.title.toLowerCase(Locale.ROOT).contains(query)
              case "author" => book.author.toLowerCase(Locale.ROOT).contains(query)
              case "year" => book.year.toString == query
            }
          }
          out.println(s"COUNT ${result.size}")
          result.foreach(book => out.println(book.row))
        }
      }
    } finally socket.close()
  }

  def server(port: Int): Unit = {
    val listener = new ServerSocket(port)
    println(s"Listening on $port")
    try {
      while (true) {
        val socket = listener.accept()
        new Thread(new Runnable {
          def run(): Unit = handle(socket)
        }).start()
      }
    } finally listener.close()
  }

  def client(host: String, port: Int, field: String, query: String): Unit = {
    val socket = new Socket(host, port)
    try {
      socket.setSoTimeout(3000)
      val out = writer(socket)
      val in = reader(socket)
      out.println(field + "\t" + query)
      val header = in.readLine()
      if (header == null) throw new IllegalStateException("No response")
      if (header.startsWith("COUNT ")) {
        val count = header.substring(6).toInt
        if (count == 0) println("No books found")
        else {
          println(s"Found: $count")
          for (_ <- 0 until count) println(in.readLine())
        }
      } else println(header)
    } finally socket.close()
  }

  def main(args: Array[String]): Unit = args.toList match {
    case "server" :: port :: Nil => server(port.toInt)
    case "client" :: host :: port :: field :: query if query.nonEmpty =>
      client(host, port.toInt, field, query.mkString(" "))
    case _ => sys.error("Usage: scala Books server port | client host port title|author|year query")
  }
}
