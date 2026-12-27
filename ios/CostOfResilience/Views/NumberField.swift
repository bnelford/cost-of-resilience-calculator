import SwiftUI

/// A labeled row with a decimal field that updates its value as you type.
///
/// Out-of-range input is held back while editing (typing "99.9" passes through "9") and clamped
/// when editing ends.
struct NumberField: View {
    let title: String
    let spokenTitle: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var maxFractionDigits = 4

    @State private var text = ""
    @State private var selection: TextSelection?
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack {
            Text(title)
                .accessibilityHidden(true)
                .layoutPriority(1)
            TextField("", text: $text, selection: $selection)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .foregroundStyle(Color.brandMint)
                .focused($isFocused)
                .accessibilityLabel(spokenTitle)
                .frame(minWidth: 80)
        }
        .contentShape(.rect)
        .onTapGesture { isFocused = true }
        .onAppear { text = formatted(value) }
        .onChange(of: text) {
            guard isFocused, let parsed, range.contains(parsed) else { return }
            value = parsed
        }
        .onChange(of: value) {
            if !isFocused { text = formatted(value) }
        }
        .onChange(of: isFocused) {
            guard !isFocused else {
                // Select everything so typing replaces the value. Deferred because the tap that
                // gave focus places the cursor afterwards.
                Task {
                    try? await Task.sleep(for: .milliseconds(50))
                    guard isFocused, !text.isEmpty else { return }
                    selection = TextSelection(range: text.startIndex..<text.endIndex)
                }
                return
            }
            selection = nil
            if let parsed, !range.contains(parsed) {
                value = min(max(parsed, range.lowerBound), range.upperBound)
            }
            text = formatted(value)
        }
        .toolbar {
            if isFocused {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { isFocused = false }
                }
            }
        }
    }

    private var parsed: Double? {
        try? Double(text, format: .number)
    }

    private func formatted(_ value: Double) -> String {
        value.formatted(.number.grouping(.never).precision(.fractionLength(0...maxFractionDigits)))
    }
}
