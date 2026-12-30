import StrengthHudCore
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct WorkoutsTabView: View {

    @ObservedObject var store: WorkoutStore
    @ObservedObject var garmin: GarminCompanionManager

    @State private var editingPlan: WorkoutPlan? = nil
    @State private var showTemplateGallery = false
    @State private var showImportSheet = false
    @State private var incomingImportURL: URL? = nil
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
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("workout_plan_row_\(idx)")
                            .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                Button {
                                    withAnimation {
                                        store.duplicatePlan(plan)
                                    }
                                } label: {
                                    Label(LocalizedStringKey("workouts.duplicate"), systemImage: "plus.square.on.square")
                                }
                                .tint(.indigo)
                            }
                            .contextMenu {
                                Button {
                                    withAnimation {
                                        store.duplicatePlan(plan)
                                    }
                                } label: {
                                    Label(LocalizedStringKey("workouts.duplicate"), systemImage: "plus.square.on.square")
                                }
                                Button(role: .destructive) {
                                    if let delIdx = store.plans.firstIndex(where: { $0.id == plan.id }) {
                                        withAnimation {
                                            store.deletePlans(at: IndexSet(integer: delIdx))
                                        }
                                    }
                                } label: {
                                    Label(LocalizedStringKey("workouts.delete"), systemImage: "trash")
                                }
                            }
                        }
                        .onDelete { offsets in
                            withAnimation {
                                store.deletePlans(at: offsets)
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
                        let lang = store.appLanguage.resolvedCode
                        let progCount = BuiltInCatalog.galleryTemplates(lang: lang).count
                        let exCount = store.allCatalogExercises.count
                        HStack {
                            Label(LocalizedStringKey("workouts.templates"), systemImage: "rectangle.stack.badge.plus")
                            Spacer()
                            Text("\(progCount) · \(exCount)")
                                .font(.caption.bold())
                                .foregroundColor(.cyan)
                        }
                    }
                    .accessibilityIdentifier("workouts_templates_button")

                    Button {
                        incomingImportURL = nil
                        showImportSheet = true
                    } label: {
                        Label(LocalizedStringKey("workouts.import"), systemImage: "icloud.and.arrow.down")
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
            .sheet(isPresented: $showImportSheet, onDismiss: {
                incomingImportURL = nil
            }) {
                ImportWorkoutSheet(store: store, initialFileURL: incomingImportURL)
            }
            .onChange(of: garmin.pendingImportURL) { url in
                guard let url else { return }
                incomingImportURL = url
                garmin.pendingImportURL = nil
                showImportSheet = true
            }
            .onAppear {
                if let url = garmin.pendingImportURL {
                    incomingImportURL = url
                    garmin.pendingImportURL = nil
                    showImportSheet = true
                }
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

    @State private var activeTab = 0 // 0 = Programs, 1 = Exercises (102+)
    @State private var searchText = ""
    @State private var selectedCategory: BuiltInCatalog.TemplateCategory? = nil
    @State private var selectedMuscle: MuscleGroup? = nil
    @State private var previewExercise: CatalogExercise? = nil
    @State private var addingExercise: CatalogExercise? = nil
    @State private var toastMessage: String? = nil

    private var lang: String { store.appLanguage.resolvedCode }

    private var allTemplates: [BuiltInCatalog.GalleryTemplate] {
        BuiltInCatalog.galleryTemplates(lang: lang)
    }

    private var filteredTemplates: [BuiltInCatalog.GalleryTemplate] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return allTemplates.filter { item in
            if let cat = selectedCategory, item.category != cat { return false }
            if q.isEmpty { return true }
            if item.plan.title.lowercased().contains(q) { return true }
            if item.category.localizedName(lang: lang).lowercased().contains(q) { return true }
            return item.plan.exercises.contains { $0.name.lowercased().contains(q) }
        }
    }

    private var filteredExercises: [CatalogExercise] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return store.allCatalogExercises.filter { ex in
            if let g = selectedMuscle, ex.group != g { return false }
            if q.isEmpty { return true }
            return ex.localizedName(lang: lang).lowercased().contains(q)
                || ex.name.lowercased().contains(q)
                || (ex.nameRu?.lowercased().contains(q) ?? false)
                || (ex.namePl?.lowercased().contains(q) ?? false)
                || ex.group.localizedName(lang: lang).lowercased().contains(q)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("", selection: $activeTab) {
                    Text("\(NSLocalizedString("gallery.programs_tab", comment: "")) (\(allTemplates.count))").tag(0)
                    Text("\(NSLocalizedString("gallery.exercises_tab", comment: "")) (\(store.allCatalogExercises.count))").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.top, 8)
                .padding(.bottom, 6)

                if activeTab == 0 {
                    programsCategoryBar
                    programsListView
                } else {
                    exercisesCategoryBar
                    exercisesListView
                }
            }
            .overlay(alignment: .bottom) {
                if let toast = toastMessage {
                    Text(toast)
                        .font(.caption.bold())
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.green.opacity(0.92))
                        .foregroundColor(.black)
                        .cornerRadius(20)
                        .padding(.bottom, 16)
                }
            }
            .searchable(text: $searchText, prompt: Text(LocalizedStringKey("gallery.search_programs")))
            .navigationTitle(LocalizedStringKey("workouts.templates"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(LocalizedStringKey("editor.cancel")) { dismiss() }
                }
            }
            .sheet(item: $previewExercise) { ex in
                ExercisePreviewSheet(
                    exerciseId: ex.id,
                    title: ex.localizedName(lang: lang),
                    groupLabel: ex.group.localizedName(lang: lang),
                    lang: lang,
                    onAdd: {
                        previewExercise = nil
                        addingExercise = ex
                    }
                )
            }
            .confirmationDialog(
                addingExercise?.localizedName(lang: lang) ?? "",
                isPresented: Binding(
                    get: { addingExercise != nil },
                    set: { if !$0 { addingExercise = nil } }
                ),
                titleVisibility: .visible
            ) {
                if let ex = addingExercise {
                    ForEach(store.plans) { plan in
                        Button(plan.title) {
                            appendExercise(ex, to: plan)
                        }
                    }
                    Button(NSLocalizedString("gallery.create_with_exercise", comment: "")) {
                        createNewPlan(with: ex)
                    }
                }
                Button(LocalizedStringKey("editor.cancel"), role: .cancel) {}
            }
        }
    }

    private var programsCategoryBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                GalleryChip(
                    title: "\(NSLocalizedString("library.all", comment: "")) (\(allTemplates.count))",
                    isSelected: selectedCategory == nil
                ) { selectedCategory = nil }

                ForEach(BuiltInCatalog.TemplateCategory.allCases) { cat in
                    let count = allTemplates.filter { $0.category == cat }.count
                    GalleryChip(
                        title: "\(cat.localizedName(lang: lang)) (\(count))",
                        isSelected: selectedCategory == cat
                    ) { selectedCategory = cat }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 6)
        }
    }

    private var programsListView: some View {
        let grouped = BuiltInCatalog.TemplateCategory.allCases.compactMap { cat -> (BuiltInCatalog.TemplateCategory, [BuiltInCatalog.GalleryTemplate])? in
            let items = filteredTemplates.filter { $0.category == cat }
            return items.isEmpty ? nil : (cat, items)
        }

        return List {
            ForEach(grouped, id: \.0.id) { cat, items in
                Section("\(cat.localizedName(lang: lang)) · \(items.count)") {
                    ForEach(items) { item in
                        let tpl = item.plan
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(tpl.title)
                                    .font(.headline)
                                    .foregroundColor(.white)
                                Text(tpl.exercises.map(\.name).joined(separator: " · "))
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .lineLimit(2)
                                HStack(spacing: 6) {
                                    TagBadge(text: "\(tpl.exercises.count) ex · ~\(tpl.estimatedMinutes)m", color: .cyan)
                                    if tpl.exercises.contains(where: { !$0.supersetId.isEmpty }) {
                                        TagBadge(text: "SS", color: .purple)
                                    }
                                    if tpl.exercises.contains(where: { $0.timed }) {
                                        TagBadge(text: "TIMED", color: .orange)
                                    }
                                }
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
                        .padding(.vertical, 2)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private var exercisesCategoryBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                GalleryChip(
                    title: "\(NSLocalizedString("library.all", comment: "")) (\(store.allCatalogExercises.count))",
                    isSelected: selectedMuscle == nil
                ) { selectedMuscle = nil }

                ForEach(MuscleGroup.allCases) { grp in
                    let count = store.allCatalogExercises.filter { $0.group == grp }.count
                    GalleryChip(
                        title: "\(grp.localizedName(lang: lang)) (\(count))",
                        isSelected: selectedMuscle == grp
                    ) { selectedMuscle = grp }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 6)
        }
    }

    private var exercisesListView: some View {
        let grouped = MuscleGroup.allCases.compactMap { grp -> (MuscleGroup, [CatalogExercise])? in
            let items = filteredExercises.filter { $0.group == grp }
            return items.isEmpty ? nil : (grp, items)
        }

        return List {
            ForEach(grouped, id: \.0.id) { grp, items in
                Section("\(grp.localizedName(lang: lang)) · \(items.count)") {
                    ForEach(items) { ex in
                        HStack(spacing: 10) {
                            Button {
                                previewExercise = ex
                            } label: {
                                HStack(spacing: 10) {
                                    ExerciseThumbnailView(exerciseId: ex.id, fallbackGroup: ex.group.rawValue, size: 50)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(ex.localizedName(lang: lang))
                                            .font(.subheadline.bold())
                                            .foregroundColor(.white)
                                            .lineLimit(1)
                                        HStack(spacing: 4) {
                                            if ex.timed { TagBadge(text: "\(ex.targetSec)s", color: .orange) }
                                            if ex.unilateral { TagBadge(text: "1-ARM", color: .cyan) }
                                            if ex.bodyweight { TagBadge(text: "BW", color: .green) }
                                            if !ex.bodyweight && ex.defaultWeightKg > 0 {
                                                Text(store.unitPref.formatWeight(ex.defaultWeightKg, isBodyweight: false, lang: lang))
                                                    .font(.caption2)
                                                    .foregroundColor(.secondary)
                                            }
                                        }
                                    }
                                    Spacer(minLength: 4)
                                    MuscleMapView(
                                        profile: ExerciseMuscleDatabase.profile(for: ex.id, fallbackGroup: ex.group.rawValue),
                                        lang: lang,
                                        showLabels: false
                                    )
                                    .frame(width: 40, height: 42)
                                }
                            }
                            .buttonStyle(.plain)

                            Button {
                                addingExercise = ex
                            } label: {
                                Image(systemName: "plus.circle.fill")
                                    .font(.title3)
                                    .foregroundColor(.green)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private func buildPlanned(from cat: CatalogExercise) -> PlannedExercise {
        PlannedExercise(
            exerciseId: cat.id,
            name: cat.localizedName(lang: lang),
            group: cat.group.localizedName(lang: lang),
            sets: 3,
            warmupSets: 0,
            reps: cat.timed ? 1 : 12,
            weightKg: cat.defaultWeightKg,
            restSec: 90,
            unilateral: cat.unilateral,
            bodyweight: cat.bodyweight,
            timed: cat.timed,
            targetSec: cat.targetSec
        )
    }

    private func appendExercise(_ cat: CatalogExercise, to plan: WorkoutPlan) {
        var updated = plan
        updated.exercises.append(buildPlanned(from: cat))
        store.updatePlan(updated)
        showToast(String(format: NSLocalizedString("gallery.added_toast", comment: ""), plan.title))
    }

    private func createNewPlan(with cat: CatalogExercise) {
        let newPlan = WorkoutPlan(
            title: cat.localizedName(lang: lang),
            exercises: [buildPlanned(from: cat)]
        )
        store.addPlan(newPlan)
        showToast(String(format: NSLocalizedString("gallery.added_toast", comment: ""), newPlan.title))
    }

    private func showToast(_ text: String) {
        toastMessage = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            if toastMessage == text { toastMessage = nil }
        }
    }
}

private struct GalleryChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption.bold())
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isSelected ? Color.cyan : Color(.secondarySystemBackground))
                .foregroundColor(isSelected ? .black : .white)
                .cornerRadius(16)
        }
        .buttonStyle(.plain)
    }
}

private struct ImportWorkoutSheet: View {
    @ObservedObject var store: WorkoutStore
    let initialFileURL: URL?
    @Environment(\.dismiss) private var dismiss

    @State private var mode = 0 // 0 = Cloud / Files, 1 = Paste Text / JSON
    @State private var cloudUrlText = ""
    @State private var isLoadingUrl = false
    @State private var rawText = "Upper Strength\nBench Press 4x10 60kg\nLat Pulldown 4x12 50kg\nA1. Lateral Raise 3x15 8kg\nA2. Triceps Pushdown 3x15 25kg\nPlank 3x60s"
    @State private var previewPlans: [WorkoutPlan] = []
    @State private var errorMessage: String? = nil
    @State private var showFileImporter = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("", selection: $mode) {
                    Text(LocalizedStringKey("import.cloud_tab")).tag(0)
                    Text(LocalizedStringKey("import.text_tab")).tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if mode == 0 {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(LocalizedStringKey("import.cloud_hint"))
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Button {
                            showFileImporter = true
                        } label: {
                            Label(LocalizedStringKey("import.pick_cloud_file"), systemImage: "icloud.and.arrow.down")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.cyan)

                        HStack(spacing: 8) {
                            TextField(LocalizedStringKey("import.url_placeholder"), text: $cloudUrlText)
                                .textFieldStyle(.roundedBorder)
                                .keyboardType(.URL)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled(true)

                            Button {
                                loadFromCloudUrl()
                            } label: {
                                if isLoadingUrl {
                                    ProgressView()
                                } else {
                                    Text(LocalizedStringKey("import.load_url"))
                                }
                            }
                            .buttonStyle(.bordered)
                            .disabled(cloudUrlText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isLoadingUrl)
                        }
                    }
                    .padding(.horizontal)
                } else {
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

                        HStack(spacing: 8) {
                            Button {
                                if let clip = UIPasteboard.general.string, !clip.isEmpty {
                                    rawText = clip
                                    parseRawInput(clip)
                                }
                            } label: {
                                Label(LocalizedStringKey("import.paste_clipboard"), systemImage: "doc.on.clipboard")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)

                            Button {
                                parseRawInput(rawText)
                            } label: {
                                Label(LocalizedStringKey("import.parse_preview"), systemImage: "wand.and.stars")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.cyan)
                        }
                    }
                    .padding(.horizontal)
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
                allowedContentTypes: [.json, .plainText, .data],
                allowsMultipleSelection: false
            ) { result in
                handleFilePick(result)
            }
            .onAppear {
                if let url = initialFileURL {
                    loadLocalFile(url)
                }
            }
        }
    }

    private func parseRawInput(_ text: String) {
        do {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.hasPrefix("{") || trimmed.hasPrefix("[") {
                previewPlans = try WorkoutImporter.parseJsonBundle(Data(trimmed.utf8))
            } else {
                let plan = try WorkoutImporter.parseText(trimmed)
                previewPlans = [plan]
            }
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
            previewPlans = []
        }
    }

    private func loadFromCloudUrl() {
        let resolved = WorkoutImporter.resolveCloudDownloadURL(cloudUrlText)
        guard let url = URL(string: resolved) else {
            errorMessage = "Invalid URL"
            return
        }
        isLoadingUrl = true
        errorMessage = nil
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                let plans = try WorkoutImporter.parseAutoData(data, filenameHint: url.lastPathComponent)
                await MainActor.run {
                    previewPlans = plans
                    isLoadingUrl = false
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    previewPlans = []
                    isLoadingUrl = false
                }
            }
        }
    }

    private func handleFilePick(_ result: Result<[URL], Error>) {
        do {
            guard let url = try result.get().first else { return }
            loadLocalFile(url)
        } catch {
            errorMessage = error.localizedDescription
            previewPlans = []
        }
    }

    private func loadLocalFile(_ url: URL) {
        do {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)
            previewPlans = try WorkoutImporter.parseAutoData(data, filenameHint: url.lastPathComponent)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
            previewPlans = []
        }
    }
}
