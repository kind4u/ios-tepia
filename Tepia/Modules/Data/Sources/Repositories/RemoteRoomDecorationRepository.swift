import Domain

public final class RemoteRoomDecorationRepository: RoomDecorationRepository {
    private let apiClient: APIClientProtocol

    public init(apiClient: APIClientProtocol) {
        self.apiClient = apiClient
    }

    public func load() async throws -> RoomDecorationSnapshot {
        try RoomDecorationDTO.toDomain(try await apiClient.invoke("room", method: "GET"))
    }

    public func save(_ decoration: RoomDecoration) async throws -> RoomDecorationSnapshot {
        try RoomDecorationDTO.toDomain(try await apiClient.invoke("room", method: "PUT", body: RoomDecorationDTO.body(from: decoration)))
    }
}
