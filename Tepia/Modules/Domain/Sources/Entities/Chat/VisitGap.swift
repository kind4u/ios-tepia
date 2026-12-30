import Foundation

/// 얼마 만에 다시 만났는지예요. 구간은 서버가 대화 상황을 알려 주는 기준과 같고, 값은 고정 문구의 topic이에요.
public enum VisitGap: String, CaseIterable, Sendable {
    case first = "greetingFirst"
    case soon = "greetingSoon"
    case hours = "greetingHours"
    case day = "greetingDay"
    case days = "greetingDays"

    public init(since last: Date?, now: Date) {
        guard let last else {
            self = .first
            return
        }
        switch now.timeIntervalSince(last) / 3600 {
        case 48...: self = .days
        case 24...: self = .day
        case 3...: self = .hours
        default: self = .soon
        }
    }
}
