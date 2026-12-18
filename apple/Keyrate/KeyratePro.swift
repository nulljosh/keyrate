import SwiftUI

extension ProPlan {
    static let app = ProPlan(
        name: "Keyrate Pro", base: "com.nulljosh.keyrate.pro", firstVersion: "2.6.0", firstBuild: "9",
        symbol: "scope",
        points: [("Drill: 25 words built from the keys you miss most", "scope"),
                 ("A heat map of every key you miss, across all your runs", "keyboard")],
        alwaysFree: "Every timed test, word count and quote, with your full result, stays free.",
        privacy: URL(string: "https://keyrate.jaybulb.com/privacy")!)
}
