import QuartzCore

struct WallpaperGeometry: Equatable {
    let size: CGSize
    let scale: CGFloat

    static func current(display: CGDirectDisplayID) -> Self? {
        guard display != 0, CGDisplayIsActive(display) != 0,
              let mode = CGDisplayCopyDisplayMode(display),
              mode.width > 0, mode.height > 0, mode.pixelWidth > 0 else { return nil }
        // Bounds are in desktop points, including rotation. Never apply the
        // global desktop origin to a display-local remote context.
        let size = CGDisplayBounds(display).size
        guard size.width > 0, size.height > 0 else { return nil }
        return Self(size: size, scale: CGFloat(mode.pixelWidth) / CGFloat(mode.width))
    }

    func pin(_ layer: CALayer) {
        layer.anchorPoint = .zero
        layer.position = .zero
        layer.bounds = CGRect(origin: .zero, size: size)
        layer.contentsScale = scale
    }

    // A wake can replace the host window without a new acquire. Publish a
    // fresh outer layer even at identical dimensions, retaining the context ID,
    // video layer and playback clock. Never stack wrappers across wakes.
    func publish(content: CALayer, to context: CAContext) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let host = CALayer()
        pin(host)
        CATransaction.lock()
        pin(content)
        content.sublayers?.forEach(pin)
        host.addSublayer(content)
        context.layer = host
        CATransaction.unlock()
        CATransaction.commit()
        CATransaction.flush()
    }

    static func isHostWake(_ value: Any?) -> Bool {
        let name = (value as? Notification.Name)?.rawValue ?? (value as? String)
        return name == "com.apple.wallpaper.hostDidWake"
    }
}
