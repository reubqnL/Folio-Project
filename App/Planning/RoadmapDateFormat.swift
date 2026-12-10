import Foundation
import FolioCore

enum RoadmapDateFormat {
    static func display(_ day: CivilDay) -> String {
        String(format: "%02d %02d %04d", day.day, day.month, day.year)
    }

    static func parse(_ text: String) throws -> CivilDay? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let parts = trimmed.split(whereSeparator: \.isWhitespace)
        guard parts.count == 3,
              (1...2).contains(parts[0].count),
              (1...2).contains(parts[1].count),
              parts[2].count == 4,
              parts.allSatisfy({ part in
                  part.utf8.allSatisfy { byte in (48...57).contains(byte) }
              }),
              let day = Int(parts[0]), let month = Int(parts[1]), let year = Int(parts[2]),
              let civilDay = try? CivilDay(year: year, month: month, day: day) else {
            throw RoadmapDateInputError.invalid
        }
        return civilDay
    }

    static func foundationDate(_ day: CivilDay) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        var components = DateComponents()
        components.year = day.year
        components.month = day.month
        components.day = day.day
        return calendar.date(from: components) ?? .now
    }

    static func civilDay(from date: Date) -> CivilDay {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return (try? CivilDay(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1))
            ?? .today()
    }
}

private enum RoadmapDateInputError: LocalizedError {
    case invalid

    var errorDescription: String? {
        "Enter a real date as DD MM YYYY, for example 05 02 2026, or leave it blank."
    }
}
