import java.io.File
import java.util.concurrent.CyclicBarrier
import kotlin.math.abs

fun main(args: Array<String>) {
    require(args.size == 1) { "Usage: java -jar sensors.jar sample.txt" }
    val lines = File(args[0]).readLines().filter { it.isNotBlank() }
    require(lines.size >= 2)
    val threshold = lines.first().trim().toDouble()
    require(threshold.isFinite() && threshold >= 0)
    val rounds = lines.drop(1).map { line ->
        line.trim().split(Regex("\\s+")).map { it.toDouble() }.toDoubleArray()
    }
    val count = rounds.first().size
    require(count > 0 && rounds.all { it.size == count && it.all(Double::isFinite) })
    val readings = DoubleArray(count)
    var round = 0
    val barrier = CyclicBarrier(count) {
        val sorted = readings.sorted()
        val median = if (count % 2 == 1) sorted[count / 2]
                     else sorted[count / 2 - 1] / 2 + sorted[count / 2] / 2
        val outliers = readings.indices.filter { abs(readings[it] - median) > threshold }
        println("Round ${round + 1}: median=$median")
        println("Outliers: " + if (outliers.isEmpty()) "none" else outliers.joinToString(", ") { "${it + 1}=${readings[it]}" })
        round++
    }
    val sensors = (0 until count).map { sensor ->
        Thread {
            for (values in rounds) {
                readings[sensor] = values[sensor]
                barrier.await()
            }
        }
    }
    sensors.forEach { it.start() }
    sensors.forEach { it.join() }
}
