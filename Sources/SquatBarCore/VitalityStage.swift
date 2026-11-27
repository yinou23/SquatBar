import Foundation

public enum VitalityStage: String, Codable, Equatable, Sendable, CaseIterable {
    case energetic  // > 50%
    case worried    // (40%, 50%]
    case squatTime  // (20%, 40%]
    case critical   // (0%, 20%]
    case dead       // == 0%

    public static func from(vitality: Double) -> VitalityStage {
        let rounded = (vitality * 100.0).rounded() / 100.0
        if rounded <= 0.0 {
            return .dead
        } else if rounded <= 20.0 {
            return .critical
        } else if rounded <= 40.0 {
            return .squatTime
        } else if rounded <= 50.0 {
            return .worried
        } else {
            return .energetic
        }
    }
}
