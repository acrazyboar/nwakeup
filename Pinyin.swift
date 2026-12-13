import Foundation

// Resolve a single pronunciation per character, keeping syllable boundaries and tones.
private struct Pronunciation {
    let words: [String:[[String]]]
    let characters: [String:String]
    let longest: Int

    init?() {
        let base = Bundle.main.bundleURL.pathExtension == "app"
            ? Bundle.main.resourceURL!
            : URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let dir = base.appendingPathComponent("Pinyin")
        let decoder = JSONDecoder()
        guard let words = try? decoder.decode([String:[[String]]].self,
                from: Data(contentsOf:dir.appendingPathComponent("phrases_dict.json"))),
              let characters = try? decoder.decode([String:String].self,
                from: Data(contentsOf:dir.appendingPathComponent("pinyin_dict.json"))) else { return nil }
        self.words = words
        self.characters = characters
        longest = words.keys.map(\.count).max() ?? 1
    }

    func syllables(_ text: String) -> [String]? {
        var rest = text[...]
        var result = [String]()
        while let c = rest.first {
            var size = min(longest, rest.count)
            while size > 1 {
                if let entry = words[String(rest.prefix(size))], entry.count == size {
                    for variants in entry {
                        guard let first = variants.first else { return nil }
                        result.append(first)
                    }
                    break
                }
                size -= 1
            }
            if size == 1 {
                guard c.unicodeScalars.count == 1, let scalar = c.unicodeScalars.first,
                      let reading = characters[String(scalar.value)]?.split(separator:",").first else { return nil }
                result.append(String(reading))
            }
            rest = rest.dropFirst(size)
        }
        return result
    }
}

enum Mandarin {
    private static let dictionary = Pronunciation()

    static func matches(_ expected: String, _ heard: String) -> Bool {
        if expected == heard { return true }
        guard expected.count == heard.count, !expected.isEmpty,
              let dictionary, let target = dictionary.syllables(expected),
              let actual = dictionary.syllables(heard) else { return false }
        return target == actual
    }
}
