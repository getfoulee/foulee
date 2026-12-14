import Foundation

/// The instant the store tests run at (#1075): local noon on a plain
/// Wednesday, far from midnight and from a change of hour, so « today » and
/// « yesterday » mean the same days in the fixture and in the store, whenever
/// the suite runs.
let referenceNoon: Date = {
    var components = DateComponents(year: 2026, month: 3, day: 18, hour: 12)
    components.calendar = .current
    return components.date ?? Date(timeIntervalSince1970: 1_773_835_200)
}()
