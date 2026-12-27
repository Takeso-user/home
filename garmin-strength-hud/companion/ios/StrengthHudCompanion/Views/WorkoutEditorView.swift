import StrengthHudCore
import SwiftUI

struct WorkoutEditorView: View {

    @State private var plan: WorkoutPlan
    @ObservedObject var store: WorkoutStore
    let onSave: (WorkoutPlan) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var showLibrary = false
    @State private var editingExerciseIndex: Int? = nil
    @State private var previewExercise: PlannedExercise? = nil

    init(plan: WorkoutPlan, store: WorkoutStore, onSave: @escaping (WorkoutPlan) -> Void) {
        _plan = State(initialValue: plan)
        self.store = store
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            List {
                PlanNameSection(title: $plan.title)
                PlanTimersSection(
                    warmupSec: $plan.warmupSec,
                    transitionRestSec: $plan.transitionRestSec,
                    cooldownSec: $plan.cooldownSec
                )
                PlanExercisesSection(
                    exercises: $plan.exercises,
                    store: store,
                    onEditExercise: { idx in editingExerciseIndex = idx },
                    onPreviewExercise: { ex in previewExercise = ex },
                    onAddExercise: { showLibrary = true }
                )
            }
            .listStyle(.insetGrouped)
            .navigationTitle(LocalizedStringKey("editor.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(LocalizedStringKey("editor.cancel")) { dismiss() }
                        .accessibilityIdentifier("editor_cancel_button")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(LocalizedStringKey("editor.save")) {
                        onSave(plan)
                        dismiss()
                    }
                    .disabled(plan.title.trimmingCharacters(in: .whitespaces).isEmpty)
                    .accessibilityIdentifier("editor_save_button")
                }
            }
            .sheet(isPresented: $showLibrary) {
                ExerciseLibrarySheet(store: store) { cat in
                    let lang = store.appLanguage.resolvedCode
                    let newEx = PlannedExercise(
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
                    plan.exercises.append(newEx)
                }
            }
            .sheet(isPresented: Binding(
                get: { editingExerciseIndex != nil },
                set: { if !$0 { editingExerciseIndex = nil } }
            )) {
                if let idx = editingExerciseIndex, plan.exercises.indices.contains(idx) {
                    ExerciseDetailEditorSheet(
                        exercise: $plan.exercises[idx],
                        unitPref: store.unitPref,
                        lang: store.appLanguage.resolvedCode
                    )
                }
            }
            .sheet(item: $previewExercise) { ex in
                ExercisePreviewSheet(
                    exerciseId: ex.exerciseId,
                    title: ex.name,
                    groupLabel: ex.group,
                    lang: store.appLanguage.resolvedCode
                )
            }
        }
    }
}

private struct PlanNameSection: View {
    @Binding var title: String

    var body: some View {
        Section(LocalizedStringKey("editor.plan_name")) {
            TextField(LocalizedStringKey("editor.plan_name"), text: $title)
                .accessibilityIdentifier("editor_title_field")
        }
    }
}

private struct PlanTimersSection: View {
    @Binding var warmupSec: Int
    @Binding var transitionRestSec: Int
    @Binding var cooldownSec: Int

    var body: some View {
        Section(LocalizedStringKey("editor.timers")) {
            HStack {
                Text("\(NSLocalizedString("editor.warmup", comment: "")): \(warmupSec / 60)")
                Spacer()
                Stepper("", value: Binding(get: { warmupSec / 60 }, set: { warmupSec = $0 * 60 }), in: 0...30)
                    .labelsHidden()
                    .accessibilityIdentifier("editor_warmup_stepper")
            }
            HStack {
                Text("\(NSLocalizedString("editor.transition", comment: "")): \(transitionRestSec)")
                Spacer()
                Stepper("", value: $transitionRestSec, in: 0...300, step: 15)
                    .labelsHidden()
                    .accessibilityIdentifier("editor_transition_stepper")
            }
            HStack {
                Text("\(NSLocalizedString("editor.cooldown", comment: "")): \(cooldownSec / 60)")
                Spacer()
                Stepper("", value: Binding(get: { cooldownSec / 60 }, set: { cooldownSec = $0 * 60 }), in: 0...30)
                    .labelsHidden()
                    .accessibilityIdentifier("editor_cooldown_stepper")
            }
        }
    }
}

