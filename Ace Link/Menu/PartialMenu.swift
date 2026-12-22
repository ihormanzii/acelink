import AppKit

@MainActor
class PartialMenu {
    let items: [NSMenuItem]

    init(_ items: NSMenuItem...) {
        self.items = items
    }

    func update(canPlay _: Bool) {}
}
