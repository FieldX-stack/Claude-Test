import SwiftUI

/// Mood is worked out automatically from each photo's colours when it is imported.
enum Mood: String, Codable, CaseIterable, Identifiable {
    case cozy, moody, bright, intense

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    var symbol: String {
        switch self {
        case .cozy: "sofa"
        case .moody: "moon.stars"
        case .bright: "sun.max"
        case .intense: "bolt"
        }
    }

    var tint: Color {
        switch self {
        case .cozy: Color(red: 0.98, green: 0.62, blue: 0.36)
        case .moody: Color(red: 0.48, green: 0.42, blue: 0.92)
        case .bright: Color(red: 1.0, green: 0.86, blue: 0.42)
        case .intense: Color(red: 1.0, green: 0.32, blue: 0.42)
        }
    }
}

struct PhotoItem: Identifiable, Codable, Hashable {
    let id: UUID
    let fileName: String
    let thumbName: String
    let dateTaken: Date?
    let dateAdded: Date
    let mood: Mood
    let pixelWidth: Int
    let pixelHeight: Int
    /// width / height, after EXIF orientation is applied
    let aspect: Double

    var sortDate: Date { dateTaken ?? dateAdded }

    var shortDate: String {
        sortDate.formatted(.dateTime.month(.abbreviated).day().year())
    }
}

/// A random set offered by the mood menu, before the user plays it.
struct SetProposal: Equatable {
    var mood: Mood?
    var items: [PhotoItem]
}

/// A set of photos being viewed in the spin view.
struct SpinSet: Identifiable {
    let id = UUID()
    let items: [PhotoItem]
}
