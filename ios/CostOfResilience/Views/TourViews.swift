import SwiftUI

struct TourCard: View {
    let step: TourStep

    @Environment(Tour.self) private var tour
    @AccessibilityFocusState private var titleFocused: Bool

    private var isLast: Bool { step == TourStep.allCases.last }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(step.rawValue + 1) of \(TourStep.allCases.count)")
                .font(.caption)
                .foregroundStyle(Color.brandMuted)
            Text(step.title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($titleFocused)
                .accessibilityIdentifier("tour-title")
            Text(step.message)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                if !isLast {
                    Button("Skip tour") { tour.end() }
                        .foregroundStyle(Color.brandMuted)
                }
                Spacer()
                Button(isLast ? "Get started" : "Next") { tour.next() }
                    .buttonStyle(.borderedProminent)
                    .foregroundStyle(Color.brandBackground)
                    .fontWeight(.semibold)
            }
            .padding(.top, 4)
        }
        .padding()
        .frame(maxWidth: 520, alignment: .leading)
        .background(Color.brandCard, in: .rect(cornerRadius: 20))
        .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(Color.brandMint.opacity(0.6)) }
        .shadow(color: .black.opacity(0.4), radius: 16, y: 6)
        .padding(.horizontal)
        .padding(.bottom, 8)
        // Past this size the card would cover the controls it describes.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .onChange(of: step, initial: true) { titleFocused = true }
    }
}

extension View {
    func dimmedByTour(_ tour: Tour, unless part: TourStep?) -> some View {
        opacity(tour.dims(part) ? 0.3 : 1)
            .animation(.easeInOut(duration: 0.25), value: tour.step)
    }
}
