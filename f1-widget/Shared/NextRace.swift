import Foundation

nonisolated enum NextRacePhase: String, Codable, Equatable, Sendable {
    case upcoming
    case inProgress
    case awaitingResults
    case seasonCompleted
}

nonisolated struct NextRace: Codable, Equatable, Sendable {
    let season: String
    let round: String
    let raceName: String
    let circuitId: String?
    let circuitName: String
    let locality: String
    let country: String
    let scheduledDate: Date?
    let startDate: Date?

    init(
        season: String,
        round: String,
        raceName: String,
        circuitId: String? = nil,
        circuitName: String,
        locality: String,
        country: String,
        scheduledDate: Date?,
        startDate: Date?
    ) {
        self.season = season
        self.round = round
        self.raceName = raceName
        self.circuitId = circuitId
        self.circuitName = circuitName
        self.locality = locality
        self.country = country
        self.scheduledDate = scheduledDate
        self.startDate = startDate
    }

    var compactName: String {
        let suffix = " Grand Prix"
        let name = raceName.lowercased().hasSuffix(suffix.lowercased())
            ? String(raceName.dropLast(suffix.count))
            : raceName
        return name.uppercased()
    }

    func countdownText(at date: Date) -> String {
        guard let startDate else { return "Start time unavailable" }

        let seconds = startDate.timeIntervalSince(date)
        if seconds >= 48 * 60 * 60 {
            return "Starts in \(Int(ceil(seconds / (24 * 60 * 60)))) days"
        }
        if seconds >= 24 * 60 * 60 {
            return "Starts tomorrow"
        }
        if seconds >= 60 * 60 {
            let hours = Int(ceil(seconds / (60 * 60)))
            return "Starts in \(hours) hour\(hours == 1 ? "" : "s")"
        }
        return "Race today"
    }

    func compactCountdownText(at date: Date) -> String {
        guard let startDate else { return "TBA" }

        let seconds = startDate.timeIntervalSince(date)
        if seconds >= 48 * 60 * 60 {
            return "\(Int(ceil(seconds / (24 * 60 * 60))))D"
        }
        if seconds >= 24 * 60 * 60 {
            return "1D"
        }
        if seconds >= 60 * 60 {
            return "\(Int(ceil(seconds / (60 * 60))))H"
        }
        return "TODAY"
    }
    
    func localDateText(in timeZone: TimeZone = .current) -> String {
        if let startDate {
            return Self.format(startDate, dateFormat: "MMM d", timeZone: timeZone)
        }

        guard let scheduledDate else { return "Date TBA" }
        return Self.format(
            scheduledDate,
            dateFormat: "MMM d",
            timeZone: TimeZone(secondsFromGMT: 0)!
        )
    }

    func localDateTimeText(in timeZone: TimeZone = .current) -> String? {
        guard let startDate else { return nil }
        return Self.format(startDate, dateFormat: "MMM d, HH:mm", timeZone: timeZone)
    }

    func fullLocalStartText(in timeZone: TimeZone = .current) -> String? {
        guard let startDate else { return nil }
        return Self.format(startDate, dateFormat: "EEEE 'at' HH:mm", timeZone: timeZone)
    }

    var scheduledDateText: String {
        guard let scheduledDate else { return "Date and time TBA" }
        let utc = TimeZone(secondsFromGMT: 0)!
        return "\(Self.format(scheduledDate, dateFormat: "MMM d", timeZone: utc)), time TBA"
    }

    init(payload: RacePayload) {
        season = payload.season
        round = payload.round
        raceName = payload.raceName
        circuitId = payload.circuitId
        circuitName = payload.circuitName
        locality = payload.locality
        country = payload.country
        scheduledDate = Self.parseScheduledDate(payload.scheduledDate)
        startDate = payload.startDate.flatMap(Self.parseISO8601)
    }

    private static func parseISO8601(_ value: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: value) ?? ISO8601DateFormatter().date(from: value)
    }

    private static func parseScheduledDate(_ value: String) -> Date? {
        let components = value.split(separator: "-").compactMap { Int($0) }
        guard components.count == 3 else { return nil }

        var dateComponents = DateComponents()
        dateComponents.calendar = Calendar(identifier: .gregorian)
        dateComponents.timeZone = TimeZone(secondsFromGMT: 0)
        dateComponents.year = components[0]
        dateComponents.month = components[1]
        dateComponents.day = components[2]
        return dateComponents.date
    }

    private static func format(_ date: Date, dateFormat: String, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = dateFormat
        return formatter.string(from: date)
    }
}

