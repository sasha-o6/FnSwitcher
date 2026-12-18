import AppKit

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let controller = AppController() // NSApplication.delegate is weak; this keeps it alive during run()
    app.delegate = controller
    app.setActivationPolicy(.accessory) // no Dock icon even when run outside the .app bundle
    withExtendedLifetime(controller) { app.run() }
}
