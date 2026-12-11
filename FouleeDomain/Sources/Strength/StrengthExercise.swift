import Foundation

/// The muscles an exercise works (#878), to find it by them on the wrist and
/// to tell the week's work in the Bilan (#885).
nonisolated public enum StrengthMuscleGroup: String, Codable, CaseIterable, Sendable {
    case chest
    case back
    case shoulders
    case arms
    case legs
    case glutes
    case core
    case fullBody

    /// « Pectoraux », « Dos »…
    public var label: String {
        switch self {
        case .chest: kitText("Pectoraux")
        case .back: kitText("Dos")
        case .shoulders: kitText("Épaules")
        case .arms: kitText("Bras")
        case .legs: kitText("Jambes")
        case .glutes: kitText("Fessiers")
        case .core: kitText("Abdos et gainage")
        case .fullBody: kitText("Corps entier")
        }
    }
}

/// What an exercise is done with (#878): it decides how the load is entered
/// on the wrist (#877).
nonisolated public enum StrengthEquipment: String, Codable, Sendable {
    case barbell
    case dumbbell
    case kettlebell
    case machine
    case cable
    case bodyweight
    case other
}

/// An exercise of the catalogue or one the person created (#878).
nonisolated public struct StrengthExercise: Identifiable, Equatable, Sendable {
    public let id: StrengthExerciseID
    /// The muscles worked, the main one first.
    public let muscles: [StrengthMuscleGroup]
    public let equipment: StrengthEquipment
    private let catalogName: LocalizedStringResource?
    private let customName: String?

    /// « Développé couché », or the name the person gave.
    public var name: String {
        customName ?? catalogName.map { kitText($0) } ?? id.rawValue
    }

    public var isCustom: Bool {
        customName != nil
    }

    init(id: StrengthExerciseID, name: LocalizedStringResource, muscles: [StrengthMuscleGroup], equipment: StrengthEquipment) {
        self.id = id
        self.muscles = muscles
        self.equipment = equipment
        catalogName = name
        customName = nil
    }

    init(custom: CustomStrengthExercise) {
        id = custom.id
        muscles = custom.muscles
        equipment = custom.equipment
        catalogName = nil
        customName = custom.name
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id && lhs.name == rhs.name
    }
}

/// An exercise the person created, as it is stored (#878).
nonisolated public struct CustomStrengthExercise: Codable, Equatable, Sendable {
    public var id: StrengthExerciseID
    public var name: String
    public var muscles: [StrengthMuscleGroup]
    public var equipment: StrengthEquipment
}

