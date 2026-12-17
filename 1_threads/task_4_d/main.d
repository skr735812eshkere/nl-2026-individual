import std.stdio;
import std.file : readText;
import std.string : splitLines, strip;
import std.conv : to;
import std.algorithm : map, all;
import std.array : array, split;
import std.range : iota;
import std.parallelism : parallel;

bool localMaximum(const int[][] matrix, size_t row, size_t col) {
    foreach (dr; -1 .. 2) {
        foreach (dc; -1 .. 2) {
            if (dr == 0 && dc == 0) continue;
            long r = cast(long) row + dr;
            long c = cast(long) col + dc;
            if (r >= 0 && c >= 0 && r < cast(long) matrix.length && c < cast(long) matrix[0].length) {
                if (matrix[row][col] <= matrix[cast(size_t) r][cast(size_t) c]) return false;
            }
        }
    }
    return true;
}

void main(string[] args) {
    if (args.length != 2) throw new Exception("Usage: ./maxima matrix.txt");
    int[][] matrix;
    foreach (line; readText(args[1]).splitLines()) {
        if (line.strip().length != 0) matrix ~= line.split().map!(s => to!int(s)).array;
    }
    if (matrix.length == 0 || matrix[0].length == 0 || !matrix.all!(r => r.length == matrix[0].length))
        throw new Exception("Invalid matrix");
    auto result = new int[][](matrix.length, matrix[0].length);
    foreach (row; parallel(iota(matrix.length), 1)) {
        foreach (col; 0 .. matrix[0].length) {
            result[row][col] = localMaximum(matrix, row, col) ? 1 : 0;
        }
    }
    foreach (row; result) {
        foreach (col, value; row) {
            if (col > 0) write(" ");
            write(value);
        }
        writeln();
    }
}
