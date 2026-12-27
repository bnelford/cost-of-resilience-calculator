import SwiftUI

struct ComponentEditor: View {
    let id: Component.ID

    @Environment(ScenarioStore.self) private var store

    var body: some View {
        if let component = store[id] {
            form(Binding(get: { store[id] ?? component }, set: { store[id] = $0 }))
        } else {
            ContentUnavailableView("Component removed", systemImage: "trash")
        }
    }

    private func form(_ component: Binding<Component>) -> some View {
        Form {
            Section {
                TextField("Name", text: component.name)
                NumberField(
                    title: "Availability (%)",
                    spokenTitle: "Availability per instance, percent",
                    value: Binding(
                        get: { component.wrappedValue.availability * 100 },
                        set: { component.wrappedValue.availability = $0 / 100 }
                    ),
                    range: 50...99.99999,
                    maxFractionDigits: 5
                )
                NumberField(
                    title: "Hourly cost ($)",
                    spokenTitle: "Hourly cost per instance, dollars",
                    value: component.hourlyCost,
                    range: 0...1_000_000
                )
            } header: {
                Text("Per instance")
            }
            .listRowBackground(Color.brandCard)

            Section("Redundancy") {
                ReplicaStepper(replicas: component.replicas)
                LabeledContent("Effective availability", value: Format.availability(component.wrappedValue.effectiveAvailability))
                LabeledContent("Monthly spend", value: Format.money(component.wrappedValue.monthlyCost))
            }
            .listRowBackground(Color.brandCard)

            if let sku = component.wrappedValue.sku {
                Section {
                    Button("Use \(store.scenario.provider.label) catalog values") {
                        component.wrappedValue.applyCatalogPrice(from: store.scenario.provider)
                    }
                } footer: {
                    Text("\(sku.entry.label). Resets availability and hourly cost.")
                }
                .listRowBackground(Color.brandCard)
            }
        }
        .scrollContentBackground(.hidden)
        .background { Color.brandBackground.ignoresSafeArea() }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(component.wrappedValue.name.isEmpty ? "Component" : component.wrappedValue.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