/// The exercises Foulée knows (#878), named in French and English.
///
/// **The identifiers are stored and sent between devices: never change one.**
/// A name may change; a removed exercise must keep its identifier out of reuse.
nonisolated public enum StrengthCatalog {
    public static let all: [StrengthExercise] = [
        entry("bench-press", "Développé couché", [.chest, .arms], .barbell),
        entry("incline-bench-press", "Développé incliné", [.chest, .shoulders], .barbell),
        entry("dumbbell-bench-press", "Développé couché haltères", [.chest, .arms], .dumbbell),
        entry("dumbbell-fly", "Écarté haltères", [.chest], .dumbbell),
        entry("cable-crossover", "Écarté à la poulie", [.chest], .cable),
        entry("chest-press-machine", "Presse pectoraux", [.chest, .arms], .machine),
        entry("pec-deck", "Butterfly", [.chest], .machine),
        entry("push-up", "Pompes", [.chest, .arms], .bodyweight),
        entry("dips", "Dips", [.chest, .arms], .bodyweight),
        entry("pull-up", "Tractions", [.back, .arms], .bodyweight),
        entry("lat-pulldown", "Tirage vertical", [.back, .arms], .cable),
        entry("seated-cable-row", "Tirage horizontal", [.back, .arms], .cable),
        entry("barbell-row", "Rowing barre", [.back, .arms], .barbell),
        entry("dumbbell-row", "Rowing haltère", [.back, .arms], .dumbbell),
        entry("deadlift", "Soulevé de terre", [.back, .legs, .glutes], .barbell),
        entry("romanian-deadlift", "Soulevé de terre jambes tendues", [.legs, .glutes, .back], .barbell),
        entry("back-extension", "Extensions lombaires", [.back, .glutes], .bodyweight),
        entry("shoulder-press", "Développé militaire", [.shoulders, .arms], .barbell),
        entry("dumbbell-shoulder-press", "Développé épaules haltères", [.shoulders, .arms], .dumbbell),
        entry("lateral-raise", "Élévations latérales", [.shoulders], .dumbbell),
        entry("front-raise", "Élévations frontales", [.shoulders], .dumbbell),
        entry("rear-delt-fly", "Oiseau", [.shoulders, .back], .dumbbell),
        entry("face-pull", "Face pull", [.shoulders, .back], .cable),
        entry("upright-row", "Tirage menton", [.shoulders], .barbell),
        entry("shrug", "Haussements d'épaules", [.shoulders, .back], .dumbbell),
        entry("barbell-curl", "Curl barre", [.arms], .barbell),
        entry("dumbbell-curl", "Curl haltères", [.arms], .dumbbell),
        entry("hammer-curl", "Curl marteau", [.arms], .dumbbell),
        entry("cable-curl", "Curl à la poulie", [.arms], .cable),
        entry("triceps-pushdown", "Extension triceps à la poulie", [.arms], .cable),
        entry("skull-crusher", "Barre au front", [.arms], .barbell),
        entry("overhead-triceps-extension", "Extension triceps haltère", [.arms], .dumbbell),
        entry("squat", "Squat", [.legs, .glutes], .barbell),
        entry("smith-machine-squat", "Squat à la barre guidée", [.legs, .glutes], .machine),
        entry("hack-squat", "Machine à squat", [.legs, .glutes], .machine),
        entry("front-squat", "Squat avant", [.legs, .glutes], .barbell),
        entry("goblet-squat", "Squat goblet", [.legs, .glutes], .kettlebell),
        entry("leg-press", "Presse à cuisses", [.legs, .glutes], .machine),
        entry("lunge", "Fentes", [.legs, .glutes], .dumbbell),
        entry("bulgarian-split-squat", "Squat bulgare", [.legs, .glutes], .dumbbell),
        entry("leg-extension", "Leg extension", [.legs], .machine),
        entry("leg-curl", "Leg curl", [.legs], .machine),
        entry("lying-leg-curl", "Leg curl allongé", [.legs], .machine),
        entry("seated-leg-curl", "Leg curl assis", [.legs], .machine),
        entry("calf-raise", "Mollets debout", [.legs], .machine),
        entry("hip-thrust", "Hip thrust", [.glutes, .legs], .barbell),
        entry("glute-bridge", "Pont fessier", [.glutes], .bodyweight),
        entry("hip-abduction", "Abducteurs", [.glutes], .machine),
        entry("hip-adduction", "Adducteurs", [.legs], .machine),
        entry("step-up", "Montées sur banc", [.legs, .glutes], .dumbbell),
        entry("plank", "Gainage", [.core], .bodyweight),
        entry("side-plank", "Gainage latéral", [.core], .bodyweight),
        entry("crunch", "Crunch", [.core], .bodyweight),
        entry("leg-raise", "Relevés de jambes", [.core], .bodyweight),
        entry("russian-twist", "Rotations russes", [.core], .bodyweight),
        entry("cable-crunch", "Crunch à la poulie", [.core], .cable),
        entry("ab-wheel", "Roulette abdominale", [.core], .bodyweight),
        entry("kettlebell-swing", "Kettlebell swing", [.fullBody, .glutes], .kettlebell),
        entry("burpee", "Burpees", [.fullBody], .bodyweight),
        entry("clean", "Épaulé", [.fullBody], .barbell),
        entry("thruster", "Thruster", [.fullBody, .legs, .shoulders], .barbell),
        entry("farmer-walk", "Marche du fermier", [.fullBody, .arms], .dumbbell),
        entry("mountain-climber", "Mountain climbers", [.core, .fullBody], .bodyweight),
        entry("box-jump", "Sauts sur box", [.legs, .fullBody], .bodyweight),
        entry("wall-ball", "Wall ball", [.fullBody, .legs], .other),
    ]

    private static let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    /// The catalogue's exercise of that identifier; `nil` for a custom one.
    public static func exercise(_ id: StrengthExerciseID) -> StrengthExercise? {
        byID[id]
    }

    private static func entry(
        _ id: String,
        _ name: LocalizedStringResource,
        _ muscles: [StrengthMuscleGroup],
        _ equipment: StrengthEquipment
    ) -> StrengthExercise {
        StrengthExercise(id: StrengthExerciseID(rawValue: id), name: name, muscles: muscles, equipment: equipment)
    }
}
