import HealthKit

nonisolated public extension HKDevice {
    /// The device as Santé names it, for « Mesurée par … » (#1219): its name
    /// (« Apple Watch », « COROS HRM »), else its maker and model, else `nil`.
    var displayName: String? {
        if let name, !name.trimmingCharacters(in: .whitespaces).isEmpty { return name }
        let parts = [manufacturer, model].compactMap { $0?.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }

    /// Whether an Apple Watch took the measure, whatever its owner named it.
    var isAppleWatch: Bool { model == "Watch" }
}
