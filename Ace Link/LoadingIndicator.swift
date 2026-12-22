import AppKit

final class LoadingIndicator: NSProgressIndicator {
    // Let the status button handle clicks even while Docker is starting.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func attach(to button: NSButton) {
        style = .spinning
        controlSize = .small
        isIndeterminate = true
        isDisplayedWhenStopped = false
        translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(self)
        NSLayoutConstraint.activate([
            centerXAnchor.constraint(equalTo: button.centerXAnchor),
            centerYAnchor.constraint(equalTo: button.centerYAnchor)
        ])
    }
}
