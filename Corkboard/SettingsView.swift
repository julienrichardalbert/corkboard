import SwiftUI
import AppKit
import ServiceManagement

/// Corkboard › Settings… (Command+,).
struct SettingsView: View {
    @Environment(BoardStore.self) private var store
    /// A folder the user picked that already contains a board, awaiting their choice.
    @ViewState private var pendingFolder: URL?
    /// A project waiting for delete confirmation.
    @ViewState private var projectToDelete: Project?
    /// Login-item status, as last read from the system.
    @ViewState private var loginStatus = SMAppService.mainApp.status
    @ViewState private var loginError: String?

    /// Fonts offered first, if installed.
    private static let suggestedFonts = [
        "Futura", "Avenir Next", "Gill Sans", "Helvetica Neue", "Optima",
        "Georgia", "Baskerville", "American Typewriter", "Menlo", "Noteworthy",
    ]

    private var installedFamilies: [String] {
        NSFontManager.shared.availableFontFamilies
            .filter { !$0.hasPrefix(".") }
            .sorted()
    }

    var body: some View {
        let installed = installedFamilies
        let suggested = Self.suggestedFonts.filter { installed.contains($0) }
        let others = installed.filter { !suggested.contains($0) }

        Form {
            // MARK: General
            Section {
                Toggle("Open Corkboard at login", isOn: Binding(
                    get: { loginStatus == .enabled || loginStatus == .requiresApproval },
                    set: { setOpensAtLogin($0) }
                ))
                if loginStatus == .requiresApproval {
                    Text("macOS needs your OK: open System Settings › General › Login Items and switch Corkboard on.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let loginError {
                    Text(loginError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            } header: {
                Text("General")
            } footer: {
                Text("Keeps the quick-add shortcut available from the moment you log in. Works best with Corkboard installed in Applications (./build.sh install).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // MARK: Projects
            Section {
                if store.projects.isEmpty {
                    Text("No projects yet. Add one here, or while creating or editing a task.")
                        .foregroundStyle(.secondary)
                }
                ForEach(store.projects) { project in
                    HStack(spacing: 10) {
                        if let current = store.project(with: project.id) {
                            ProjectBadgeFace(project: current, size: 16)
                        }
                        TextField("Name", text: Binding(
                            get: { store.project(with: project.id)?.name ?? "" },
                            set: { store.renameProject(project.id, to: $0) }
                        ))
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 170)
                        ColorDots(selection: Binding(
                            get: { store.project(with: project.id)?.color ?? .gray },
                            set: { store.setProjectColor(project.id, to: $0) }
                        ))
                        Spacer(minLength: 0)
                        Button {
                            projectToDelete = project
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                        .help("Delete project")
                    }
                }
                HStack {
                    Picker("Show on cards as", selection: Binding(
                        get: { store.projectDisplay },
                        set: { store.setProjectDisplay($0) }
                    )) {
                        ForEach(ProjectDisplay.allCases) { Text($0.name).tag($0) }
                    }
                    .fixedSize()
                    Spacer()
                    Button("Add Project") {
                        store.addProject(name: "New project", color: store.nextFreeProjectColor)
                    }
                }
            } header: {
                Text("Projects")
            }

            // MARK: Look
            Section {
                Picker("Column symbols", selection: Binding(
                    get: { store.symbolStyle },
                    set: { store.setSymbolStyle($0) }
                )) {
                    ForEach(SymbolStyle.allCases) { style in
                        Text(style.name).tag(style)
                    }
                }
                HStack(spacing: 18) {
                    Spacer()
                    ForEach(CardStatus.allCases) { status in
                        Image(systemName: status.symbol(store.symbolStyle))
                            .font(.system(size: 18, weight: .medium))
                            .help(status.title)
                    }
                    Spacer()
                }
                .foregroundStyle(.secondary)

                Picker("Font", selection: Binding(
                    get: { store.fontFamily },
                    set: { store.setFontFamily($0) }
                )) {
                    Text("System").tag(BoardStore.systemFontName)
                    ForEach(suggested, id: \.self) { Text($0).tag($0) }
                    Divider()
                    ForEach(others, id: \.self) { Text($0).tag($0) }
                }
                LabeledContent("Text size") {
                    HStack {
                        Slider(value: Binding(
                            get: { store.textSize },
                            set: { store.setTextSize($0.rounded()) }
                        ), in: 10...20, step: 1)
                        .frame(width: 180)
                        Text("\(Int(store.textSize)) pt")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 40, alignment: .trailing)
                    }
                }
                Text("The quick brown fox pins a task to the board.")
                    .font(store.font(13))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 4)
            } header: {
                Text("Look")
            }

            // MARK: Fun
            Section {
                Toggle("Confetti and a chime when a task is finished", isOn: Binding(
                    get: { store.celebrateFinished },
                    set: { store.setCelebrateFinished($0) }
                ))
            } header: {
                Text("Fun")
            }

            // MARK: Quick add
            Section {
                LabeledContent("Shortcut", value: QuickAddController.shortcutDescription)
            } header: {
                Text("Quick add")
            } footer: {
                Text("Press the shortcut in any app to jot a task into To Do. It works as long as Corkboard is running; closing the board window keeps it running, and the menu-bar icon has Quit.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // MARK: Board file
            Section {
                LabeledContent("Saved in") {
                    Text((store.boardFileURL.path as NSString).abbreviatingWithTildeInPath)
                        .font(.callout.monospaced())
                        .textSelection(.enabled)
                        .multilineTextAlignment(.trailing)
                }
                HStack {
                    Button("Show in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([store.boardFileURL])
                    }
                    Spacer()
                    if store.folderURL != BoardStore.defaultFolder {
                        Button("Use Default Location") { choose(BoardStore.defaultFolder) }
                    }
                    Button("Choose Folder…", action: chooseFolder)
                }
            } header: {
                Text("Board file")
            } footer: {
                Text("To sync between Macs, choose a folder inside Dropbox, then choose the same folder on your other Mac and pick \u{201C}Use That Board\u{201D}. Changes synced from elsewhere appear within a few seconds.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 560, height: 640)
        .alert(
            "This folder already has a board",
            isPresented: Binding(
                get: { pendingFolder != nil },
                set: { if !$0 { pendingFolder = nil } }
            ),
            presenting: pendingFolder
        ) { folder in
            Button("Use That Board") {
                store.changeFolder(to: folder, useExistingBoard: true)
            }
            Button("Replace It With This Board", role: .destructive) {
                store.changeFolder(to: folder, useExistingBoard: false)
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Use the board that's already there, or replace it with the board you have open now? If you replace it, the old file is kept as a dated backup in the same folder.")
        }
        .alert(
            "Delete project \u{201C}\(projectToDelete?.name ?? "")\u{201D}?",
            isPresented: Binding(
                get: { projectToDelete != nil },
                set: { if !$0 { projectToDelete = nil } }
            ),
            presenting: projectToDelete
        ) { project in
            Button("Delete", role: .destructive) { store.deleteProject(project.id) }
            Button("Cancel", role: .cancel) {}
        } message: { project in
            let count = store.cardCount(inProject: project.id)
            Text(count == 0
                 ? "No tasks belong to it."
                 : "Its \(count) task\(count == 1 ? "" : "s") will stay on the board, without a project.")
        }
    }

    private func setOpensAtLogin(_ on: Bool) {
        do {
            if on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginError = nil
        } catch {
            loginError = "Couldn\u{2019}t change this: \(error.localizedDescription)"
        }
        loginStatus = SMAppService.mainApp.status
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = "Use This Folder"
        panel.message = "Choose the folder Corkboard should save your board in."
        panel.directoryURL = BoardStore.dropboxFolder ?? store.folderURL
        guard panel.runModal() == .OK, let url = panel.url else { return }
        choose(url)
    }

    private func choose(_ folder: URL) {
        guard folder.standardizedFileURL != store.folderURL.standardizedFileURL else { return }
        if store.hasBoard(in: folder) {
            pendingFolder = folder
        } else {
            store.changeFolder(to: folder, useExistingBoard: false)
        }
    }
}