private struct PlanExercisesSection: View {
    @Binding var exercises: [PlannedExercise]
    @ObservedObject var store: WorkoutStore
    let onEditExercise: (Int) -> Void
    let onPreviewExercise: (PlannedExercise) -> Void
    let onAddExercise: () -> Void

    var body: some View {
        Section(LocalizedStringKey("editor.exercises")) {
            ForEach(Array(exercises.enumerated()), id: \.element.id) { idx, ex in
                HStack(spacing: 10) {
                    Button {
                        onPreviewExercise(ex)
                    } label: {
                        ExerciseThumbnailView(exerciseId: ex.exerciseId, fallbackGroup: ex.group, size: 48)
                    }
                    .buttonStyle(.plain)

                    Button {
                        onEditExercise(idx)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text(ex.name)
                                        .font(.headline)
                                        .foregroundColor(.white)
                                    if !ex.supersetId.isEmpty {
                                        TagBadge(text: "SS \(ex.supersetId)", color: .purple)
                                    }
                                    if ex.warmupSets > 0 {
                                        TagBadge(text: "+\(ex.warmupSets) WU", color: .blue)
                                    }
                                }
                                let goal = ex.timed ? "\(ex.sets)x\(ex.targetSec)s" : "\(ex.sets)x\(ex.reps)"
                                let w = store.unitPref.formatWeight(ex.weightKg, isBodyweight: ex.bodyweight, lang: store.appLanguage.resolvedCode)
                                Text("\(goal) · \(w) · Rest \(ex.restSec)s")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("editor_exercise_row_\(idx)")
                }
            }
            .onDelete { offsets in
                exercises.remove(atOffsets: offsets)
            }
            .onMove { src, dst in
                exercises.move(fromOffsets: src, toOffset: dst)
            }

            Button(action: onAddExercise) {
                Label(LocalizedStringKey("editor.add_exercise"), systemImage: "plus.circle.fill")
                    .foregroundColor(.green)
            }
            .accessibilityIdentifier("editor_add_exercise_button")
        }
    }
}

private struct ExerciseDetailEditorSheet: View {
    @Binding var exercise: PlannedExercise
    let unitPref: WeightUnitPref
    let lang: String
    @Environment(\.dismiss) private var dismiss
    @State private var showVisualPreview = false

