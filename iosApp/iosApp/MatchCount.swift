import Foundation

/// "1 match played", "3 matches played": a bare "3 matches" reads like search results.
func matchesPlayed(_ count: Int32) -> String {
    String(AttributedString(localized: "^[\(Int(count)) match](inflect: true) played").characters)
}
