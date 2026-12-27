import SwiftUI

struct ScenarioView: View {
    enum ResultsPlacement { case pinned, inline, none }

    let resultsPlacement: ResultsPlacement

    @Environment(ScenarioStore.self) private var store
    @State private var editing: Component.ID?

    var body: some View {
        @Bindable var store = store

        List {
            if resultsPlacement == .inline {
                Section { ResultsPanel() }
                    .listRowBackground(Color.brandCard)
            }
            goals
            components
            assumptions
        }
        .scrollContentBackground(.hidden)
        .background { Color.brandBackground.ignoresSafeArea() }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .top, spacing: 0) {
            if resultsPlacement == .pinned {
                ResultsPanel()
                    .padding()
                    .background(Color.brandCard, in: .rect(cornerRadius: 20))
                    .padding(.horizontal)
                    .padding(.bottom, 8)
                    .background(Color.brandBackground)
            }
        }
        .navigationTitle("Cost of Resilience")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $editing) { ComponentEditor(id: $0) }
        .toolbar { toolbar }
        .sensoryFeedback(.success, trigger: store.optimizerNote) { _, note in note != nil }
    }

    private var goals: some View {
        @Bindable var store = store

        return Section("Goal") {
            Picker("Target availability", selection: $store.scenario.target) {
                ForEach(SLO.allCases) { Text($0.label).tag($0) }
            }
            NumberField(
                title: "Downtime impact ($/min)",
                spokenTitle: "Downtime impact in dollars per minute",
                value: $store.scenario.impactPerMinute,
                range: 0...1_000_000_000,
                maxFractionDigits: 2
            )
            Picker("Period", selection: $store.scenario.period) {
                ForEach(Period.allCases) { Text($0.label).tag($0) }
            }
            Picker("Cloud prices", selection: Binding(
                get: { store.scenario.provider },
                set: { store.scenario.setProvider($0) }
            )) {
                ForEach(CloudProvider.allCases) { Text($0.label).tag($0) }
            }
        }
        .listRowBackground(Color.brandCard)
    }

    private var components: some View {
        @Bindable var store = store

        return Section {
            ForEach($store.scenario.components) { $component in
                ComponentRow(component: $component) { editing = component.id }
            }
            .onDelete { store.scenario.components.remove(atOffsets: $0) }
            .onMove { store.scenario.components.move(fromOffsets: $0, toOffset: $1) }

            if store.scenario.components.isEmpty {
                Text("No components yet. Use + to add one or start from a preset.")
                    .foregroundStyle(Color.brandMuted)
            }
        } header: {
            Text("Service path")
        } footer: {
            Text("Every component must be up for the service to be up. Swipe to delete, touch and hold to reorder.")
        }
        .listRowBackground(Color.brandCard)
    }

    private var assumptions: some View {
        Section {
            DisclosureGroup("Assumptions") {
                Text("Replicas fail independently and fail over instantly, with no partial degradation. Real systems share zones, deploys and config, so these results are optimistic. Catalog prices are illustrative on-demand rates, not live quotes.")
                    .font(.footnote)
                    .foregroundStyle(Color.brandMuted)
            }
        }
        .listRowBackground(Color.brandCard)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if store.canUndo {
            ToolbarItem(placement: .topBarLeading) {
                Button("Undo", systemImage: "arrow.uturn.backward") { store.undo() }
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu("Add", systemImage: "plus") {
                Section("Catalog") {
                    ForEach(SKU.allCases) { sku in
                        Button(sku.entry.label) { store.add(sku) }
                    }
                }
                Button("Custom component", systemImage: "square.and.pencil") { editing = store.addCustom() }
                Menu("Replace with preset", systemImage: "square.stack.3d.up") {
                    ForEach(Preset.allCases) { preset in
                        Button(preset.label) { store.apply(preset) }
                    }
                }
            }
        }
        ToolbarItem(placement: .bottomBar) {
            // Text only: the system collapses a toolbar Label to its icon.
            Button(store.isOptimizing ? "Optimizing…" : "Optimize mix") {
                Task { await store.optimize() }
            }
            .fontWeight(.semibold)
            .disabled(store.isOptimizing || store.scenario.components.isEmpty)
            .accessibilityHint("Finds the cheapest replica counts, from 1 to 6 each, that meet your target")
        }
    }
}
