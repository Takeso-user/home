import StrengthHudCore
import SwiftUI
import UniformTypeIdentifiers

struct WorkoutsTabView: View {

    @ObservedObject var store: WorkoutStore
    @ObservedObject var garmin: GarminCompanionManager

    @State private var editingPlan: WorkoutPlan? = nil
    @State private var showTemplateGallery = false
    @State private var showImportSheet = false
    @State private var exportJsonText: String = ""

    var body: some View {
        NavigationStack {
            List {
                // Live sync status banner when syncing or completed
                syncBannerSection

                if store.plans.isEmpty {
                    Text(LocalizedStringKey("workouts.empty"))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .padding(.vertical, 24)
                } else {
                    Section {
                        ForEach(Array(store.plans.enumerated()), id: \.element.id) { idx, plan in
                            Button {
                                editingPlan = plan
                            } label: {
                                WorkoutPlanRow(plan: plan, rowIndex: idx, unitPref: store.unitPref, lang: store.appLanguage.resolvedCode)
                            }
                            .accessibilityIdentifier("workout_plan_row_\(idx)")
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    if let idx = store.plans.firstIndex(where: { $0.id == plan.id }) {
                                        store.deletePlans(at: IndexSet(integer: idx))
                                    }
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                                Button {
                                    store.duplicatePlan(plan)
                                } label: {
                                    Label(LocalizedStringKey("workouts.duplicate"), systemImage: "plus.square.on.square")
                                }
                                .tint(.indigo)
                            }
                        }
                        .onMove { src, dst in
                            store.movePlans(from: src, to: dst)
                        }
                    }
                }

                // Quick actions section
                Section {
                    Button {
                        showTemplateGallery = true
                    } label: {
                        Label(LocalizedStringKey("workouts.templates"), systemImage: "rectangle.stack.badge.plus")
                    }
                    .accessibilityIdentifier("workouts_templates_button")

                    Button {
                        showImportSheet = true
                    } label: {
                        Label(LocalizedStringKey("workouts.import"), systemImage: "square.and.arrow.down")
                    }
                    .accessibilityIdentifier("workouts_import_button")

                    if let jsonData = try? ProtocolV2Engine.exportV2ScheduleJSON(
                        plans: store.plans,
                        catalog: store.allCatalogExercises,
                        lang: store.appLanguage.resolvedCode
                    ), let jsonString = String(data: jsonData, encoding: .utf8) {
                        ShareLink(item: jsonString, subject: Text("Strength HUD Schedule")) {
                            Label(LocalizedStringKey("import.share_json"), systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
            .navigationTitle(LocalizedStringKey("workouts.title"))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    EditButton()
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        garmin.syncPlansToWatch()
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath")
                    }
                    .disabled(store.plans.isEmpty)
                    .accessibilityIdentifier("workouts_sync_button")

                    Button {
                        editingPlan = WorkoutPlan(title: NSLocalizedString("workouts.new", comment: ""))
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityIdentifier("workouts_add_button")
                }
            }
            .sheet(item: $editingPlan) { plan in
                WorkoutEditorView(plan: plan, store: store) { saved in
                    store.updatePlan(saved)
                }
            }
            .sheet(isPresented: $showTemplateGallery) {
                TemplateGallerySheet(store: store)
            }
            .sheet(isPresented: $showImportSheet) {
                ImportWorkoutSheet(store: store)
            }
        }
    }

    @ViewBuilder
    private var syncBannerSection: some View {
        switch garmin.syncStatus {
        case .syncing(let cur, let total):
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text(String(format: NSLocalizedString("watch.sync_progress", comment: ""), cur, total))
                        .font(.caption.bold())
                        .foregroundColor(.cyan)
                    ProgressView(value: Double(cur), total: Double(max(1, total)))
                        .tint(.cyan)
                }
            }
        case .completed(let count):
            Section {
                Label(
                    String(format: NSLocalizedString("watch.sync_done", comment: ""), count),
                    systemImage: "checkmark.circle.fill"
                )
                .foregroundColor(.green)
                .font(.subheadline)
            }
        case .failed(let msg):
            Section {
                Label(msg, systemImage: "exclamationmark.triangle.fill")
                    .foregroundColor(.orange)
                    .font(.subheadline)
            }
        case .idle:
            EmptyView()
        }
    }
}

private struct WorkoutPlanRow: View {
    let plan: WorkoutPlan
    let rowIndex: Int
    let unitPref: WeightUnitPref
    let lang: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(plan.title)
                    .font(.headline)
                    .foregroundColor(.white)
                    .accessibilityIdentifier("workout_plan_title_\(rowIndex)")
                Spacer()
                Text(String(format: NSLocalizedString("workouts.exercises_count", comment: ""), plan.exercises.count, plan.estimatedMinutes))
                    .font(.caption)
                    .foregroundColor(.cyan)
            }

            if !plan.exercises.isEmpty {
                let preview = plan.exercises.prefix(3).map(\.name).joined(separator: " · ")
                Text(preview)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            HStack(spacing: 8) {
                if plan.warmupSec > 0 {
                    TagBadge(text: "W \(plan.warmupSec / 60)m", color: .teal)
                }
                if plan.exercises.contains(where: { !$0.supersetId.isEmpty }) {
                    TagBadge(text: "SS", color: .purple)
                }
                if plan.exercises.contains(where: { $0.timed }) {
                    TagBadge(text: "TIMED", color: .orange)
                }
                if plan.exercises.contains(where: { $0.warmupSets > 0 }) {
                    TagBadge(text: "WU", color: .blue)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

struct TagBadge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.caption2.bold())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.22))
            .foregroundColor(color)
            .cornerRadius(5)
    }
}

