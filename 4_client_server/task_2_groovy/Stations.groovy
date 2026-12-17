import java.net.DatagramSocket
import java.net.DatagramPacket
import java.net.InetAddress
import java.net.SocketTimeoutException
import java.net.PortUnreachableException
import java.nio.charset.StandardCharsets

def stations = [
    [name: 'North', x: 0.0d, y: 8.0d],
    [name: 'Central', x: 2.0d, y: 2.0d],
    [name: 'East', x: 9.0d, y: 1.0d]
]

if (args.length == 2 && args[0] == 'server') {
    def socket = new DatagramSocket(Integer.parseInt(args[1]))
    println "Listening on ${socket.localPort}"
    try {
        while (true) {
            def buffer = new byte[4096]
            def packet = new DatagramPacket(buffer, buffer.length)
            socket.receive(packet)
            def parts = new String(packet.data, packet.offset, packet.length, StandardCharsets.UTF_8).trim().split(/\s+/)
            def id = parts.length > 0 ? parts[0] : '-'
            String response
            try {
                if (parts.length != 3) throw new IllegalArgumentException()
                double x = Double.parseDouble(parts[1])
                double y = Double.parseDouble(parts[2])
                if (!Double.isFinite(x) || !Double.isFinite(y)) throw new IllegalArgumentException()
                def nearest = stations.min { s -> Math.hypot(x - s.x, y - s.y) }
                double distance = Math.hypot(x - nearest.x, y - nearest.y)
                response = "${id} OK ${nearest.name} ${String.format(Locale.ROOT, '%.3f', distance)}"
            } catch (IllegalArgumentException ignored) {
                response = "${id} ERROR invalid coordinates"
            }
            byte[] data = response.getBytes(StandardCharsets.UTF_8)
            socket.send(new DatagramPacket(data, data.length, packet.address, packet.port))
        }
    } finally {
        socket.close()
    }
} else if (args.length == 5 && args[0] == 'client') {
    def socket = new DatagramSocket()
    try {
        socket.connect(InetAddress.getByName(args[1]), Integer.parseInt(args[2]))
        socket.soTimeout = 2000
        def id = UUID.randomUUID().toString()
        byte[] data = "${id} ${args[3]} ${args[4]}".getBytes(StandardCharsets.UTF_8)
        socket.send(new DatagramPacket(data, data.length))
        def buffer = new byte[4096]
        def packet = new DatagramPacket(buffer, buffer.length)
        socket.receive(packet)
        def response = new String(packet.data, packet.offset, packet.length, StandardCharsets.UTF_8)
        if (!response.startsWith(id + ' ')) throw new IOException('Response ID mismatch')
        println "Request: ${id}"
        println response.substring(id.length() + 1)
    } catch (SocketTimeoutException ignored) {
        println 'No response within 2 seconds'
    } catch (PortUnreachableException ignored) {
        println 'Server unavailable'
    } finally {
        socket.close()
    }
} else {
    System.err.println('Usage: groovy Stations.groovy server port | client host port x y')
    System.exit(1)
}
