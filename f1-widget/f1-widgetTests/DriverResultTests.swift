import Foundation
import Testing
@testable import f1_widget

struct DriverResultTests {
    @Test func formatsHamiltonResultAndStanding() {
        let result = makeResult(
            finishingPosition: 3,
            status: "Finished",
            points: 147,
            constructor: "Ferrari"
        )

        #expect(result.finishText == "P3")
        #expect(result.pointsText == "147 PTS")
        #expect(result.pointsValueText == "147")
        #expect(result.teamName == "Ferrari")
    }

    @Test func showsNonFinishedStatusInsteadOfPosition() {
        let result = makeResult(
            finishingPosition: 18,
            status: "DNF",
            points: 147,
            constructor: "Ferrari"
        )

        #expect(result.finishText == "DNF")
    }

    @Test func formatsFractionalPoints() {
        let result = makeResult(
            finishingPosition: 10,
            status: "Finished",
            points: 12.5,
            constructor: "Mercedes"
        )

        #expect(result.pointsText == "12.5 PTS")
        #expect(result.pointsValueText == "12.5")
    }

    @Test func handlesMissingStanding() {
        let result = makeResult(
            finishingPosition: 3,
            status: "Finished",
            points: nil,
            constructor: nil
        )

        #expect(result.pointsText == "— PTS")
        #expect(result.pointsValueText == "—")
    }

    @Test func decodesLiveSnapshotContract() throws {
        let json = Data(
            """
            {
              "data": {
                "driverResultState": "available",
                "driverResult": {
                  "driver": {
                    "id": "hamilton",
                    "code": "HAM",
                    "givenName": "Lewis",
                    "familyName": "Hamilton",
                    "permanentNumber": "44",
                    "constructorName": "Ferrari"
                  },
                  "raceName": "British Grand Prix",
                  "finishingPosition": 3,
                  "status": { "kind": "finished", "label": "Finished" }
                },
                "driverStanding": {
                  "driverId": "hamilton",
                  "position": 3,
                  "points": 147,
                  "wins": 1,
                  "constructorName": "Ferrari"
                }
              },
              "meta": {
                "generatedAt": "2026-07-14T11:06:49.750Z",
                "stale": false,
                "scheduleUpdatedAt": "2026-07-14T08:58:31.273Z",
                "resultsUpdatedAt": "2026-07-14T08:58:31.273Z",
                "driversUpdatedAt": null,
                "standingsUpdatedAt": "2026-07-14T11:06:49.750Z"
              }
            }
            """.utf8
        )

        let snapshot = try JSONDecoder().decode(DriverSnapshotEnvelope.self, from: json)

        #expect(snapshot.data.driverResult?.driver.givenName == "Lewis")
        #expect(snapshot.data.driverResult?.driver.permanentNumber == "44")
        #expect(snapshot.data.driverResult?.finishingPosition == 3)
        #expect(snapshot.data.driverStanding?.points == 147)
        #expect(snapshot.data.driverStanding?.constructorName == "Ferrari")
    }

    private func makeResult(
        finishingPosition: Int?,
        status: String,
        points: Double?,
        constructor: String?
    ) -> DriverResultData {
        DriverResultData(
            driver: DriverOption(
                id: "hamilton",
                code: "HAM",
                givenName: "Lewis",
                familyName: "Hamilton",
                permanentNumber: "44",
                constructorName: constructor
            ),
            raceName: "British Grand Prix",
            finishingPosition: finishingPosition,
            resultStatus: status,
            seasonPoints: points,
            constructorName: constructor,
            updatedAt: Date(timeIntervalSince1970: 0),
            isStale: false
        )
    }
}
