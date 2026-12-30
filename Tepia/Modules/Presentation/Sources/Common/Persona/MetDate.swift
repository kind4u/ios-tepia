import Foundation

extension Date {
    /// 테피를 만난 날을 "2026년 12월 18일"처럼 보여 줘요.
    var metDateText: String {
        formatted(.dateTime.year().month(.wide).day().locale(Locale(identifier: "ko_KR")))
    }
}
