import Foundation

enum AppRoute: Hashable {
    case preparation
    case capture(sessionID: String)
    case review(sessionID: String)
    case sessions
}