nonisolated struct NextRaceSnapshot: Codable, Equatable, Sendable {
    let phase: NextRacePhase
    let race: NextRace?
    let updatedAt: Date
    let isStale: Bool

    init(
        phase: NextRacePhase,
        race: NextRace?,
        updatedAt: Date,
        isStale: Bool
    ) {
        self.phase = phase
        self.race = race
        self.updatedAt = updatedAt
        self.isStale = isStale
    }

    init(envelope: NextRaceEnvelope, updatedAt: Date = .now) throws {
        let state = envelope.data.raceState
        switch state.kind {
        case NextRacePhase.upcoming.rawValue:
            guard let payload = state.nextRace else { throw SeasonOverviewError.invalidResponse }
            phase = .upcoming
            race = NextRace(payload: payload)
        case NextRacePhase.inProgress.rawValue:
            guard let payload = state.race else { throw SeasonOverviewError.invalidResponse }
            phase = .inProgress
            race = NextRace(payload: payload)
        case NextRacePhase.awaitingResults.rawValue:
            guard let payload = state.race else { throw SeasonOverviewError.invalidResponse }
            phase = .awaitingResults
            race = NextRace(payload: payload)
        case NextRacePhase.seasonCompleted.rawValue:
            phase = .seasonCompleted
            race = nil
        default:
            throw SeasonOverviewError.invalidResponse
        }

        self.updatedAt = updatedAt
        isStale = envelope.meta.stale
    }

    func markedStale() -> NextRaceSnapshot {
        NextRaceSnapshot(phase: phase, race: race, updatedAt: updatedAt, isStale: true)
    }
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
    let circuitId: String?
    let circuitName: String
    let locality: String
    let country: String
    let scheduledDate: String
    let startDate: String?
}

nonisolated enum CircuitArtwork {
    private static let assetNames = [
        "albert_park": "Circuit-albert_park",
        "shanghai": "Circuit-shanghai",
        "suzuka": "Circuit-suzuka",
        "miami": "Circuit-miami",
        "villeneuve": "Circuit-villeneuve",
        "monaco": "Circuit-monaco",
        "catalunya": "Circuit-catalunya",
        "red_bull_ring": "Circuit-red_bull_ring",
        "silverstone": "Circuit-silverstone",
        "spa": "Circuit-spa",
        "hungaroring": "Circuit-hungaroring",
        "zandvoort": "Circuit-zandvoort",
        "monza": "Circuit-monza",
        "madring": "Circuit-madring",
        "baku": "Circuit-baku",
        "marina_bay": "Circuit-marina_bay",
        "americas": "Circuit-americas",
        "rodriguez": "Circuit-rodriguez",
        "interlagos": "Circuit-interlagos",
        "vegas": "Circuit-vegas",
        "losail": "Circuit-losail",
        "yas_marina": "Circuit-yas_marina",
    ]

    static var supportedCircuitIDs: Set<String> {
        Set(assetNames.keys)
    }

    static func assetName(for circuitID: String?) -> String? {
        guard let circuitID else { return nil }
        return assetNames[circuitID]
    }
}

nonisolated struct NextRaceAPIClient: Sendable {
    private let baseURL: URL
    private let session: URLSession

    init(
        baseURL: URL = URL(string: "https://f1-widget-api.iqbalrahman-f1.workers.dev")!,
        session: URLSession = .shared
    ) {
        self.baseURL = baseURL
        self.session = session
    }

    func fetch() async throws -> NextRaceSnapshot {
        let url = baseURL.appending(path: "/v1/races/next")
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

        let envelope = try JSONDecoder().decode(NextRaceEnvelope.self, from: data)
        return try NextRaceSnapshot(envelope: envelope)
    }
}

nonisolated struct NextRaceCache: Sendable {
    private let fileURL: URL

    init(fileManager: FileManager = .default, directoryURL: URL? = nil) {
        let directory = directoryURL
            ?? fileManager.containerURL(
                forSecurityApplicationGroupIdentifier: SeasonOverviewCache.appGroupIdentifier
            )
            ?? fileManager.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        fileURL = directory.appending(path: "next-race.json")
    }

    func load() -> NextRaceSnapshot? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? Self.decoder.decode(NextRaceSnapshot.self, from: data)
    }

    func save(_ snapshot: NextRaceSnapshot) {
        guard let data = try? Self.encoder.encode(snapshot) else { return }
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

actor NextRaceRepository {
    static let live = NextRaceRepository()

    private let fetchRemote: @Sendable () async throws -> NextRaceSnapshot
    private let cache: NextRaceCache

    init(
        client: NextRaceAPIClient = NextRaceAPIClient(),
        cache: NextRaceCache = NextRaceCache()
    ) {
        fetchRemote = { try await client.fetch() }
        self.cache = cache
    }

    init(
        cache: NextRaceCache,
        fetchRemote: @escaping @Sendable () async throws -> NextRaceSnapshot
    ) {
        self.fetchRemote = fetchRemote
        self.cache = cache
    }

    func load() async -> NextRaceSnapshot? {
        do {
            let snapshot = try await fetchRemote()
            cache.save(snapshot)
            return snapshot
        } catch {
            return cache.load()?.markedStale()
        }
    }
}
