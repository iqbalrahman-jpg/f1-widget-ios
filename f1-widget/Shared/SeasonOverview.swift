import Foundation

nonisolated struct SeasonOverview: Codable, Equatable, Sendable {
    let season: String?
    let totalRaces: Int
    let completedRaces: Int
    let completionPercentage: Double
    let featuredCountry: String?
    let updatedAt: Date
    let isStale: Bool

    var displayedPercentage: Int {
        min(100, max(0, Int(completionPercentage.rounded(.down))))
    }

    var progressFraction: Double {
        guard totalRaces > 0 else { return 0 }
        return min(1, max(0, Double(completedRaces) / Double(totalRaces)))
    }

    var grandPrixCountText: String {
        "\(completedRaces)/\(totalRaces) GP"
    }

    var footerText: String {
        [featuredCountry?.uppercased(), season]
            .compactMap { value in
                guard let value, !value.isEmpty else { return nil }
                return value
            }
            .joined(separator: " · ")
    }
}

nonisolated struct SeasonProgressEnvelope: Decodable, Sendable {
    let data: SeasonProgressPayload
    let meta: ResponseMetadata
}

nonisolated struct SeasonProgressPayload: Decodable, Sendable {
    let season: String?
    let totalRaces: Int
    let completedRaces: Int
    let remainingRaces: Int
    let completionPercentage: Double
}

nonisolated struct NextRaceEnvelope: Decodable, Sendable {
    let data: NextRacePayload
    let meta: ResponseMetadata
}

nonisolated struct NextRacePayload: Decodable, Sendable {
    let raceState: RaceStatePayload
}

nonisolated struct RaceStatePayload: Decodable, Sendable {
    let kind: String
    let nextRace: RacePayload?
    let race: RacePayload?

    var displayedRace: RacePayload? {
        nextRace ?? race
    }
}

nonisolated struct RacePayload: Decodable, Sendable {
    let season: String
    let round: String
    let raceName: String
    let circuitName: String
    let locality: String
    let country: String
    let scheduledDate: String
    let startDate: String?
}

nonisolated struct ResponseMetadata: Decodable, Sendable {
    let generatedAt: String
    let stale: Bool
    let scheduleUpdatedAt: String?
    let resultsUpdatedAt: String?
    let driversUpdatedAt: String?
    let standingsUpdatedAt: String?

    private enum CodingKeys: String, CodingKey {
        case generatedAt
        case stale
        case scheduleUpdatedAt
        case resultsUpdatedAt
        case driversUpdatedAt
        case standingsUpdatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        generatedAt = try container.decode(String.self, forKey: .generatedAt)
        stale = try container.decode(Bool.self, forKey: .stale)
        scheduleUpdatedAt = try container.decodeIfPresent(String.self, forKey: .scheduleUpdatedAt)
        resultsUpdatedAt = try container.decodeIfPresent(String.self, forKey: .resultsUpdatedAt)
        driversUpdatedAt = try container.decodeIfPresent(String.self, forKey: .driversUpdatedAt)
        standingsUpdatedAt = try container.decodeIfPresent(String.self, forKey: .standingsUpdatedAt)
    }
}

nonisolated enum SeasonOverviewError: Error {
    case invalidResponse
    case httpStatus(Int)
}

nonisolated struct SeasonOverviewAPIClient: Sendable {
    private let baseURL: URL
    private let session: URLSession

    init(
        baseURL: URL = URL(string: "https://f1-widget-api.iqbalrahman-f1.workers.dev")!,
        session: URLSession = .shared
    ) {
        self.baseURL = baseURL
        self.session = session
    }

    func fetch() async throws -> SeasonOverview {
        async let progress: SeasonProgressEnvelope = request(path: "/v1/races/season-progress")
        async let nextRace: NextRaceEnvelope = request(path: "/v1/races/next")

        let (progressResponse, raceResponse) = try await (progress, nextRace)
        let country = raceResponse.data.raceState.displayedRace?.country

        return SeasonOverview(
            season: progressResponse.data.season,
            totalRaces: progressResponse.data.totalRaces,
            completedRaces: progressResponse.data.completedRaces,
            completionPercentage: progressResponse.data.completionPercentage,
            featuredCountry: country,
            updatedAt: .now,
            isStale: progressResponse.meta.stale || raceResponse.meta.stale
        )
    }

    private func request<Response: Decodable & Sendable>(path: String) async throws -> Response {
        let url = baseURL.appending(path: path)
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

nonisolated struct SeasonOverviewCache: Sendable {
    static let appGroupIdentifier = "group.iqbal.rahman.f1-widget"

    private let fileURL: URL

    init(fileManager: FileManager = .default) {
        let containerURL = fileManager.containerURL(
            forSecurityApplicationGroupIdentifier: Self.appGroupIdentifier
        ) ?? fileManager.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        fileURL = containerURL.appending(path: "season-overview.json")
    }

    func load() -> SeasonOverview? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? Self.decoder.decode(SeasonOverview.self, from: data)
    }

    func save(_ overview: SeasonOverview) {
        guard let data = try? Self.encoder.encode(overview) else { return }
        try? data.write(to: fileURL, options: .atomic)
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

actor SeasonOverviewRepository {
    static let live = SeasonOverviewRepository()

    private let client: SeasonOverviewAPIClient
    private let cache: SeasonOverviewCache

    init(
        client: SeasonOverviewAPIClient = SeasonOverviewAPIClient(),
        cache: SeasonOverviewCache = SeasonOverviewCache()
    ) {
        self.client = client
        self.cache = cache
    }

    func load() async -> SeasonOverview? {
        do {
            let overview = try await client.fetch()
            cache.save(overview)
            return overview
        } catch {
            guard let cached = cache.load() else { return nil }
            return SeasonOverview(
                season: cached.season,
                totalRaces: cached.totalRaces,
                completedRaces: cached.completedRaces,
                completionPercentage: cached.completionPercentage,
                featuredCountry: cached.featuredCountry,
                updatedAt: cached.updatedAt,
                isStale: true
            )
        }
    }
}
