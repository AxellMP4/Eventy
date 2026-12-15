import ActivityKit
import Foundation

struct DoorAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let entered: Int
        let expected: Int
        let updated: Date
    }
    let eventID: UUID
}
