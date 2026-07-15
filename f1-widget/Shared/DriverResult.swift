import Foundation

nonisolated struct DriverOption: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let code: String?
    let givenName: String
    let familyName: String
    let permanentNumber: String?
    let constructorName: String?
}

nonisolated struct DriverResultData: Codable, Equatable, Sendable {
    let driver: DriverOption
    let raceName: String
    let finishingPosition: Int?
    let resultStatus: String
    let seasonPoints: Double?
    let constructorName: String?
    let updatedAt: Date
    let isStale: Bool

    var finishText: String {
        if resultStatus.lowercased() == "finished", let finishingPosition {
            return "P\(finishingPosition)"
        }
        return resultStatus.uppercased()
    }

    var pointsText: String {
        "\(pointsValueText) PTS"
    }

    var pointsValueText: String {
        guard let seasonPoints else { return "—" }
        return Self.formatPoints(seasonPoints)
    }

    var teamName: String {
        constructorName ?? driver.constructorName ?? "Unknown team"
    }

    private static func formatPoints(_ points: Double) -> String {
        if points.rounded() == points {
            return String(Int(points))
        }
        return points.formatted(
            .number
                .locale(Locale(identifier: "en_US_POSIX"))
                .precision(.fractionLength(1))
        )
    }
}

nonisolated struct DriversEnvelope: Decodable, Sendable {
    let data: DriversPayload
    let meta: ResponseMetadata
}

nonisolated struct DriversPayload: Decodable, Sendable {
    let drivers: [DriverOption]
}

nonisolated struct DriverSnapshotEnvelope: Decodable, Sendable {
    let data: DriverSnapshotPayload
    let meta: ResponseMetadata
}

nonisolated struct DriverSnapshotPayload: Decodable, Sendable {
    let driverResultState: String
    let driverResult: DriverRaceResultPayload?
    let driverStanding: DriverStandingPayload?
}

nonisolated struct DriverRaceResultPayload: Decodable, Sendable {
    let driver: DriverOption
    let raceName: String
    let finishingPosition: Int?
    let status: DriverResultStatusPayload
}

nonisolated struct DriverResultStatusPayload: Decodable, Sendable {
    let kind: String
    let label: String
}

nonisolated struct DriverStandingPayload: Decodable, Sendable {
    let driverId: String
    let position: Int?
    let points: Double
    let wins: Int
    let constructorName: String?
}

nonisolated struct DriverResultAPIClient: Sendable {
    private let baseURL: URL
    private let session: URLSession

    init(
        baseURL: URL = URL(string: "https://f1-widget-api.iqbalrahman-f1.workers.dev")!,
        session: URLSession = .shared
    ) {
        self.baseURL = baseURL
        self.session = session
    }

    func fetchDrivers() async throws -> [DriverOption] {
        let response: DriversEnvelope = try await request(path: "/v1/drivers")
        return response.data.drivers
    }

    func fetchResult(driverId: String) async throws -> DriverResultData? {
        var components = URLComponents(
            url: baseURL.appending(path: "/v1/widget-snapshot"),
            resolvingAgainstBaseURL: false
        )
        components?.queryItems = [
            URLQueryItem(name: "driverId", value: driverId),
            URLQueryItem(name: "schema", value: "2"),
        ]
        guard let url = components?.url else { throw SeasonOverviewError.invalidResponse }

        let response: DriverSnapshotEnvelope = try await request(url: url)
        guard response.data.driverResultState == "available",
              let result = response.data.driverResult else {
            return nil
        }

        return DriverResultData(
            driver: result.driver,
            raceName: result.raceName,
            finishingPosition: result.finishingPosition,
            resultStatus: result.status.label,
            seasonPoints: response.data.driverStanding?.points,
            constructorName: response.data.driverStanding?.constructorName
                ?? result.driver.constructorName,
            updatedAt: .now,
            isStale: response.meta.stale
        )
    }

    private func request<Response: Decodable & Sendable>(path: String) async throws -> Response {
        try await request(url: baseURL.appending(path: path))
    }

    private func request<Response: Decodable & Sendable>(url: URL) async throws -> Response {
        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw SeasonOverviewError.invalidResponse
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            throw SeasonOverviewError.httpStatus(httpResponse.statusCode)
        }
        return try JSONDecoder().decode(Response.self, from: data)
    }
}

nonisolated struct DriverResultCache: Sendable {
    private let directoryURL: URL

    init(fileManager: FileManager = .default) {
        directoryURL = fileManager.containerURL(
            forSecurityApplicationGroupIdentifier: SeasonOverviewCache.appGroupIdentifier
        ) ?? fileManager.urls(for: .cachesDirectory, in: .userDomainMask)[0]
    }

    func loadDrivers() -> [DriverOption]? {
        decode([DriverOption].self, from: directoryURL.appending(path: "drivers.json"))
    }

    func saveDrivers(_ drivers: [DriverOption]) {
        encode(drivers, to: directoryURL.appending(path: "drivers.json"))
    }

    func loadResult(driverId: String) -> DriverResultData? {
        decode(DriverResultData.self, from: resultURL(driverId: driverId))
    }

    func saveResult(_ result: DriverResultData, driverId: String) {
        encode(result, to: resultURL(driverId: driverId))
    }

    private func resultURL(driverId: String) -> URL {
        let safeId = driverId.filter { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" }
        return directoryURL.appending(path: "driver-result-\(safeId).json")
    }

    private func decode<Value: Decodable>(_ type: Value.Type, from url: URL) -> Value? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? Self.decoder.decode(type, from: data)
    }

    private func encode<Value: Encodable>(_ value: Value, to url: URL) {
        guard let data = try? Self.encoder.encode(value) else { return }
        try? data.write(to: url, options: .atomic)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}

actor DriverResultRepository {
    static let live = DriverResultRepository()

    private let client: DriverResultAPIClient
    private let cache: DriverResultCache

    init(
        client: DriverResultAPIClient = DriverResultAPIClient(),
        cache: DriverResultCache = DriverResultCache()
    ) {
        self.client = client
        self.cache = cache
    }

    func drivers() async -> [DriverOption] {
        do {
            let drivers = try await client.fetchDrivers()
            cache.saveDrivers(drivers)
            return drivers
        } catch {
            return cache.loadDrivers() ?? []
        }
    }

    func result(driverId: String) async -> DriverResultData? {
        do {
            guard let result = try await client.fetchResult(driverId: driverId) else { return nil }
            cache.saveResult(result, driverId: driverId)
            return result
        } catch {
            guard let cached = cache.loadResult(driverId: driverId) else { return nil }
            return DriverResultData(
                driver: cached.driver,
                raceName: cached.raceName,
                finishingPosition: cached.finishingPosition,
                resultStatus: cached.resultStatus,
                seasonPoints: cached.seasonPoints,
                constructorName: cached.constructorName,
                updatedAt: cached.updatedAt,
                isStale: true
            )
        }
    }
}
