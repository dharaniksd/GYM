import SwiftUI

// MARK: - Weight Unit

enum WeightUnit: String, CaseIterable, Identifiable {
    case kg = "kg"
    case lb = "lb"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .kg: return "Kilograms (kg)"
        case .lb: return "Pounds (lb)"
        }
    }

    /// Convert a value from this unit to the target unit.
    func convert(_ value: Double, to target: WeightUnit) -> Double {
        if self == target { return value }
        switch (self, target) {
        case (.kg, .lb): return value * 2.20462
        case (.lb, .kg): return value / 2.20462
        default: return value
        }
    }
}

// MARK: - Distance Unit

enum DistanceUnit: String, CaseIterable, Identifiable {
    case km = "km"
    case miles = "miles"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .km: return "Kilometers (km)"
        case .miles: return "Miles (mi)"
        }
    }
}

// MARK: - App Theme

enum AppTheme: String, CaseIterable, Identifiable {
    case system = "system"
    case light = "light"
    case dark = "dark"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

// MARK: - User Settings

@Observable
final class UserSettings {
    static let shared = UserSettings()

    // MARK: Units

    var weightUnit: WeightUnit {
        get {
            WeightUnit(rawValue: UserDefaults.standard.string(forKey: "weightUnit") ?? "kg") ?? .kg
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: "weightUnit")
        }
    }

    var distanceUnit: DistanceUnit {
        get {
            DistanceUnit(rawValue: UserDefaults.standard.string(forKey: "distanceUnit") ?? "km") ?? .km
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: "distanceUnit")
        }
    }

    // MARK: Appearance

    var appTheme: AppTheme {
        get {
            AppTheme(rawValue: UserDefaults.standard.string(forKey: "appTheme") ?? "system") ?? .system
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: "appTheme")
        }
    }

    // MARK: Workout Defaults

    var restTimerDuration: Int {
        get {
            let val = UserDefaults.standard.integer(forKey: "restTimerDuration")
            return (val > 0) ? min(max(val, 10), 600) : 90
        }
        set {
            UserDefaults.standard.set(newValue, forKey: "restTimerDuration")
        }
    }

    var enableRestTimerSound: Bool {
        get {
            if UserDefaults.standard.object(forKey: "enableRestTimerSound") == nil { return true }
            return UserDefaults.standard.bool(forKey: "enableRestTimerSound")
        }
        set { UserDefaults.standard.set(newValue, forKey: "enableRestTimerSound") }
    }

    var enableHapticFeedback: Bool {
        get {
            if UserDefaults.standard.object(forKey: "enableHapticFeedback") == nil { return true }
            return UserDefaults.standard.bool(forKey: "enableHapticFeedback")
        }
        set { UserDefaults.standard.set(newValue, forKey: "enableHapticFeedback") }
    }

    var defaultWeightIncrement: Double {
        get {
            let val = UserDefaults.standard.double(forKey: "defaultWeightIncrement")
            return val > 0 ? val : 2.5
        }
        set { UserDefaults.standard.set(newValue, forKey: "defaultWeightIncrement") }
    }

    // MARK: Body

    var showBodyweightInStats: Bool {
        get {
            if UserDefaults.standard.object(forKey: "showBodyweightInStats") == nil { return true }
            return UserDefaults.standard.bool(forKey: "showBodyweightInStats")
        }
        set { UserDefaults.standard.set(newValue, forKey: "showBodyweightInStats") }
    }

    var userBodyweight: Double {
        get { UserDefaults.standard.double(forKey: "userBodyweight") }
        set { UserDefaults.standard.set(newValue, forKey: "userBodyweight") }
    }

    // MARK: Calendar

    var weekStartDay: Int {
        get {
            let val = UserDefaults.standard.integer(forKey: "weekStartDay")
            return val > 0 ? val : 2   // 1 = Sunday, 2 = Monday
        }
        set { UserDefaults.standard.set(newValue, forKey: "weekStartDay") }
    }

    // MARK: Reset

    static let allKeys: [String] = [
        "weightUnit", "distanceUnit", "appTheme",
        "restTimerDuration", "enableRestTimerSound",
        "enableHapticFeedback", "defaultWeightIncrement",
        "showBodyweightInStats", "userBodyweight", "weekStartDay"
    ]

    func resetAll() {
        Self.allKeys.forEach { UserDefaults.standard.removeObject(forKey: $0) }
    }
}
