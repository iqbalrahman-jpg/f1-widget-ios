import Foundation
import Testing
@testable import f1_widget

struct NextRaceTests {
    @Test func formatsCountdownStates() {
        let now = Date(timeIntervalSince1970: 1_000_000)

        #expect(makeRace(startDate: now.addingTimeInterval(6 * 86_400)).countdownText(at: now) == "Starts in 6 days")
        #expect(makeRace(startDate: now.addingTimeInterval(30 * 3_600)).countdownText(at: now) == "Starts tomorrow")
        #expect(makeRace(startDate: now.addingTimeInterval(3 * 3_600)).countdownText(at: now) == "Starts in 3 hours")
        #expect(makeRace(startDate: now.addingTimeInterval(30 * 60)).countdownText(at: now) == "Race today")
    }

    @Test func formatsCompactCountdown() {
        let now = Date(timeIntervalSince1970: 1_000_000)

        #expect(makeRace(startDate: now.addingTimeInterval(6 * 86_400)).compactCountdownText(at: now) == "6D")
        #expect(makeRace(startDate: now.addingTimeInterval(3 * 3_600)).compactCountdownText(at: now) == "3H")
        #expect(makeRace(startDate: now.addingTimeInterval(30 * 60)).compactCountdownText(at: now) == "TODAY")
    }

    @Test func convertsUTCStartToLocalTime() throws {
        let startDate = try #require(ISO8601DateFormatter().date(from: "2026-07-19T13:00:00Z"))
        let jakarta = try #require(TimeZone(identifier: "Asia/Jakarta"))
        let race = makeRace(startDate: startDate)

        #expect(race.localDateTimeText(in: jakarta) == "Jul 19, 20:00")
        #expect(race.fullLocalStartText(in: jakarta) == "Sunday at 20:00")
    }

    @Test func handlesMissingRaceStartTime() {
        let race = makeRace(startDate: nil)

        #expect(race.compactCountdownText(at: .now) == "TBA")
        #expect(race.countdownText(at: .now) == "Start time unavailable")
        #expect(race.localDateTimeText() == nil)
        #expect(race.scheduledDateText == "Jul 19, time TBA")
    }

    @Test func decodesUpcomingBackendResponse() throws {
        let envelope = try JSONDecoder().decode(NextRaceEnvelope.self, from: upcomingResponse)
        let snapshot = try NextRaceSnapshot(
            envelope: envelope,
            updatedAt: Date(timeIntervalSince1970: 1_000_000)
        )

        #expect(snapshot.phase == .upcoming)
        #expect(snapshot.race?.compactName == "BELGIAN")
        #expect(snapshot.race?.circuitId == "spa")
        #expect(snapshot.race?.locality == "Spa")
        #expect(snapshot.race?.country == "Belgium")
        #expect(snapshot.race?.startDate != nil)
        #expect(snapshot.isStale == false)
    }

    @Test func decodesOlderResponseWithoutCircuitID() throws {
        let data = Data(
            String(decoding: upcomingResponse, as: UTF8.self)
                .replacingOccurrences(of: "\"circuitId\": \"spa\",", with: "")
                .utf8
        )
        let envelope = try JSONDecoder().decode(NextRaceEnvelope.self, from: data)
        let snapshot = try NextRaceSnapshot(envelope: envelope)

        #expect(snapshot.race?.circuitId == nil)
        #expect(CircuitArtwork.assetName(for: snapshot.race?.circuitId) == nil)
    }

    @Test func mapsEveryCurrentSeasonCircuitToArtwork() {
        let expectedIDs: Set<String> = [
            "albert_park", "shanghai", "suzuka", "miami", "villeneuve", "monaco",
            "catalunya", "red_bull_ring", "silverstone", "spa", "hungaroring",
            "zandvoort", "monza", "madring", "baku", "marina_bay", "americas",
            "rodriguez", "interlagos", "vegas", "losail", "yas_marina",
        ]

        #expect(CircuitArtwork.supportedCircuitIDs == expectedIDs)
        #expect(expectedIDs.allSatisfy { CircuitArtwork.assetName(for: $0) != nil })
        #expect(CircuitArtwork.assetName(for: "future_circuit") == nil)
        #expect(CircuitArtwork.assetName(for: nil) == nil)
    }

