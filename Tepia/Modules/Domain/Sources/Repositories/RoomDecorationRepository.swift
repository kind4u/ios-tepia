public protocol RoomDecorationRepository: Sendable {
    func load() async throws -> RoomDecorationSnapshot
    func save(_ decoration: RoomDecoration) async throws -> RoomDecorationSnapshot
}
