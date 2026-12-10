import SwiftUI

enum WelcomeComparisonPriority: String {
    case places, routes, pricing

    var summary: String {
        switch self {
        case .places: "Save your favorite places and put them on your Home Screen."
        case .routes: "Plan your own routes, import GPX files and follow a trip from your Lock Screen."
        case .pricing: "Use every Elsepin feature without an account or subscription."
        }
    }
}

struct WelcomeComparisonView: View {
    let priority: WelcomeComparisonPriority

    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var sourcesExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 8) {
                Text("The full app is free.")
                    .font(.largeTitle.weight(.bold))
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("welcome.comparison.title")
                Text(priority.summary)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("welcome.comparison.result." + priority.rawValue)
            }

            if typeSize >= .xxLarge {
                stackedOffers
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 5) {
                        ForEach(ComparisonOffer.allCases) { offer in
                            offerColumn(offer, stacked: false)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minWidth: 295)
                    stackedOffers
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Also included in Elsepin")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Label("Home Screen shortcuts to saved places", systemImage: "widget.small")
                Label("Live Activities on your Lock Screen", systemImage: "iphone")
                Label("Library backups you can export", systemImage: "square.and.arrow.up")
            }
            .font(.subheadline)

            Divider()
            VStack(alignment: .leading, spacing: 2) {
                Text("US prices for three months of iPhone access, checked December 10, 2026. Offers can change.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                DisclosureGroup(isExpanded: $sourcesExpanded) {
                    VStack(alignment: .leading, spacing: 0) {
                        source("iMyFone AnyTo · SVIP for one iPhone", url: ComparisonOffer.anyToSource)
                        source("Tenorshare iAnyGo · one-device iOS plan", url: ComparisonOffer.iAnyGoSource)
                    }
                } label: {
                    Text("See plans and sources")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .accessibilityIdentifier("welcome.comparison.sources")
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var stackedOffers: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach([ComparisonOffer.elsepin, .anyto, .ianygo]) { offer in
                offerColumn(offer, stacked: true)
            }
        }
    }

    private func offerColumn(_ offer: ComparisonOffer, stacked: Bool) -> some View {
        let featured = offer == .elsepin
        let shape = RoundedRectangle(cornerRadius: 17, style: .continuous)
        return VStack(alignment: .leading, spacing: 0) {
            Text(offer.name).font(.subheadline.weight(.semibold))
            Text(offer.price)
                .font(featured ? .largeTitle.bold() : .title3.bold())
                .monospacedDigit()
                .frame(minHeight: 45, alignment: .bottomLeading)
            Text(featured ? "Full app" : "3 months")
                .font(.footnote)
                .foregroundStyle(featured ? Color.white.opacity(0.85) : Color.secondary)

            Rectangle()
                .fill(featured ? Color.white.opacity(0.30) : Color.primary.opacity(0.16))
                .frame(height: 1)
                .padding(.vertical, 14)

            VStack(alignment: .leading, spacing: 9) {
                ForEach(offer.features, id: \.self) { feature in
                    Text(feature).font(.footnote)
                }
            }
        }
        .padding(.horizontal, stacked ? 16 : 10)
        .padding(.vertical, 16)
        .frame(minWidth: 0, maxWidth: .infinity, maxHeight: stacked ? nil : .infinity, alignment: .topLeading)
        .foregroundStyle(featured ? Color.white : Color.primary)
        .background {
            if featured {
                shape.fill(Color(red: 0.14, green: 0.10, blue: 0.23))
            } else {
                shape.fill(Color.primary.opacity(0.055))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: offer.spokenDescription))
        .accessibilityIdentifier("welcome.comparison." + offer.rawValue)
    }

    private func source(_ title: String, url: URL) -> some View {
        Link(destination: url) {
            HStack {
                Text(title)
                Spacer(minLength: 8)
                Image(systemName: "arrow.up.right").accessibilityHidden(true)
            }
            .font(.footnote)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
    }
}

private enum ComparisonOffer: String, CaseIterable, Identifiable {
    case anyto, elsepin, ianygo
    var id: Self { self }

    // Compare the same published billing interval for a plan that includes
    // on-device iOS access. AnyTo's cheaper desktop plan is a different edition.
    static let anyToSource = URL(string: "https://anyto.imyfone.com/buy/")!
    static let iAnyGoSource = URL(string: "https://www.tenorshare.com/purchase/buy-ianygo-ios-app.html")!

    var name: String {
        switch self {
        case .anyto: "AnyTo"
        case .elsepin: "Elsepin"
        case .ianygo: "iAnyGo"
        }
    }

    var price: String { self == .elsepin ? "$0" : "$39.99" }

    var features: [String] {
        switch self {
        case .anyto: ["Saved places", "Multi-stop routes", "GPX import"]
        case .elsepin: ["Saved places", "Route planner", "GPX import"]
        case .ianygo: ["Set location", "Route planner", "Joystick"]
        }
    }

    var spokenDescription: String {
        let cost = self == .elsepin ? "Free, full app." : "39 dollars and 99 cents for three months."
        return "\(name). \(cost) \(features.joined(separator: ", "))."
    }
}