    private let supersetOptions = ["", "A", "B", "C", "D"]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button {
                        showVisualPreview = true
                    } label: {
                        HStack(spacing: 12) {
                            ExerciseThumbnailView(exerciseId: exercise.exerciseId, fallbackGroup: exercise.group, size: 68)
                            MuscleMapView(
                                profile: ExerciseMuscleDatabase.profile(for: exercise.exerciseId, fallbackGroup: exercise.group),
                                lang: lang,
                                showLabels: false
                            )
                            .frame(width: 68, height: 68)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(exercise.name)
                                    .font(.headline)
                                    .foregroundColor(.white)
                                Text(exercise.group)
                                    .font(.caption)
                                    .foregroundColor(.cyan)
                            }
                            Spacer()
                            Image(systemName: "info.circle")
                                .foregroundColor(.cyan)
                        }
                    }
                    .buttonStyle(.plain)
                    TextField("Name", text: $exercise.name)
                }

                Section {
                    Stepper("\(NSLocalizedString("editor.working_sets", comment: "")): \(exercise.sets)", value: $exercise.sets, in: 1...20)
                    Stepper("\(NSLocalizedString("editor.warmup_sets", comment: "")): \(exercise.warmupSets)", value: $exercise.warmupSets, in: 0...5)

                    Toggle(LocalizedStringKey("editor.timed"), isOn: $exercise.timed)

                    if exercise.timed {
                        Stepper(
                            "\(NSLocalizedString("editor.target_sec", comment: "")): \(exercise.targetSec)s",
                            value: $exercise.targetSec,
                            in: 10...300,
                            step: 5
                        )
                    } else {
                        Stepper("\(NSLocalizedString("editor.target_reps", comment: "")): \(exercise.reps)", value: $exercise.reps, in: 1...100)
                    }

                    Stepper("\(NSLocalizedString("editor.rest_sec", comment: "")): \(exercise.restSec)s", value: $exercise.restSec, in: 15...600, step: 15)
                }

                Section {
                    Toggle(LocalizedStringKey("editor.bodyweight"), isOn: $exercise.bodyweight)
                    if !exercise.bodyweight {
                        let step = unitPref.isImperial ? 5.0 : 2.5
                        let displayWeight = unitPref.kgToDisplay(exercise.weightKg)
                        Stepper(
                            "\(NSLocalizedString("editor.weight", comment: "")): \(unitPref.formatWeight(exercise.weightKg, isBodyweight: false))",
                            value: Binding(
                                get: { displayWeight },
                                set: { exercise.weightKg = unitPref.displayToKg(max(0, $0)) }
                            ),
                            in: 0...500,
                            step: step
                        )
                    }
                    Toggle(LocalizedStringKey("editor.unilateral"), isOn: $exercise.unilateral)
                }

                Section(LocalizedStringKey("editor.superset")) {
                    Picker(LocalizedStringKey("editor.superset"), selection: $exercise.supersetId) {
                        ForEach(supersetOptions, id: \.self) { opt in
                            Text(opt.isEmpty ? NSLocalizedString("editor.superset_none", comment: "") : "SS \(opt)")
                                .tag(opt)
                        }
                    }
                    .pickerStyle(.segmented)
                }
            }
            .navigationTitle(exercise.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(LocalizedStringKey("editor.done")) { dismiss() }
                }
            }
            .sheet(isPresented: $showVisualPreview) {
                ExercisePreviewSheet(
                    exerciseId: exercise.exerciseId,
                    title: exercise.name,
                    groupLabel: exercise.group,
                    lang: lang
                )
            }
        }
    }
}

private struct ExerciseLibrarySheet: View {
    @ObservedObject var store: WorkoutStore
    let onSelect: (CatalogExercise) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var selectedGroup: MuscleGroup? = nil
    @State private var showCreateCustom = false
    @State private var previewCatalogItem: CatalogExercise? = nil

    private var filtered: [CatalogExercise] {
        let lang = store.appLanguage.resolvedCode
        return store.allCatalogExercises.filter { ex in
            if let g = selectedGroup, ex.group != g { return false }
            if searchText.isEmpty { return true }
            let q = searchText.lowercased()
            return ex.localizedName(lang: lang).lowercased().contains(q)
                || ex.name.lowercased().contains(q)
        }
    }

