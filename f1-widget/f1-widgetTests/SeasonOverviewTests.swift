import Foundation
import Testing
@testable import f1_widget

struct SeasonOverviewTests {
    @Test func formatsRequestedSeasonValues() {
        let overview = makeOverview(
            totalRaces: 20,
            completedRaces: 8,
            completionPercentage: 40.6,
            country: "Belgium"
        )

        #expect(overview.displayedPercentage == 40)
        #expect(overview.grandPrixCountText == "8/20 GP")
        #expect(overview.footerText == "BELGIUM · 2026")
        #expect(overview.progressFraction == 0.4)
    }

    @Test func clampsPercentageAndProgress() {
        let overview = makeOverview(
            totalRaces: 20,
            completedRaces: 25,
            completionPercentage: 140,
            country: nil
        )

        #expect(overview.displayedPercentage == 100)
        #expect(overview.progressFraction == 1)
        #expect(overview.footerText == "2026")
    }

    @Test func handlesSeasonWithoutSchedule() {
        let overview = makeOverview(
            totalRaces: 0,
            completedRaces: 0,
            completionPercentage: 0,
            country: nil
        )

        #expect(overview.progressFraction == 0)
        #expect(overview.grandPrixCountText == "0/0 GP")
    }

    @Test func decodesBackendSeasonProgress() throws {
        let json = Data(
            """
            {
              "data": {
                "season": "2026",
                "totalRaces": 22,
                "completedRaces": 9,
                "remainingRaces": 13,
                "completionPercentage": 40.9,
                "recentRaceCountry": "United Kingdom"
              },
              "meta": {
                "generatedAt": "2026-07-14T10:34:19.142Z",
                "stale": false,
                "scheduleUpdatedAt": "2026-07-14T08:58:31.273Z",
                "resultsUpdatedAt": "2026-07-14T08:58:31.273Z",
                "driversUpdatedAt": null
              }
            }
            """.utf8
        )

        let response = try JSONDecoder().decode(SeasonProgressEnvelope.self, from: json)

        #expect(response.data.season == "2026")
        #expect(response.data.completedRaces == 9)
        #expect(response.data.totalRaces == 22)
        #expect(response.data.completionPercentage == 40.9)
        #expect(response.data.recentRaceCountry == "United Kingdom")
    }

    @Test func decodesOlderSeasonResponseWithoutRecentCountry() throws {
        let json = Data(
            """
            {
              "data": {
                "season": "2026",
                "totalRaces": 22,
                "completedRaces": 9,
                "remainingRaces": 13,
                "completionPercentage": 40.9
              },
              "meta": {
                "generatedAt": "2026-07-14T10:34:19.142Z",
                "stale": false,
                "scheduleUpdatedAt": "2026-07-14T08:58:31.273Z",
                "resultsUpdatedAt": "2026-07-14T08:58:31.273Z",
                "driversUpdatedAt": null
              }
            }
            """.utf8
        )

        let response = try JSONDecoder().decode(SeasonProgressEnvelope.self, from: json)

        #expect(response.data.recentRaceCountry == nil)
    }

    @Test func clientRequestsOnlySeasonProgress() async throws {
        SeasonOverviewURLProtocol.requestedPaths = []
        SeasonOverviewURLProtocol.responseData = Data(
            """
            {
              "data": {
                "season": "2026",
                "totalRaces": 22,
                "completedRaces": 9,
                "remainingRaces": 13,
                "completionPercentage": 40.9,
                "recentRaceCountry": "United Kingdom"
              },
              "meta": {
                "generatedAt": "2026-07-15T00:00:00.000Z",
                "stale": false,
                "scheduleUpdatedAt": "2026-07-15T00:00:00.000Z",
                "resultsUpdatedAt": "2026-07-15T00:00:00.000Z"
              }
            }
            """.utf8
        )

        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SeasonOverviewURLProtocol.self]
        let session = URLSession(configuration: configuration)
        defer {
            session.invalidateAndCancel()
            SeasonOverviewURLProtocol.requestedPaths = []
            SeasonOverviewURLProtocol.responseData = Data()
        }

        let client = SeasonOverviewAPIClient(
            baseURL: URL(string: "https://example.test")!,
            session: session
        )
        let overview = try await client.fetch()

        #expect(SeasonOverviewURLProtocol.requestedPaths == ["/v1/races/season-progress"])
        #expect(overview.featuredCountry == "United Kingdom")
        #expect(overview.isStale == false)
    }

    private func makeOverview(
        totalRaces: Int,
        completedRaces: Int,
        completionPercentage: Double,
        country: String?
    ) -> SeasonOverview {
        SeasonOverview(
            season: "2026",
            totalRaces: totalRaces,
            completedRaces: completedRaces,
            completionPercentage: completionPercentage,
            featuredCountry: country,
            updatedAt: Date(timeIntervalSince1970: 0),
            isStale: false
        )
    }
}

private final class SeasonOverviewURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var requestedPaths: [String] = []
    nonisolated(unsafe) static var responseData = Data()

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        Self.requestedPaths.append(request.url?.path ?? "")
        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Self.responseData)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
