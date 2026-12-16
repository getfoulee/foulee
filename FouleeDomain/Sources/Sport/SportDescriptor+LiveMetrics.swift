import Foundation

nonisolated public extension SportDescriptor {
    /// The figures a live screen shows for this sport, in the order they are
    /// drawn (#732): steps for a sport the pedometer counts, distance for one
    /// that measures it, and the calories every sport burns. A sport without a
    /// distance shows no « 0,00 km ».
    var liveMetrics: [MetricID] {
        var metrics: [MetricID] = []
        if capabilities.contains(.steps) { metrics.append(.steps) }
        if capabilities.contains(.distance) { metrics.append(.distance) }
        metrics.append(.calories)
        return metrics
    }

    /// Whether a live screen shows the climb and the descent: only for a sport
    /// the altimeter follows.
    var showsElevation: Bool { capabilities.contains(.elevation) }

    /// The main figure of a live screen: the climb for a sport told by it
    /// (#744), the calories for one without steps (#745), the steps otherwise.
    var liveLead: MetricLead {
        // A ride is told by its speed (#750).
        if speedDisplay == .speed { return .speed }
        if showsElevation, benchmarks.leadingRecord == .climb { return .climb }
        return capabilities.contains(.steps) ? .steps : .calories
    }

    /// The figure on the left of the iPhone's live block, beside the
    /// kilometres (#1211, #1230): the pace on foot, the climb for a hike or a
    /// trail, the speed on a bike, and the estimated calories in a gym, which
    /// has no kilometres either.
    var liveBlockLead: LiveBlockLead {
        switch liveLead {
        case .speed: .speed
        case .climb: .climb
        case .steps where measuresDistance: .pace
        case .steps, .calories: .calories
        }
    }

    /// How a finished session's speed is written (#904): a swim's per 100 m,
    /// in the pool too, where the live screen counts lengths instead.
    var summarySpeedDisplay: SpeedDisplay {
        family == .swimming ? .per100m : speedDisplay
    }

    /// Whether a session of this sport is an outing, « sortie », or a
    /// session, « séance » (#1023, #906): outdoors or not. A gym or a pool
    /// never says « sortie ».
    var isOuting: Bool { location == .outdoor }

    /// Whether a live screen draws a route, and so asks for the GPS.
    var tracksRoute: Bool { capabilities.contains(.route) }

    /// Whether a session listens to CoreMotion's activity and pedometer
    /// (#1043): to follow a change between walking and running, or to show
    /// the cadence of the steps. A gym, yoga, pool or rowing session does
    /// not, and leaves both closed.
    var readsMotion: Bool { followsGaitChanges || capabilities.contains(.steps) }

    /// Whether a session reads the barometer (#1043): for a route, a climb
    /// or the runs down a slope.
    var readsAltitude: Bool { !capabilities.isDisjoint(with: [.route, .elevation, .runs]) }

    /// Whether a live screen shows a distance: with a route, or on a
    /// treadmill without one (#746).
    var measuresDistance: Bool { capabilities.contains(.distance) }

    /// Whether a session of this sport is counted in a pool, whose length is
    /// asked before it starts (#751): a swim indoors.
    var countsPoolLengths: Bool { family == .swimming && location == .indoor }

    /// Whether the watch pauses a session of this sport at a stop and resumes
    /// it on the move (#843).
    var pausesAtStops: Bool { capabilities.contains(.autoPause) }

    /// Whether the phone sums the distance along the route rather than taking
    /// the pedometer's (#750): a ride has a distance and no steps.
    var measuresDistanceAlongRoute: Bool { tracksRoute && measuresDistance && !capabilities.contains(.steps) }
}

/// What a live screen shows first.
nonisolated public enum MetricLead: Equatable, Sendable {
    case steps
    case climb
    case calories
    /// A ride's speed (#750).
    case speed
}

/// The left figure of the iPhone's live block (#1230).
nonisolated public enum LiveBlockLead: Sendable {
    case pace, climb, speed, calories
}
