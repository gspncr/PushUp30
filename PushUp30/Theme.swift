import SwiftUI

enum Theme {
    static let bg = LinearGradient(colors: [
        Color(.systemBackground),
        Color(.secondarySystemBackground)
    ], startPoint: .top, endPoint: .bottom)

    static let ringGradient = AngularGradient(
        gradient: Gradient(colors: [.blue, .mint, .teal, .cyan, .blue]),
        center: .center
    )
}
