import Foundation

/// What a foot pod measures (#1223), read from the two standard Bluetooth
/// messages it may send: « Running Speed and Cadence » (0x2A53), and the
/// power (0x2A63) of the pods that state one.
///
/// Bytes from a device Foulée does not control: a message cut short, or a
/// value no runner can reach, reads as nothing.
nonisolated public struct RunningSensorReading: Equatable, Sendable {
    public private(set) var metersPerSecond: Double?
    public private(set) var stepsPerSecond: Double?
    public private(set) var watts: Int?
    private var movementDate: Date?
    private var powerDate: Date?

    public init() {}

    /// How old a figure may be and still be shown: a pod speaks every second.
    public static let maximumAge: TimeInterval = 10

    /// Faster than any runner.
    private static let maximumSpeed = 12.0
    private static let maximumWatts = 2_000

    /// Takes a « Running Speed and Cadence » message: flags, the speed in
    /// 1/256 m/s on two bytes, the cadence on one. `false` when it is refused.
    @discardableResult
    public mutating func take(movement message: Data, at date: Date) -> Bool {
        let bytes = [UInt8](message.prefix(4))
        guard bytes.count == 4 else { return false }
        let speed = Double(UInt16(bytes[1]) | UInt16(bytes[2]) << 8) / 256
        guard speed <= Self.maximumSpeed else { return false }
        metersPerSecond = speed
        stepsPerSecond = Self.steps(countedPerMinute: Double(bytes[3]), at: speed) / 60
        movementDate = date
        return true
    }

    /// Takes a power message: flags on two bytes, the watts, signed, on two.
    /// `false` when it is refused.
    @discardableResult
    public mutating func take(power message: Data, at date: Date) -> Bool {
        let bytes = [UInt8](message.prefix(4))
        guard bytes.count == 4 else { return false }
        let power = Int(Int16(bitPattern: UInt16(bytes[2]) | UInt16(bytes[3]) << 8))
        guard (0...Self.maximumWatts).contains(power) else { return false }
        watts = power
        powerDate = date
        return true
    }

    /// The figures still fresh at `now`: each goes with its own message.
    public func fresh(at now: Date) -> RunningSensorReading {
        var reading = self
        if !Self.isFresh(movementDate, at: now) { (reading.metersPerSecond, reading.stepsPerSecond) = (nil, nil) }
        if !Self.isFresh(powerDate, at: now) { reading.watts = nil }
        return reading
    }

    /// Seconds per kilometre; `nil` while standing still.
    public var pace: TimeInterval? {
        metersPerSecond.flatMap { $0 > 0 ? 1_000 / $0 : nil }
    }

    /// The steps of both feet. Pods differ: most count one foot, some both,
    /// and the message does not say which. The step length tells: one that no
    /// one takes at this speed, a metre and a half while walking, is two
    /// steps.
    private static func steps(countedPerMinute count: Double, at speed: Double) -> Double {
        guard count > 0 else { return 0 }
        let longestStep = 0.55 + 0.35 * speed
        return speed * 60 / count > longestStep ? count * 2 : count
    }

    private static func isFresh(_ date: Date?, at now: Date) -> Bool {
        date.map { now.timeIntervalSince($0) <= maximumAge } ?? false
    }
}
