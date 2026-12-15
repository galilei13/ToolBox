import SwiftUI

enum ToolBoxTheme {
    static let background = Color(red: 0.13, green: 0.12, blue: 0.10)
    static let surface = Color(red: 0.21, green: 0.20, blue: 0.16)
    static let accent = Color(red: 1.00, green: 0.54, blue: 0.31)
    static let secondaryText = Color.white.opacity(0.7)
}

struct ToolBoxButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    var width: CGFloat? = nil
    var accented = true

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10)
        let tint = accented ? ToolBoxTheme.accent : .white
        configuration.label
            .padding(.horizontal, width == nil ? 10 : 0)
            .foregroundStyle(accented ? tint : tint.opacity(0.9))
            .frame(width: width, height: 29)
            .background(tint.opacity(configuration.isPressed ? 0.42 : (accented ? 0.23 : 0.05)), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(accented ? 0.9 : 0.16), lineWidth: 0.8))
            .contentShape(shape)
            .opacity(isEnabled ? 1 : 0.45)
    }
}
