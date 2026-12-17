import Foundation

func anonymize() throws {
    let args = CommandLine.arguments
    guard args.count == 4 else {
        throw NSError(domain: "Usage: swift main.swift input.txt replacements.tsv output.txt", code: 1)
    }
    let text = try String(contentsOfFile: args[1], encoding: .utf8)
    let dictionary = try String(contentsOfFile: args[2], encoding: .utf8)
    var replacements: [String: String] = [:]
    for line in dictionary.split(whereSeparator: \.isNewline) {
        let fields = line.split(separator: "\t", maxSplits: 1, omittingEmptySubsequences: false)
        guard fields.count == 2, !fields[0].isEmpty else {
            throw NSError(domain: "Invalid dictionary row", code: 2)
        }
        replacements[String(fields[0])] = String(fields[1])
    }
    let output = NSMutableString(string: text)
    var count = 0
    if !replacements.isEmpty {
        let keys = replacements.keys.sorted {
            $0.count == $1.count ? $0 < $1 : $0.count > $1.count
        }
        let alternatives = keys.map { NSRegularExpression.escapedPattern(for: $0) }.joined(separator: "|")
        let pattern = "(?<![\\p{L}\\p{N}_])(?:\(alternatives))(?![\\p{L}\\p{N}_])"
        let regex = try NSRegularExpression(pattern: pattern)
        let original = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: original.length))
        for match in matches.reversed() {
            let word = original.substring(with: match.range)
            if let replacement = replacements[word] {
                output.replaceCharacters(in: match.range, with: replacement)
                count += 1
            }
        }
    }
    try (output as String).write(toFile: args[3], atomically: true, encoding: .utf8)
    print("Replacements: \(count)")
}

do {
    try anonymize()
} catch {
    FileHandle.standardError.write(Data("\(error)\n".utf8))
    exit(1)
}
