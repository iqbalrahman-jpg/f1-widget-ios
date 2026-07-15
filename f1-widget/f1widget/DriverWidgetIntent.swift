import AppIntents
import WidgetKit

struct DriverEntity: AppEntity, Hashable {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "F1 Driver")
    static let defaultQuery = DriverEntityQuery()

    let id: String
    let code: String?
    let givenName: String
    let familyName: String
    let permanentNumber: String?

    var compactCode: String {
        if let code = code?.trimmingCharacters(in: .whitespacesAndNewlines),
           !code.isEmpty {
            return code.uppercased()
        }

        if let number = permanentNumber?.trimmingCharacters(in: .whitespacesAndNewlines),
           !number.isEmpty {
            return "#\(number)"
        }

        let surnameLetters = familyName.uppercased().filter(\.isLetter)
        return surnameLetters.isEmpty ? "F1" : String(surnameLetters.prefix(3))
    }

    var displayRepresentation: DisplayRepresentation {
        let detail = [code, permanentNumber.map { "#\($0)" }]
            .compactMap { $0 }
            .joined(separator: " · ")
        return DisplayRepresentation(
            title: "\(givenName) \(familyName)",
            subtitle: "\(detail)"
        )
    }

    init(option: DriverOption) {
        id = option.id
        code = option.code
        givenName = option.givenName
        familyName = option.familyName
        permanentNumber = option.permanentNumber
    }

    init(
        id: String,
        code: String?,
        givenName: String,
        familyName: String,
        permanentNumber: String?
    ) {
        self.id = id
        self.code = code
        self.givenName = givenName
        self.familyName = familyName
        self.permanentNumber = permanentNumber
    }

    static let hamilton = DriverEntity(
        id: "hamilton",
        code: "HAM",
        givenName: "Lewis",
        familyName: "Hamilton",
        permanentNumber: "44"
    )
}

struct DriverEntityQuery: EntityQuery {
    func entities(for identifiers: [DriverEntity.ID]) async throws -> [DriverEntity] {
        let identifierSet = Set(identifiers)
        return await DriverResultRepository.live.drivers()
            .filter { identifierSet.contains($0.id) }
            .map(DriverEntity.init(option:))
    }

    func suggestedEntities() async throws -> [DriverEntity] {
        await DriverResultRepository.live.drivers().map(DriverEntity.init(option:))
    }
}

struct DriverWidgetIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Select Driver"
    static let description = IntentDescription("Choose the driver shown in this widget.")

    @Parameter(title: "Driver")
    var driver: DriverEntity?

    init() {}

    init(driver: DriverEntity?) {
        self.driver = driver
    }
}
