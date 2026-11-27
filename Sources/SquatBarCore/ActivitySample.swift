import Foundation

public struct ActivitySample: Equatable, Sendable {
    public let secondsSinceInput: TimeInterval
    public let hasDisplayAssertion: Bool
    public let isAway: Bool

    public init(
        secondsSinceInput: TimeInterval,
        hasDisplayAssertion: Bool = false,
        isAway: Bool = false
    ) {
        self.secondsSinceInput = secondsSinceInput
        self.hasDisplayAssertion = hasDisplayAssertion
        self.isAway = isAway
    }
}

public enum ActivityState: String, Codable, Equatable, Sendable {
    case counting
    case countingVideo
    case paused
    case recovering
    case away

    public var isCounting: Bool {
        self == .counting || self == .countingVideo
    }

    public var displayLabel: String {
        switch self {
        case .counting:
            return "Counting"
        case .countingVideo:
            return "Counting (video)"
        case .paused:
            return "Paused"
        case .recovering:
            return "Recovering"
        case .away:
            return "Away"
        }
    }
}
