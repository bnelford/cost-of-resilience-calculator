import SwiftUI

struct ComponentRow: View {
    @Binding var component: Component
    let onEdit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button(action: onEdit) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(component.name.isEmpty ? "Unnamed" : component.name)
                            .font(.headline)
                            .foregroundStyle(.white)
                        Text("\(Format.availability(component.effectiveAvailability)) · \(Format.money(component.monthlyCost))/mo")
                            .font(.subheadline)
                            .monospacedDigit()
                            .foregroundStyle(Color.brandMuted)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.brandMuted)
                        .accessibilityHidden(true)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Edit component")

            ReplicaStepper(replicas: $component.replicas)
        }
        .padding(.vertical, 4)
    }
}

struct ReplicaStepper: View {
    @Binding var replicas: Int

    var body: some View {
        Stepper(value: $replicas, in: Component.replicaRange) {
            VStack(alignment: .leading, spacing: 6) {
                Text("\(replicas) \(replicas == 1 ? "replica" : "replicas")")
                    .font(.subheadline)
                    .monospacedDigit()
                HStack(spacing: 4) {
                    ForEach(0..<min(replicas, 12), id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(LinearGradient(
                                colors: [.brandMint, .brandBlue],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ))
                            .frame(width: 10, height: 10)
                    }
                }
                .accessibilityHidden(true)
            }
        }
        .sensoryFeedback(.selection, trigger: replicas)
    }
}
