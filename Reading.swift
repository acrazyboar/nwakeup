import Foundation

struct Reading {
    let parts: [String]
    private(set) var index = 0
    var complete: Bool { index == parts.count }
    var current: String? { complete ? nil : parts[index] }

    static func ignored(_ c: Character) -> Bool {
        c.isWhitespace || "，。！？、；：‘’“”（）《》…—,.!?;:\"'()".contains(c)
    }

    static func customCount(_ input: String) -> Int? {
        if input.allSatisfy({ $0.isWhitespace }) { return 0 }
        return Reading(input)?.parts.count
    }

    init?(weather: String, extra: String) {
        guard Self.customCount(extra) != nil else { return nil }
        self.init(weather + "\n" + extra)
    }

    init?(_ input: String) {
        var chunks = [String]()
        var phrase = ""
        func flush() {
            guard !phrase.isEmpty else { return }
            let n = (phrase.count + 13) / 14
            for left in (1...n).reversed() {
                let size = (phrase.count + left - 1) / left
                chunks.append(String(phrase.prefix(size)))
                phrase.removeFirst(size)
            }
        }
        for c in input {
            if Self.ignored(c) {
                if !c.isWhitespace || c.isNewline { flush() }
            } else {
                guard c.unicodeScalars.count == 1,
                      (0x4E00...0x9FFF).contains(c.unicodeScalars.first!.value) else { return nil }
                phrase.append(c)
            }
        }
        flush()
        guard !chunks.isEmpty else { return nil }
        parts = chunks
    }

    mutating func accept(_ transcript: String, final: Bool) -> Bool {
        guard final, let current, Mandarin.matches(current, transcript.filter { !Self.ignored($0) }) else { return false }
        index += 1
        return true
    }
}