    @Test func handlesSeasonBoundary() throws {
        let json = Data(
            """
            {
              "data": { "raceState": { "kind": "seasonCompleted" } },
              "meta": {
                "generatedAt": "2026-12-01T00:00:00.000Z",
                "stale": false,
                "scheduleUpdatedAt": "2026-12-01T00:00:00.000Z",
                "resultsUpdatedAt": null,
                "driversUpdatedAt": null,
                "standingsUpdatedAt": null
              }
            }
            """.utf8
        )
        let envelope = try JSONDecoder().decode(NextRaceEnvelope.self, from: json)
        let snapshot = try NextRaceSnapshot(envelope: envelope)

        #expect(snapshot.phase == .seasonCompleted)
        #expect(snapshot.race == nil)
    }

    @Test func apiFailureUsesCachedData() async throws {
        let context = try makeCache()
        defer { try? FileManager.default.removeItem(at: context.directory) }
        context.cache.save(makeSnapshot(isStale: false))

        let repository = NextRaceRepository(cache: context.cache) {
            throw TestError.apiUnavailable
        }
        let result = await repository.load()

        #expect(result?.phase == .upcoming)
        #expect(result?.race?.raceName == "Belgian Grand Prix")
        #expect(result?.isStale == true)
    }

    @Test func apiFailureWithoutCachedDataReturnsNil() async throws {
        let context = try makeCache()
        defer { try? FileManager.default.removeItem(at: context.directory) }

        let repository = NextRaceRepository(cache: context.cache) {
            throw TestError.apiUnavailable
        }

        #expect(await repository.load() == nil)
    }

    private var upcomingResponse: Data {
        Data(
            """
            {
              "data": {
                "raceState": {
                  "kind": "upcoming",
                  "nextRace": {
                    "season": "2026",
                    "round": "10",
                    "raceName": "Belgian Grand Prix",
                    "circuitId": "spa",
                    "circuitName": "Circuit de Spa-Francorchamps",
                    "locality": "Spa",
                    "country": "Belgium",
                    "scheduledDate": "2026-07-19",
                    "startDate": "2026-07-19T13:00:00.000Z"
                  }
                }
              },
              "meta": {
                "generatedAt": "2026-07-15T00:00:00.000Z",
                "stale": false,
                "scheduleUpdatedAt": "2026-07-15T00:00:00.000Z",
                "resultsUpdatedAt": "2026-07-15T00:00:00.000Z",
                "driversUpdatedAt": null,
                "standingsUpdatedAt": null
              }
            }
            """.utf8
        )
    }

    private func makeRace(startDate: Date?) -> NextRace {
        let scheduledDate = DateComponents(
            calendar: Calendar(identifier: .gregorian),
            timeZone: TimeZone(secondsFromGMT: 0),
            year: 2026,
            month: 7,
            day: 19
        ).date
        return NextRace(
            season: "2026",
            round: "10",
            raceName: "Belgian Grand Prix",
            circuitName: "Circuit de Spa-Francorchamps",
            locality: "Spa",
            country: "Belgium",
            scheduledDate: scheduledDate,
            startDate: startDate
        )
    }

    private func makeSnapshot(isStale: Bool) -> NextRaceSnapshot {
        NextRaceSnapshot(
            phase: .upcoming,
            race: makeRace(startDate: Date(timeIntervalSince1970: 2_000_000)),
            updatedAt: Date(timeIntervalSince1970: 1_000_000),
            isStale: isStale
        )
    }

    private func makeCache() throws -> (cache: NextRaceCache, directory: URL) {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "next-race-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return (NextRaceCache(directoryURL: directory), directory)
    }

    private enum TestError: Error {
        case apiUnavailable
    }
}
