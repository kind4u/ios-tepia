/// 테피가 먼저 건네는 고정 문구예요. 원본은 서버 DB에 있어요.
public struct FixedLine: Equatable, Sendable {
    /// `VisitGap`의 값이거나, 방 배경이면 "room", 나머지는 아이템 코드예요.
    public let topic: String
    public let segments: [ReplySegment]

    public init(topic: String, segments: [ReplySegment]) {
        self.topic = topic
        self.segments = segments
    }
}
