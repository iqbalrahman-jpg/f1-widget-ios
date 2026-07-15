import SwiftUI
import WidgetKit

struct PlaceholderEntry: TimelineEntry {
    let date: Date
}

struct PlaceholderTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> PlaceholderEntry {
        PlaceholderEntry(date: .now)
    }

    func getSnapshot(in context: Context, completion: @escaping (PlaceholderEntry) -> Void) {
        completion(PlaceholderEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PlaceholderEntry>) -> Void) {
        let entry = PlaceholderEntry(date: .now)
        let nextRefresh = Calendar.current.date(byAdding: .hour, value: 6, to: entry.date)
            ?? entry.date.addingTimeInterval(6 * 60 * 60)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

struct DriverResultEntry: TimelineEntry {
    let date: Date
    let result: DriverResultData?
    let selectedDriver: DriverEntity
}

struct DriverResultTimelineProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> DriverResultEntry {
        DriverResultEntry(date: .now, result: .preview, selectedDriver: .hamilton)
    }

    func snapshot(for configuration: DriverWidgetIntent, in context: Context) async -> DriverResultEntry {
        if context.isPreview {
            return DriverResultEntry(date: .now, result: .preview, selectedDriver: .hamilton)
        }
        return await entry(for: configuration)
    }

    func timeline(for configuration: DriverWidgetIntent, in context: Context) async -> Timeline<DriverResultEntry> {
        let entry = await entry(for: configuration)
        let nextRefresh = Calendar.current.date(byAdding: .hour, value: 6, to: entry.date)
            ?? entry.date.addingTimeInterval(6 * 60 * 60)
        return Timeline(entries: [entry], policy: .after(nextRefresh))
    }

    private func entry(for configuration: DriverWidgetIntent) async -> DriverResultEntry {
        let driver = configuration.driver ?? .hamilton
        let result = await DriverResultRepository.live.result(driverId: driver.id)
        return DriverResultEntry(date: .now, result: result, selectedDriver: driver)
    }
}

struct DriverResultWidgetView: View {
    let entry: DriverResultEntry

    var body: some View {
        if let result = entry.result {
            VStack(alignment: .leading, spacing: -1) {
                HStack(spacing: -1) {
                    Text(result.driver.givenName)
                        .font(.system(size: 8, weight: .regular))
                        .lineLimit(1)

                    if let number = result.driver.permanentNumber {
                        Text(" - \(number)")
                            .font(.system(size: 8, weight: .semibold))
                            .lineLimit(1)
                    }

                    Spacer()
                }

                Text(result.driver.familyName)
                    .font(.system(size: 12, weight: .bold))
                    .lineLimit(1)

                HStack(spacing: -1) {
                    metric(value: result.finishText, label: "POS")
                    Spacer()
                    metric(value: result.pointsValueText, label: "PTS")
                }
                .padding(.top, 4)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                "\(result.driver.givenName) \(result.driver.familyName), "
                    + "number \(result.driver.permanentNumber ?? "unknown"), "
                    + "latest result \(result.finishText), "
                    + "\(result.pointsText), team \(result.teamName)"
                    + (result.isStale ? ", showing cached data" : "")
            )
        } else {
            VStack(spacing: -1) {
                Text(entry.selectedDriver.compactCode)
                    .font(.system(size: 8, weight: .semibold))
                Text("—")
                    .font(.system(size: 18, weight: .bold))
                Text("NO RESULT")
                    .font(.system(size: 6, weight: .semibold))
                    .lineLimit(1)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                "No result available for \(entry.selectedDriver.givenName) "
                    + entry.selectedDriver.familyName
            )
        }
    }

    private func metric(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: -1) {
            Text(value)
                .font(.system(size: 10, weight: .bold).monospacedDigit())
                .lineLimit(1)

            Text(label)
                .font(.system(size: 8, weight: .regular))
        }
    }
}

struct NextRaceWidgetView: View {
    let entry: PlaceholderEntry

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()

            VStack(spacing: 2) {
                Image(systemName: "flag.checkered")
                    .font(.caption)
                Text("—")
                    .font(.title3.weight(.bold))
                Text("NEXT")
                    .font(.system(size: 8, weight: .semibold))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Next race schedule unavailable.")
    }
}

struct SeasonOverviewEntry: TimelineEntry {
    let date: Date
    let overview: SeasonOverview?
}

