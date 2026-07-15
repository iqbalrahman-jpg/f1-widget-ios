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

        #expect(response.data.season == "2026")
        #expect(response.data.completedRaces == 9)
        #expect(response.data.totalRaces == 22)
        #expect(response.data.completionPercentage == 40.9)
    }

    @Test func selectsUpcomingRaceCountry() throws {
        let json = Data(
            """
            {
              "data": {
                "raceState": {
                  "kind": "upcoming",
                  "nextRace": {
                    "season": "2026",
                    "round": "10",
                    "raceName": "Belgian Grand Prix",
                    "circuitName": "Circuit de Spa-Francorchamps",
                    "locality": "Spa",
                    "country": "Belgium",
                    "scheduledDate": "2026-07-19",
                    "startDate": "2026-07-19T13:00:00.000Z"
                  }
                }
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

        let response = try JSONDecoder().decode(NextRaceEnvelope.self, from: json)

        #expect(response.data.raceState.displayedRace?.country == "Belgium")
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
