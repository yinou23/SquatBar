import Foundation

public struct CheckInRecord: Codable, Equatable, Sendable {
    public let exercise: Exercise
    public let count: Int
    public let vitalityGain: Double
    public let at: Date

    public init(exercise: Exercise, count: Int, vitalityGain: Double, at: Date) {
        self.exercise = exercise
        self.count = count
        self.vitalityGain = vitalityGain
        self.at = at
    }
}

public struct DailyRecord: Codable, Equatable, Sendable {
    public var user: String
    public var date: String
    public var squatCount: Int
    public var sessionCount: Int
    public var activeSeconds: TimeInterval
    public var hitZero: Bool
    public var updatedAt: Date
    public var checkIns: [CheckInRecord]

    public init(
        user: String = "local",
        date: String,
        squatCount: Int = 0,
        sessionCount: Int = 0,
        activeSeconds: TimeInterval = 0,
        hitZero: Bool = false,
        updatedAt: Date = Date(),
        checkIns: [CheckInRecord] = []
    ) {
        self.user = user
        self.date = date
        self.squatCount = squatCount
        self.sessionCount = sessionCount
        self.activeSeconds = activeSeconds
        self.hitZero = hitZero
        self.updatedAt = updatedAt
        self.checkIns = checkIns
    }

    enum CodingKeys: String, CodingKey {
        case user, date, squatCount, sessionCount, activeSeconds, hitZero, updatedAt, checkIns
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.user = try container.decodeIfPresent(String.self, forKey: .user) ?? "local"
        self.date = try container.decode(String.self, forKey: .date)
        self.squatCount = try container.decodeIfPresent(Int.self, forKey: .squatCount) ?? 0
        self.sessionCount = try container.decodeIfPresent(Int.self, forKey: .sessionCount) ?? 0
        self.activeSeconds = try container.decodeIfPresent(TimeInterval.self, forKey: .activeSeconds) ?? 0
        self.hitZero = try container.decodeIfPresent(Bool.self, forKey: .hitZero) ?? false
        self.updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
        self.checkIns = try container.decodeIfPresent([CheckInRecord].self, forKey: .checkIns) ?? []
    }
}

public struct PersistedState: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var user: String
    public var vitality: Double
    public var vitalityUpdatedAt: Date
    public var lastDailyReminderDate: String?
    public var days: [String: DailyRecord]

    public init(
        schemaVersion: Int = PersistedState.currentSchemaVersion,
        user: String = "local",
        vitality: Double = 100.0,
        vitalityUpdatedAt: Date = Date(),
        lastDailyReminderDate: String? = nil,
        days: [String: DailyRecord] = [:]
    ) {
        self.schemaVersion = schemaVersion
        self.user = user
        self.vitality = vitality
        self.vitalityUpdatedAt = vitalityUpdatedAt
        self.lastDailyReminderDate = lastDailyReminderDate
        self.days = days
    }

    enum CodingKeys: String, CodingKey {
        case schemaVersion, user, vitality, vitalityUpdatedAt, lastDailyReminderDate, days
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? PersistedState.currentSchemaVersion
        self.user = try container.decodeIfPresent(String.self, forKey: .user) ?? "local"
        self.vitality = try container.decodeIfPresent(Double.self, forKey: .vitality) ?? 100.0
        self.vitalityUpdatedAt = try container.decodeIfPresent(Date.self, forKey: .vitalityUpdatedAt) ?? Date()
        self.lastDailyReminderDate = try container.decodeIfPresent(String.self, forKey: .lastDailyReminderDate)
        self.days = try container.decodeIfPresent([String: DailyRecord].self, forKey: .days) ?? [:]
    }
}
