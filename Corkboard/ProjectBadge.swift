import SwiftUI
import AppKit

/// The look of a project badge: a small coloured circle with the project's initial.
struct ProjectBadgeFace: View {
    let project: Project
    var size: CGFloat = 15

    var body: some View {
        Text(project.initial)
            .font(.system(size: size * 0.58, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Circle().fill(project.color.color))
    }
}

/// A badge on a card. Hovering shows the project's name immediately;
/// clicking offers to filter the board to that project (or to stop filtering).
struct ProjectBadge: View {
    @Environment(BoardStore.self) private var store
    let project: Project
    @ViewState private var isHovered = false

    var body: some View {
        ProjectBadgeFace(project: project)
            .scaleEffect(isHovered ? 1.15 : 1)
            .overlay(alignment: .trailing) {
                if isHovered {
                    Text(project.name)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill(Color.white)
                                .shadow(color: .black.opacity(0.2), radius: 2, y: 1)
                        )
                        .offset(x: -22)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
            }
            .zIndex(isHovered ? 1 : 0)
            .contentShape(Circle())
            .onHover { isHovered = $0 }
            .animation(.easeOut(duration: 0.1), value: isHovered)
            .onTapGesture { showMenu() }
            .accessibilityLabel(project.name)
            .accessibilityAddTraits(.isButton)
    }

    /// A small native menu at the mouse pointer.
    private func showMenu() {
        let menu = NSMenu()
        let isThisFilter = store.filterProjectID == project.id
        if !isThisFilter {
            menu.addItem(ClosureMenuItem("Filter for \u{201C}\(project.name)\u{201D}") { [store, project] in
                withAnimation(.snappy) { store.setFilter(project.id) }
            })
        }
        if store.filterProjectID != nil {
            menu.addItem(ClosureMenuItem("Turn off filtering") { [store] in
                withAnimation(.snappy) { store.setFilter(nil) }
            })
        }
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }
}

/// An NSMenuItem that runs a closure when chosen.
final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(_ title: String, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    @objc private func fire() { handler() }
}
