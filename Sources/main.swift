import AppKit

let app = NSApplication.shared
let delegate = AppController()
app.setActivationPolicy(.accessory)
app.delegate = delegate
app.run()
