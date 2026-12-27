import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var scenes: SceneStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var reminderOn = false
    @State private var reminderTime = Date()
    @State private var notificationsDenied = false
    @State private var showReset = false
    @State private var showImporter = false
    @State private var pendingBackup: Backup?
    @State private var restoreProblem: String?

    var body: some View {
        NavigationStack {
            Form {
                reminderSection
                audioSection
                classSection
                learningSection
                rulesSection
                glossarySection
                backupSection
                resetSection
            }
            .scrollContentBackground(.hidden)
            .background(Palette.paper)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear(perform: load)
            .task { await refreshAuthorization() }
            .confirmationDialog("Reset all progress?", isPresented: $showReset, titleVisibility: .visible) {
                Button("Reset everything", role: .destructive) {
                    store.resetEverything()
                    scenes.reset()
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This erases your points, streak, marks, stickers, scene bests and what the app knows about each number. It can’t be undone.")
            }
        }
        .tint(Palette.ink)
    }

    // MARK: Sections

    private var reminderSection: some View {
        Section {
            Toggle("Remind me every day", isOn: Binding(
                get: { reminderOn },
                set: { setReminder($0) }
            ))
            DatePicker("Time", selection: $reminderTime, displayedComponents: .hourAndMinute)
                .disabled(!reminderOn)
                .onChange(of: reminderTime) { _, newValue in
                    applyTimeChange(newValue)
                }
            if notificationsDenied {
                Text("Notifications are turned off for FrancNumero in iOS.")
                    .font(.footnote)
                    .foregroundStyle(Palette.pen)
                Button("Open iOS Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    }
                }
            }
        } header: {
            Text("Daily reminder")
        } footer: {
            Text("Reminders skip a day once you’ve written its page. If you have a run going, you also get a last call at 21:00.")
        }
    }

    private var classSection: some View {
        Section {
            Toggle("Show the class", isOn: Binding(
                get: { store.data.showClass },
                set: { store.setShowClass($0) }
            ))
        } header: {
            Text("La classe")
        } footer: {
            Text("Nine imaginary classmates, marked like you are. Turn it off to compare yourself only with your own earlier weeks.")
        }
    }

    private var audioSection: some View {
        Section {
            Toggle("Play audio automatically", isOn: Binding(
                get: { store.data.autoPlayAudio },
                set: { store.setAutoPlay($0) }
            ))
            Toggle(isOn: Binding(
                get: { store.data.showWords },
                set: { store.setShowWords($0) }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Show the words with every listening question")
                    Text("For hearing difficulties or quiet places. Your marks aren’t affected.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            Toggle("Sound effects", isOn: Binding(
                get: { store.data.soundEffects },
                set: { store.setSoundEffects($0) }
            ))
            Toggle("Vibration", isOn: Binding(
                get: { store.data.haptics },
                set: { store.setHaptics($0) }
            ))
            LabeledContent("French voice", value: SpeechService.shared.isAvailable ? "Installed" : "Not installed")
        } header: {
            Text("Sound and touch")
        } footer: {
            if SpeechService.shared.isAvailable {
                Text("Sound effects follow your iPhone’s silent switch. The spoken French does not. For a more natural voice, download an Enhanced French voice in Settings, Accessibility, Spoken Content, Voices.")
            } else {
                Text("Without a French voice, listening exercises are skipped. Add one in Settings, Accessibility, Spoken Content, Voices, French.")
            }
        }
    }

    private var learningSection: some View {
        Section {
            if store.canUnlockAll {
                Button("Unlock all chapters") {
                    store.unlockAllChapters()
                }
                .disabled(store.data.unlockedCount >= Curriculum.chapters.count)
            } else {
                Text("Skipping ahead opens at \(Levels.unlockAllLevel.code) (\(Levels.unlockAllLevel.threshold) bons points). Until then, chapters open as you learn. Already know a chapter? Open it on the Tableau and test out of it.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Learning")
        } footer: {
            if store.canUnlockAll {
                Text("Opens every chapter at once. Test-outs on the Tableau are still the safer way to skip a chapter you know.")
            }
        }
    }

    private var rulesSection: some View {
        Section("How a page works") {
            rule("Tries", "New and shaky numbers get two tries on every question. Numbers you know well get one try on multiple choice. Typed and built answers always get two.")
            rule("Wrong on a two-try question", "No penalty. You get a hint and a second try for half points.")
            rule("Out of tries", "Your answer is crossed out in red pen. That’s one rature.")
            rule("Near misses", "A missing accent or a one-letter slip in a typed answer costs nothing.")
            rule("Three ratures", "The page is torn and its points are lost. Read the correction, then start a clean page.")
            rule("Two torn pages in a day", "Pages turn gentle: two tries everywhere, hints up front, no tearing, half points. You can always keep your run.")
            rule("Streak freezes", "Miss a day and, when you come back, you can use a freeze to keep your run. Three free every month, one missed day each. Missing more than three days in a row ends the run.")
            rule("Bonus pages", "After today’s page, extra pages earn half points.")
        }
    }

    private var glossarySection: some View {
        Section("Words from the classroom") {
            rule("Bons points", "“Good points”. The reward teachers give. Yours add up to a school level.")
            rule("Gommettes", "The round stickers teachers hand out.")
            rule("Mot d’excuse", "A note from home. Here it is your streak freeze: it covers one missed day. You get three free every month.")
            rule("Rature", "A crossing-out.")
            rule("Cahier", "Exercise book.")
        }
    }

    private var backupSection: some View {
        Section {
            ShareLink(item: BackupFile(name: Backup.fileName(day: store.todayKey),
                                       data: store.backupData(scenes: scenes.data) ?? Data()),
                      preview: SharePreview("FrancNumero backup")) {
                Label("Back up my progress", systemImage: "square.and.arrow.up")
            }
            Button {
                showImporter = true
            } label: {
                Label("Restore from a backup", systemImage: "square.and.arrow.down")
            }
        } header: {
            Text("Backup")
        } footer: {
            Text("Your progress lives only on this iPhone. Deleting the app deletes it, so save a backup to Files or send it to yourself now and then.")
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
            readBackup(result)
        }
        .confirmationDialog("Restore this backup?", isPresented: Binding(
            get: { pendingBackup != nil },
            set: { if !$0 { pendingBackup = nil } }
        ), titleVisibility: .visible) {
            Button("Replace my progress", role: .destructive) {
                if let backup = pendingBackup {
                    store.restore(backup)
                    scenes.replace(with: backup.scenes)
                }
                pendingBackup = nil
                dismiss()
            }
            Button("Cancel", role: .cancel) { pendingBackup = nil }
        } message: {
            Text("\(pendingBackup?.summary ?? ""). This replaces what is on this iPhone now. A copy of your current progress is kept aside on the phone.")
        }
        .alert("Couldn’t restore", isPresented: Binding(
            get: { restoreProblem != nil },
            set: { if !$0 { restoreProblem = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(restoreProblem ?? "")
        }
    }

    private func readBackup(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        let opened = url.startAccessingSecurityScopedResource()
        defer { if opened { url.stopAccessingSecurityScopedResource() } }
        do {
            pendingBackup = try Backup.decode(try Data(contentsOf: url))
        } catch Backup.Failure.madeByNewerApp {
            restoreProblem = "This backup was made by a newer version of FrancNumero. Update the app and try again. Nothing was changed."
        } catch {
            restoreProblem = "That file isn’t a FrancNumero backup, or it can’t be read. Nothing was changed."
        }
    }

    private var resetSection: some View {
        Section {
            Button("Reset all progress", role: .destructive) {
                showReset = true
            }
        }
    }

    private func rule(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            Text(detail)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    // MARK: Actions

    private func load() {
        let r = store.data.reminder
        reminderOn = r.enabled
        reminderTime = Calendar.current.date(from: DateComponents(hour: r.hour, minute: r.minute)) ?? Date()
    }

    private func refreshAuthorization() async {
        notificationsDenied = await NotificationManager.authorizationStatus() == .denied
    }

    private func setReminder(_ on: Bool) {
        reminderOn = on
        let parts = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
        Task { @MainActor in
            let result = await store.setReminder(enabled: on, hour: parts.hour ?? 19, minute: parts.minute ?? 0)
            if result == .denied {
                reminderOn = false
                notificationsDenied = true
            } else {
                notificationsDenied = false
            }
        }
    }

    private func applyTimeChange(_ date: Date) {
        guard reminderOn else { return }
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        let stored = store.data.reminder
        if parts.hour == stored.hour && parts.minute == stored.minute { return }
        Task { @MainActor in
            _ = await store.setReminder(enabled: true, hour: parts.hour ?? 19, minute: parts.minute ?? 0)
        }
    }
}

/// The backup as something the share sheet can send.
struct BackupFile: Transferable {
    let name: String
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { file in
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(file.name)
            try file.data.write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}
