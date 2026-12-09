import SwiftUI
import UniformTypeIdentifiers

/// Handles a card being dropped on a column or on another card.
/// Proposing a *move* (rather than a copy) is what stops macOS from showing the
/// green "+" badge on the cursor while dragging.
struct CardDropDelegate: DropDelegate {
    let store: BoardStore
    let status: CardStatus
    /// The card being dropped onto, if any (nil means the bottom of the column).
    let target: UUID?
    @Binding var isTargeted: Bool

    func validateDrop(info: DropInfo) -> Bool {
        info.hasItemsConforming(to: [.plainText])
    }

    func dropEntered(info: DropInfo) { isTargeted = true }
    func dropExited(info: DropInfo) { isTargeted = false }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        isTargeted = false
        guard let provider = info.itemProviders(for: [.plainText]).first else { return false }
        let store = store, status = status, target = target
        provider.loadObject(ofClass: NSString.self) { object, _ in
            guard let text = object as? NSString,
                  let id = UUID(uuidString: text as String),
                  id != target else { return }
            DispatchQueue.main.async {
                withAnimation(.snappy) { store.move(id, to: status, near: target) }
            }
        }
        return true
    }
}

extension View {
    /// Makes a card draggable (carrying its id as plain text).
    func draggableCard(_ id: UUID) -> some View {
        onDrag { NSItemProvider(object: id.uuidString as NSString) }
    }
}