private struct TemplateGallerySheet: View {
    @ObservedObject var store: WorkoutStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let lang = store.appLanguage.resolvedCode
        let templates = BuiltInCatalog.starterPlans(lang: lang) + BuiltInCatalog.extraGalleryTemplates(lang: lang)

        NavigationStack {
            List(templates) { tpl in
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(tpl.title).font(.headline)
                        Text(tpl.exercises.map(\.name).joined(separator: ", "))
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                    }
                    Spacer()
                    Button {
                        var copy = tpl
                        copy.id = "\(tpl.id)_\(Int.random(in: 100...999))"
                        store.addPlan(copy)
                        dismiss()
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                            .foregroundColor(.green)
                    }
                    .buttonStyle(.plain)
                }
            }
            .navigationTitle(LocalizedStringKey("workouts.templates"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(LocalizedStringKey("editor.cancel")) { dismiss() }
                }
            }
        }
    }
}

private struct ImportWorkoutSheet: View {
    @ObservedObject var store: WorkoutStore
    @Environment(\.dismiss) private var dismiss

    @State private var mode = 0
    @State private var rawText = "Upper Strength\nBench Press 4x10 60kg\nLat Pulldown 4x12 50kg\nA1. Lateral Raise 3x15 8kg\nA2. Triceps Pushdown 3x15 25kg\nPlank 3x60s"
    @State private var previewPlans: [WorkoutPlan] = []
    @State private var errorMessage: String? = nil
    @State private var showFileImporter = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("", selection: $mode) {
                    Text(LocalizedStringKey("import.text_tab")).tag(0)
                    Text(LocalizedStringKey("import.file_tab")).tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if mode == 0 {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(LocalizedStringKey("import.text_hint"))
                            .font(.caption)
                            .foregroundColor(.secondary)

                        TextEditor(text: $rawText)
                            .font(.system(.callout, design: .monospaced))
                            .frame(height: 150)
                            .padding(6)
                            .background(Color(.secondarySystemBackground))
                            .cornerRadius(10)

                        Button {
                            do {
                                let plan = try WorkoutImporter.parseText(rawText)
                                previewPlans = [plan]
                                errorMessage = nil
                            } catch {
                                errorMessage = error.localizedDescription
                                previewPlans = []
                            }
                        } label: {
                            Label(LocalizedStringKey("import.parse_preview"), systemImage: "wand.and.stars")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.cyan)
                    }
                    .padding(.horizontal)
                } else {
                    VStack(spacing: 12) {
                        Button {
                            showFileImporter = true
                        } label: {
                            Label(LocalizedStringKey("import.pick_file"), systemImage: "doc.badge.plus")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.cyan)
                    }
                    .padding()
                }

                if let err = errorMessage {
                    Text(err)
                        .font(.caption)
                        .foregroundColor(.red)
                        .padding(.horizontal)
                }

                if !previewPlans.isEmpty {
                    List {
                        ForEach(previewPlans) { plan in
                            Section(plan.title) {
                                ForEach(plan.exercises) { ex in
                                    HStack {
                                        Text(ex.name).font(.subheadline)
                                        Spacer()
                                        Text(ex.timed ? "\(ex.sets)x\(ex.targetSec)s" : "\(ex.sets)x\(ex.reps)")
                                            .font(.caption.bold())
                                            .foregroundColor(.cyan)
                                        Text(store.unitPref.formatWeight(ex.weightKg, isBodyweight: ex.bodyweight, lang: store.appLanguage.resolvedCode))
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                        }
                    }

                    Button {
                        for plan in previewPlans {
                            store.addPlan(plan)
                        }
                        dismiss()
                    } label: {
                        Label(LocalizedStringKey("import.add_to_plans"), systemImage: "checkmark.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .padding()
                } else {
                    Spacer()
                }
            }
            .navigationTitle(LocalizedStringKey("import.title"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(LocalizedStringKey("editor.cancel")) { dismiss() }
                }
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.data, .json],
                allowsMultipleSelection: false
            ) { result in
                handleFilePick(result)
            }
        }
    }

    private func handleFilePick(_ result: Result<[URL], Error>) {
        do {
            guard let url = try result.get().first else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)

            if url.pathExtension.lowercased() == "fit" {
                let plan = try WorkoutImporter.parseFitWorkout(data)
                previewPlans = [plan]
            } else {
                previewPlans = try WorkoutImporter.parseJsonBundle(data)
            }
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
            previewPlans = []
        }
    }
}
