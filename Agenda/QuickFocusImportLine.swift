import Foundation

struct QuickFocusImportLine {
    let name: String
    let isDaily: Bool
    let minutes: Int?

    var kind: FocusKind {
        if isDaily { return .daily }
        return minutes == nil ? .once : .project
    }

    static func parse(_ text: String) -> [Self] {
        text.split(whereSeparator: \.isNewline).compactMap { rawLine in
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            // Recognize the final word, including common handwritten separators.
            let marker = line.range(of: #"(?:^|\s+(?:[-–—:]\s*)?|\s*\()siempre\)?[.!?,;:…]*$"#,
                                    options: [.regularExpression, .caseInsensitive])
            let name = (marker.map { String(line[..<$0.lowerBound]) } ?? line)
                .trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { return nil }
            if let suffix = name.range(of: #"\s+[0-9]+\s*min(?:utos?)?[.!?,;:…]*$"#,
                                       options: [.regularExpression, .caseInsensitive]),
               let minutes = Int(name[suffix].drop(while: \.isWhitespace).prefix(while: \.isNumber)),
               minutes > 0 {
                return Self(name: String(name[..<suffix.lowerBound]), isDaily: marker != nil, minutes: minutes)
            }
            return Self(name: name, isDaily: marker != nil, minutes: nil)
        }
    }
}