struct SeasonOverviewTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> SeasonOverviewEntry {
        SeasonOverviewEntry(date: .now, overview: .preview)
    }

    func getSnapshot(in context: Context, completion: @escaping (SeasonOverviewEntry) -> Void) {
        if context.isPreview {
            completion(SeasonOverviewEntry(date: .now, overview: .preview))
            return
        }

        Task {
            let overview = await SeasonOverviewRepository.live.load()
            completion(SeasonOverviewEntry(date: .now, overview: overview))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SeasonOverviewEntry>) -> Void) {
        Task {
            let overview = await SeasonOverviewRepository.live.load()
            let entry = SeasonOverviewEntry(date: .now, overview: overview)
            let nextRefresh = Calendar.current.date(byAdding: .hour, value: 6, to: entry.date)
                ?? entry.date.addingTimeInterval(6 * 60 * 60)
            completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
        }
    }
}

struct SeasonOverviewWidgetView: View {
    let entry: SeasonOverviewEntry

    var body: some View {
        if let overview = entry.overview, overview.totalRaces > 0 {
            VStack(spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(overview.displayedPercentage)%")
                        .font(.headline.monospacedDigit())

                    Spacer(minLength: 8)

                    Text(overview.grandPrixCountText)
                        .font(.caption.weight(.semibold).monospacedDigit())
                }

                ProgressView(value: overview.progressFraction)
                    .progressViewStyle(.linear)
                    .tint(.primary)

                HStack(spacing: 4) {
                    if overview.isStale {
                        Image(systemName: "wifi.slash")
                            .font(.system(size: 8))
                            .accessibilityLabel("Showing cached data")
                    }

                    Spacer(minLength: 4)

                    Text(overview.footerText)
                        .font(.caption2.weight(.medium))
                        .lineLimit(1)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                "Season \(overview.season ?? "unknown"), "
                    + "\(overview.displayedPercentage) percent complete, "
                    + "\(overview.completedRaces) of \(overview.totalRaces) Grands Prix, "
                    + overview.footerText
            )
        } else {
            VStack(alignment: .leading, spacing: 4) {
                Label("F1 SEASON", systemImage: "flag.checkered")
                    .font(.caption2.weight(.semibold))

                Text("Season data unavailable")
                    .font(.caption.weight(.medium))

                ProgressView(value: 0)
                    .progressViewStyle(.linear)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }
}

struct DriverResultWidget: Widget {
    private let kind = "driver-result-widget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: kind,
            intent: DriverWidgetIntent.self,
            provider: DriverResultTimelineProvider()
        ) { entry in
            DriverResultWidgetView(entry: entry)
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Driver Result")
        .description("Shows the selected driver's latest result on the Lock Screen.")
        .supportedFamilies([.accessoryCircular])
    }
}

struct NextRaceWidget: Widget {
    private let kind = "next-race-widget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PlaceholderTimelineProvider()) { entry in
            NextRaceWidgetView(entry: entry)
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Next Race")
        .description("Shows the next race countdown on the Lock Screen.")
        .supportedFamilies([.accessoryCircular])
    }
}

struct SeasonOverviewWidget: Widget {
    private let kind = "combined-widget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SeasonOverviewTimelineProvider()) { entry in
            SeasonOverviewWidgetView(entry: entry)
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("F1 Overview")
        .description("Shows the current season progress on the Lock Screen.")
        .supportedFamilies([.accessoryRectangular])
    }
}

#Preview("Driver Result", as: .accessoryCircular) {
    DriverResultWidget()
} timeline: {
    DriverResultEntry(date: .now, result: .preview, selectedDriver: .hamilton)
}

#Preview("Next Race", as: .accessoryCircular) {
    NextRaceWidget()
} timeline: {
    PlaceholderEntry(date: .now)
}

#Preview("Combined", as: .accessoryRectangular) {
    SeasonOverviewWidget()
} timeline: {
    SeasonOverviewEntry(date: .now, overview: .preview)
}

private extension SeasonOverview {
    static let preview = SeasonOverview(
        season: "2026",
        totalRaces: 20,
        completedRaces: 8,
        completionPercentage: 40.6,
        featuredCountry: "Belgium",
        updatedAt: .now,
        isStale: false
    )
}

private extension DriverResultData {
    static let preview = DriverResultData(
        driver: DriverOption(
            id: "hamilton",
            code: "HAM",
            givenName: "Lewis",
            familyName: "Hamilton",
            permanentNumber: "44",
            constructorName: "Ferrari"
        ),
        raceName: "British Grand Prix",
        finishingPosition: 3,
        resultStatus: "Finished",
        seasonPoints: 147,
        constructorName: "Ferrari",
        updatedAt: .now,
        isStale: false
    )
}
