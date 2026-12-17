const std = @import("std");

fn u16le(data: []const u8, pos: usize) u16 {
    return std.mem.readInt(u16, data[pos..][0..2], .little);
}

fn u32le(data: []const u8, pos: usize) u32 {
    return std.mem.readInt(u32, data[pos..][0..4], .little);
}

fn convert(allocator: std.mem.Allocator, input: []const u8, output: []const u8) !void {
    const data = try std.fs.cwd().readFileAlloc(allocator, input, 256 * 1024 * 1024);
    defer allocator.free(data);
    if (data.len < 12 or !std.mem.eql(u8, data[0..4], "RIFF") or !std.mem.eql(u8, data[8..12], "WAVE"))
        return error.InvalidWav;
    const riff_end: usize = @as(usize, u32le(data, 4)) + 8;
    if (riff_end < 12 or riff_end > data.len) return error.InvalidWav;
    var sample_rate: ?u32 = null;
    var audio: ?[]const u8 = null;
    var pos: usize = 12;
    while (pos + 8 <= riff_end) {
        const id = data[pos..][0..4];
        const size: usize = u32le(data, pos + 4);
        const start = pos + 8;
        if (size > riff_end - start) return error.InvalidChunk;
        const end = start + size;
        if (std.mem.eql(u8, id, "fmt ")) {
            if (size < 16) return error.InvalidFormat;
            const rate = u32le(data, start + 4);
            if (u16le(data, start) != 1 or u16le(data, start + 2) != 1 or
                u16le(data, start + 12) != 2 or u16le(data, start + 14) != 16 or
                rate == 0 or @as(u64, u32le(data, start + 8)) != @as(u64, rate) * 2)
                return error.UnsupportedFormat;
            sample_rate = rate;
        } else if (std.mem.eql(u8, id, "data")) {
            if (audio != null) return error.MultipleDataChunks;
            audio = data[start..end];
        }
        pos = end + (size % 2);
        if (pos > riff_end) return error.InvalidChunk;
    }
    if (pos != riff_end) return error.InvalidChunk;
    const rate = sample_rate orelse return error.MissingFormat;
    const samples = audio orelse return error.MissingAudio;
    if (samples.len % 2 != 0) return error.InvalidAudio;
    var header: [24]u8 = undefined;
    @memcpy(header[0..4], ".snd");
    std.mem.writeInt(u32, header[4..8], 24, .big);
    std.mem.writeInt(u32, header[8..12], @intCast(samples.len), .big);
    std.mem.writeInt(u32, header[12..16], 3, .big);
    std.mem.writeInt(u32, header[16..20], rate, .big);
    std.mem.writeInt(u32, header[20..24], 1, .big);
    const file = try std.fs.cwd().createFile(output, .{});
    defer file.close();
    var buffered = std.io.bufferedWriter(file.writer());
    const writer = buffered.writer();
    try writer.writeAll(&header);
    var i: usize = 0;
    while (i < samples.len) : (i += 2) {
        try writer.writeAll(&[_]u8{ samples[i + 1], samples[i] });
    }
    try buffered.flush();
    std.debug.print("Sample rate: {d} Hz\nSamples: {d}\n", .{ rate, samples.len / 2 });
}

pub fn main() !void {
    const allocator = std.heap.page_allocator;
    const args = try std.process.argsAlloc(allocator);
    defer std.process.argsFree(allocator, args);
    if (args.len != 3) {
        std.debug.print("Usage: ./wav2au input.wav output.au\n", .{});
        return error.InvalidArguments;
    }
    try convert(allocator, args[1], args[2]);
}
