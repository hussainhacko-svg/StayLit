import AppKit

@MainActor
enum GlassContainerView {
    static func make(wrapping contentView: NSView, cornerRadius: CGFloat = 22) -> NSView {
        if #available(macOS 26.0, *) {
            let glassView = NSGlassEffectView()
            glassView.style = .regular
            glassView.cornerRadius = cornerRadius
            // NSGlassEffectView guarantees glass embedding only for its contentView property.
            glassView.contentView = contentView
            return glassView
        } else {
            let visualEffectView = NSVisualEffectView()
            visualEffectView.material = .hudWindow
            visualEffectView.blendingMode = .behindWindow
            visualEffectView.state = .active
            // Layer corner radius does not reliably clip behind-window blur; maskImage does.
            visualEffectView.maskImage = roundedMask(cornerRadius: cornerRadius)

            contentView.translatesAutoresizingMaskIntoConstraints = false
            visualEffectView.addSubview(contentView)
            NSLayoutConstraint.activate([
                contentView.leadingAnchor.constraint(equalTo: visualEffectView.leadingAnchor),
                contentView.trailingAnchor.constraint(equalTo: visualEffectView.trailingAnchor),
                contentView.topAnchor.constraint(equalTo: visualEffectView.topAnchor),
                contentView.bottomAnchor.constraint(equalTo: visualEffectView.bottomAnchor)
            ])
            return visualEffectView
        }
    }

    /// Stretchable rounded-rectangle mask that keeps its corners at any panel size.
    private static func roundedMask(cornerRadius: CGFloat) -> NSImage {
        let side = cornerRadius * 2 + 1
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(
            top: cornerRadius, left: cornerRadius, bottom: cornerRadius, right: cornerRadius
        )
        image.resizingMode = .stretch
        return image
    }
}
