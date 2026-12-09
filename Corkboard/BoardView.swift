import SwiftUI
import UniformTypeIdentifiers

/// Layout constants shared by the board and the confetti origin.
private enum BoardLayout {
    static let sidePadding: CGFloat = 16
    static let columnSpacing: CGFloat = 12
    static let topPadding: CGFloat = 34      // room for the window's traffic-light buttons
    static let bottomPadding: CGFloat = 16
}

struct BoardView: View {
    @Environment(BoardStore.self) private var store
    @Environment(\.undoManager) private var undoManager

    var body: some View {
        @Bindable var store = store

        ZStack {
            CorkBackground()

            HStack(alignment: .top, spacing: BoardLayout.columnSpacing) {
                ForEach(CardStatus.allCases) { status in
                    ColumnView(status: status)
                }
            }
            .padding(.horizontal, BoardLayout.sidePadding)
            .padding(.top, BoardLayout.topPadding)
            .padding(.bottom, BoardLayout.bottomPadding)
        }
        .overlay(alignment: .top) { filterLabel }
        .overlay { confetti }
        .ignoresSafeArea()
        .sheet(item: $store.editor) { target in
            CardEditor(target: target)
                .environment(store)
        }
        .onAppear { store.undoManager = undoManager }
        .onChange(of: undoManager) { _, newValue in store.undoManager = newValue }
    }

    /// Shown in the strip above the columns while the board is filtered to a project.
    @ViewBuilder private var filterLabel: some View {
        if let project = store.filterProject {
            HStack(spacing: 6) {
                Image(systemName: "line.3.horizontal.decrease")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.headerInk.opacity(0.7))
                ProjectBadgeFace(project: project, size: 14)
                Text(project.name)
                    .font(store.font(12, scaled: false))
                    .foregroundStyle(Theme.ink)
                Button {
                    withAnimation(.snappy) { store.setFilter(nil) }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.headerInk.opacity(0.5))
                }
                .buttonStyle(.plain)
                .help("Turn off filtering")
            }
            .padding(.leading, 8)
            .padding(.trailing, 5)
            .padding(.vertical, 3)
            .background(Capsule().fill(Color.white.opacity(0.85)))
            .padding(.top, 6)
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    /// Confetti bursting out of the Finished column.
    @ViewBuilder private var confetti: some View {
        if let start = store.confettiStart {
            GeometryReader { geo in
                let columns = CGFloat(CardStatus.allCases.count)
                let index = CGFloat(CardStatus.allCases.firstIndex(of: .finished) ?? 3)
                let columnWidth = (geo.size.width - 2 * BoardLayout.sidePadding
                                   - (columns - 1) * BoardLayout.columnSpacing) / columns
                let x = BoardLayout.sidePadding + index * (columnWidth + BoardLayout.columnSpacing) + columnWidth / 2
                ConfettiView(start: start, origin: CGPoint(x: x, y: geo.size.height * 0.45))
            }
            .allowsHitTesting(false)
        }
    }
}

struct ColumnView: View {
    @Environment(BoardStore.self) private var store
    let status: CardStatus
    @ViewState private var isTargeted = false

    var body: some View {
        let cards = store.cards(in: status)

        VStack(spacing: 6) {
            header(count: cards.count)

            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(cards) { card in
                        CardView(card: card)
                    }
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 6)
            }
            .scrollIndicators(.never)
            .overlay {
                if cards.isEmpty {
                    Image(systemName: status.symbol(store.symbolStyle))
                        .font(.system(size: 40, weight: .light))
                        .foregroundStyle(Theme.headerInk.opacity(0.10))
                        .allowsHitTesting(false)
                }
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(isTargeted ? status.color.opacity(0.20) : Color.black.opacity(0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Color.white.opacity(isTargeted ? 0.55 : 0.12), lineWidth: isTargeted ? 2 : 1)
        )
        .contentShape(Rectangle())
        // Double-click empty space to add a task to this column.
        .onTapGesture(count: 2) { store.editor = .new(status) }
        // Dropping on empty space in a column puts the card at the bottom.
        .onDrop(of: [.plainText], delegate: CardDropDelegate(
            store: store, status: status, target: nil, isTargeted: $isTargeted
        ))
        .animation(.easeOut(duration: 0.15), value: isTargeted)
    }

    /// The column's symbol, centred, with a small task count in the top-right corner.
    private func header(count: Int) -> some View {
        ZStack {
            Image(systemName: status.symbol(store.symbolStyle))
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(Theme.headerInk.opacity(0.85))
                .help(status.title)

            Text("\(count)")
                .font(store.font(12, scaled: false))
                .monospacedDigit()
                .foregroundStyle(Theme.headerInk.opacity(0.55))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 8)
        }
        .frame(height: 24)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(status.title), \(count) tasks")
    }
}