    var body: some View {
        let lang = store.appLanguage.resolvedCode
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        FilterChip(title: NSLocalizedString("library.all", comment: ""), isSelected: selectedGroup == nil) {
                            selectedGroup = nil
                        }
                        ForEach(MuscleGroup.allCases) { grp in
                            FilterChip(title: grp.localizedName(lang: lang), isSelected: selectedGroup == grp) {
                                selectedGroup = grp
                            }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                }

                List(filtered) { ex in
                    HStack(spacing: 10) {
                        Button {
                            onSelect(ex)
                            dismiss()
                        } label: {
                            HStack(spacing: 10) {
                                ExerciseThumbnailView(exerciseId: ex.id, fallbackGroup: ex.group.rawValue, size: 52)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(ex.localizedName(lang: lang))
                                        .font(.body)
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                    HStack(spacing: 4) {
                                        Text(ex.group.localizedName(lang: lang))
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                        if ex.timed { TagBadge(text: "\(ex.targetSec)s", color: .orange) }
                                        if ex.unilateral { TagBadge(text: "1-ARM", color: .cyan) }
                                        if ex.bodyweight { TagBadge(text: "BW", color: .green) }
                                    }
                                }
                                Spacer(minLength: 4)
                                MuscleMapView(
                                    profile: ExerciseMuscleDatabase.profile(for: ex.id, fallbackGroup: ex.group.rawValue),
                                    lang: lang,
                                    showLabels: false
                                )
                                .frame(width: 44, height: 46)
                            }
                        }
                        .buttonStyle(.plain)

                        Button {
                            previewCatalogItem = ex
                        } label: {
                            Image(systemName: "info.circle")
                                .font(.title3)
                                .foregroundColor(.cyan)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .listStyle(.plain)
            }
            .searchable(text: $searchText, prompt: Text(LocalizedStringKey("library.search")))
            .navigationTitle(LocalizedStringKey("library.title"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(LocalizedStringKey("editor.cancel")) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showCreateCustom = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showCreateCustom) {
                CustomExerciseSheet(store: store) { created in
                    onSelect(created)
                    dismiss()
                }
            }
            .sheet(item: $previewCatalogItem) { ex in
                ExercisePreviewSheet(
                    exerciseId: ex.id,
                    title: ex.localizedName(lang: lang),
                    groupLabel: ex.group.localizedName(lang: lang),
                    lang: lang,
                    onAdd: {
                        onSelect(ex)
                        dismiss()
                    }
                )
            }
        }
    }
}

private struct FilterChip: View {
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
    }
}

private struct CustomExerciseSheet: View {
    @ObservedObject var store: WorkoutStore
    let onCreated: (CatalogExercise) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var group: MuscleGroup = .chest
    @State private var weightDisplay = 20.0
    @State private var bodyweight = false
    @State private var unilateral = false
    @State private var timed = false
    @State private var targetSec = 45

    var body: some View {
        let lang = store.appLanguage.resolvedCode
        NavigationStack {
            Form {
                TextField(LocalizedStringKey("library.custom_name"), text: $name)
                Picker(LocalizedStringKey("library.custom_group"), selection: $group) {
                    ForEach(MuscleGroup.allCases) { g in
                        Text(g.localizedName(lang: lang)).tag(g)
                    }
                }
                Toggle(LocalizedStringKey("editor.bodyweight"), isOn: $bodyweight)
                if !bodyweight {
                    Stepper("\(NSLocalizedString("editor.weight", comment: "")): \(Int(weightDisplay)) \(store.unitPref.unitLabel)", value: $weightDisplay, in: 0...400, step: store.unitPref.isImperial ? 5 : 2.5)
                }
                Toggle(LocalizedStringKey("editor.unilateral"), isOn: $unilateral)
                Toggle(LocalizedStringKey("editor.timed"), isOn: $timed)
                if timed {
                    Stepper("\(NSLocalizedString("editor.target_sec", comment: "")): \(targetSec)s", value: $targetSec, in: 10...300, step: 5)
                }
            }
            .navigationTitle(LocalizedStringKey("library.custom_new"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(LocalizedStringKey("editor.cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(LocalizedStringKey("library.create_add")) {
                        let ex = CatalogExercise(
                            id: "cust_\(Int(Date().timeIntervalSince1970))",
                            name: name.trimmingCharacters(in: .whitespaces),
                            group: group,
                            defaultWeightKg: bodyweight ? 0 : store.unitPref.displayToKg(weightDisplay),
                            unilateral: unilateral,
                            bodyweight: bodyweight,
                            timed: timed,
                            targetSec: timed ? targetSec : 0,
                            isCustom: true
                        )
                        store.addCustomExercise(ex)
                        onCreated(ex)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
