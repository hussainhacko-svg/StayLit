import SwiftUI

// Panel styling shared with the sibling apps (Tbaredge, WattBar): light cards and system glass buttons.
// The panel itself is the only glass surface, so cards use fills rather than glass on glass.
extension View {
    /// Light rounded card for content on the glass panel.
    func panelCard() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    /// Liquid Glass button on macOS 26+, bordered button before that.
    @ViewBuilder
    func panelGlassButton() -> some View {
        if #available(macOS 26.0, *) {
            buttonStyle(.glass)
        } else {
            buttonStyle(.bordered)
        }
    }
}
