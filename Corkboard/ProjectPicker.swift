import SwiftUI

/// A row of project chips for the task editor: "No project", each project (click to
/// toggle; a task can be in several), and "New project".
struct ProjectPicker: View {
    @Environment(BoardStore.self) private var store
    @Binding var selection: [UUID]

    @ViewState private var isAdding = false
    @ViewState private var newName = ""
    @ViewState private var newColor: ProjectColor = .blue
    @FocusState private var nameFocused: Bool

    private var trimmedName: String { newName.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FlowLayout(spacing: 6) {
                chip("No project", project: nil, selected: selection.isEmpty) {
                    selection = []
                }
                ForEach(store.projects) { project in
                    chip(project.name, project: project, selected: selection.contains(project.id)) {
                        if let i = selection.firstIndex(of: project.id) {
                            selection.remove(at: i)
                        } else {
                            selection.append(project.id)
                        }
                    }
                }
                if !isAdding {
                    Button {
                        newName = ""
                        newColor = store.nextFreeProjectColor
                        isAdding = true
                        DispatchQueue.main.async { nameFocused = true }
                    } label: {
                        Label("New project", systemImage: "plus")
                            .font(.callout)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .overlay(Capsule().strokeBorder(Color.secondary.opacity(0.35),
                                                            style: StrokeStyle(lineWidth: 1, dash: [3, 2])))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                }
            }

            if isAdding {
                HStack(spacing: 10) {
                    TextField("Project name", text: $newName)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 150)
                        .focused($nameFocused)
                        .onSubmit(create)
                    ColorDots(selection: $newColor)
                    Spacer(minLength: 0)
                    Button("Cancel") { isAdding = false }
                    Button("Create", action: create)
                        .disabled(trimmedName.isEmpty)
                }
                .controlSize(.small)
            }
        }
    }

    private func create() {
        guard !trimmedName.isEmpty else { return }
        let project = store.addProject(name: trimmedName, color: newColor)
        selection.append(project.id)
        isAdding = false
    }

    private func chip(_ title: String, project: Project?, selected: Bool,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let project {
                    ProjectBadgeFace(project: project, size: 14)
                }
                Text(title).font(.callout)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(Capsule().fill(selected ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.10)))
            .overlay(Capsule().strokeBorder(selected ? Color.accentColor : .clear, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// A row of colour swatches to choose a project colour.
struct ColorDots: View {
    @Binding var selection: ProjectColor

    var body: some View {
        HStack(spacing: 5) {
            ForEach(ProjectColor.allCases) { color in
                Button {
                    selection = color
                } label: {
                    Circle()
                        .fill(color.color)
                        .frame(width: 14, height: 14)
                        .overlay(
                            Circle()
                                .strokeBorder(Color.primary.opacity(selection == color ? 0.8 : 0), lineWidth: 2)
                                .padding(-3)
                        )
                        .padding(3)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help(color.name)
            }
        }
    }
}

/// Lays its children out left to right, wrapping onto new lines as needed.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            widest = max(widest, x + size.width)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth.isFinite ? maxWidth : widest, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
