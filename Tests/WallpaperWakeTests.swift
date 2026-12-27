import AVFoundation
import QuartzCore

@main
struct WallpaperWakeTests {
    static func main() {
        let display = CGMainDisplayID()
        let expected = WallpaperGeometry.current(display: display)!
        let state = WallpaperState.shared
        let handler = WallpaperXPCHandler()
        let wake = "com.apple.wallpaper.hostDidWake"
        precondition(WallpaperGeometry.isHostWake(wake as NSString))
        precondition(WallpaperGeometry.isHostWake(Notification.Name(wake)))
        precondition(!WallpaperGeometry.isHostWake("com.apple.wallpaper.hostDidSleep"))
        precondition(WallpaperGeometry.current(display: 0) == nil)

        func install(preview: Bool) -> ActiveWallpaper {
            let key = DisplayKey(displayID: display, surfaceUUID: UUID())
            let context = CAContext.remoteContext() as! CAContext
            let root = CALayer()
            root.addSublayer(AVSampleBufferDisplayLayer())
            root.addSublayer(CALayer())
            expected.publish(content: root, to: context)
            let slot = ActiveWallpaper(caContext: context, contextId: context.contextId,
                rootLayer: root, renderer: nil, displayID: display, videoID: nil,
                isPreview: preview, destSize: expected.size, scaleFactor: expected.scale)
            state.installContext(slot, for: key)
            // Simulate a compositor offset while the cached destination stays unchanged.
            root.position = CGPoint(x: expected.size.width / 2, y: expected.size.height / 2)
            root.sublayers!.first!.contentsScale = 1
            let viewport = CGRect(origin: .zero, size: expected.size)
            precondition(root.frame.intersection(viewport).size == CGSize(width: expected.size.width / 2, height: expected.size.height / 2))
            return slot
        }

        let desktop = install(preview: false)
        let preview = install(preview: true)
        let context = desktop.caContext as! CAContext
        let original = context.layer!
        let video = desktop.rootLayer.sublayers!.first!
        for _ in 0..<2 {
            handler.handleNotification(withNamed: wake) { error in precondition(error == nil) }
        }
        let settled = DispatchSemaphore(value: 0)
        Lifecycle.queue.sync {}
        Lifecycle.queue.asyncAfter(deadline: .now() + 0.6) { settled.signal() }
        precondition(settled.wait(timeout: .now() + 3) == .success)
        precondition(context.contextId == desktop.contextId && context.layer !== original)
        precondition(preview.rootLayer.position != .zero)
        precondition(desktop.rootLayer.sublayers!.first === video)
        for layer in [context.layer!, desktop.rootLayer] + desktop.rootLayer.sublayers! {
            precondition(layer.frame == CGRect(origin: .zero, size: expected.size))
            precondition(layer.contentsScale == expected.scale)
        }
        for _ in 0..<10 {
            expected.publish(content: desktop.rootLayer, to: context)
            precondition(context.layer.sublayers?.count == 1)
            precondition(desktop.rootLayer.superlayer === context.layer)
        }
        print("PASS: host wake, stale geometry, preview isolation and repeated rehosting", expected)
    }
}
