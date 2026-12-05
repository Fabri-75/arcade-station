import AppKit

// Punto di ingresso: niente storyboard, ciclo di vita AppKit classico (compatibile 10.15).
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
