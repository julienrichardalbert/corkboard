import SwiftUI

/// Sheet for creating a new task or editing an existing one.
struct CardEditor: View {
    @Environment(BoardStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let target: EditorTarget

    @ViewState private var title = ""
    @ViewState private var notes = ""
    @ViewState private var status: CardStatus = .todo
    @ViewState private var projectIDs: [UUID] = []
    @FocusState private var titleFocused: Bool

    private var existingCard: Card? {
        if case .existing(let id) = target { return store.card(with: id) }
        return nil
    }
    private var isNew: Bool { existingCard == nil }
    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(isNew ? "New task" : "Edit task")
                    .font(store.font(17, bold: true, scaled: false))
                Spacer()
                if let card = existingCard {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Created \(card.createdAt.formatted(date: .long, time: .omitted))")
                        if let finished = card.finishedAt {
                            Text("Finished \(finished.formatted(date: .long, time: .omitted))")
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }

            TextField("What needs doing?", text: $title)
                .textFieldStyle(.roundedBorder)
                .font(store.font(14))
                .focused($titleFocused)
                .onSubmit(save)

            TextEditor(text: $notes)
                .font(store.font(13))
                .scrollContentBackground(.hidden)
                .padding(6)
                .frame(minHeight: 110)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color(nsColor: .textBackgroundColor))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(Color.secondary.opacity(0.3))
                )
                .overlay(alignment: .topLeading) {
                    if notes.isEmpty {
                        Text("Notes")
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .allowsHitTesting(false)
                    }
                }

            ProjectPicker(selection: $projectIDs)

            HStack(spacing: 10) {
                Picker("Column", selection: $status) {
                    ForEach(CardStatus.allCases) { s in
                        Image(systemName: s.symbol(store.symbolStyle))
                            .accessibilityLabel(s.title)
                            .tag(s)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                Text(status.title)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            HStack {
                if case .existing(let id) = target {
                    Button("Delete", role: .destructive) {
                        store.delete(id)
                        dismiss()
                    }
                }
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(isNew ? "Add" : "Save", action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(trimmedTitle.isEmpty)
            }
            .padding(.top, 2)
        }
        .padding(20)
        .frame(width: 460)
        .onAppear {
            switch target {
            case .new(let column):
                status = column
                // While filtering, new tasks start in the filtered project so they stay visible.
                if let filter = store.filterProjectID { projectIDs = [filter] }
            case .existing(let id):
                if let card = store.card(with: id) {
                    title = card.title
                    notes = card.notes
                    status = card.status
                    projectIDs = card.projectIDs
                }
            }
            titleFocused = true
        }
    }

    private func save() {
        guard !trimmedTitle.isEmpty else { return }
        switch target {
        case .new:
            store.add(title: trimmedTitle, notes: notes, status: status, projectIDs: projectIDs)
        case .existing(let id):
            store.update(id, title: trimmedTitle, notes: notes, status: status, projectIDs: projectIDs)
        }
        dismiss()
    }
}
