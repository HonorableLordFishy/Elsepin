import SwiftUI

enum WelcomeComparisonPriority: String {
    case places, routes, pricing

    var summary: String {
        switch self {
        case .places: "Elsepin includes pins, folders and named areas."
        case .routes: "Elsepin includes custom routes and GPX."
        case .pricing: "The full Elsepin app is free."
        }
    }
}

struct WelcomeComparisonView: View {
    let priority: WelcomeComparisonPriority

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.elsepinVisualStyle) private var style
    @State private var showsAllFeatures = false
    @State private var showsSources = false

    private var accent: Color { ElsepinPalette.color(.accent, style: style) }
    private var ink: Color { ElsepinPalette.color(.text, style: style) }
    private var muted: Color { ElsepinPalette.color(.muted, style: style) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Compare location tools")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("welcome.comparison.title")
                Text(priority.summary)
                    .font(.subheadline)
                    .foregroundStyle(muted)
                    .accessibilityIdentifier("welcome.comparison.result." + priority.rawValue)
            }
            if typeSize >= .xxLarge {
                productHeaders(stacked: true)
                matrix(stacked: true)
            } else {
                ViewThatFits(in: .horizontal) {
                    VStack(spacing: 12) {
                        productHeaders(stacked: false)
                        matrix(stacked: false)
                    }
                    .frame(minWidth: 292)
                    VStack(spacing: 12) {
                        productHeaders(stacked: true)
                        matrix(stacked: true)
                    }
                }
            }
            sourceDetails
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func productHeaders(stacked: Bool) -> some View {
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 6))
        return layout {
            ForEach(ComparisonProduct.allCases) { product in
                productHeader(product, stacked: stacked)
            }
        }
    }

    private func productHeader(_ product: ComparisonProduct, stacked: Bool) -> some View {
        let featured = product == .elsepin
        let card = RoundedRectangle(cornerRadius: 16)
        return VStack(alignment: stacked ? .leading : .center, spacing: 5) {
            if !stacked { productMark(product) }
            HStack(spacing: 7) {
                if stacked { productMark(product) }
                Text(product.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(stacked ? nil : 1)
                    .minimumScaleFactor(0.72)
                    .accessibilityAddTraits(.isHeader)
            }
            Text(product.price)
                .font(.title2.bold())
                .monospacedDigit()
                .lineLimit(stacked ? nil : 1)
                .minimumScaleFactor(0.75)
                .foregroundStyle(featured ? accent : ink)
            Text(product.term)
                .font(.footnote)
                .foregroundStyle(muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(stacked ? .leading : .center)
        .frame(maxWidth: .infinity, alignment: stacked ? .leading : .center)
        .padding(.horizontal, stacked ? 14 : 5)
        .padding(.vertical, 11)
        .background {
            card.fill(ElsepinPalette.color(.surface, style: style))
            if featured { card.fill(accent.opacity(0.09)) }
        }
        .overlay {
            card.strokeBorder(featured ? accent.opacity(0.60) : ink.opacity(0.13))
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(product.name). \(product.spokenPrice)."))
        .accessibilityIdentifier("welcome.comparison." + product.rawValue)
    }

    @ViewBuilder private func productMark(_ product: ComparisonProduct) -> some View {
        if product == .elsepin {
            ElsepinAppIconPreview(selection: ElsepinIconSelection(), size: 22)
        } else {
            Image(systemName: product == .vanish ? "mappin" : "map")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(muted)
                .frame(width: 22, height: 22)
                .accessibilityHidden(true)
        }
    }

    private func matrix(stacked: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(ComparisonFeature.all.prefix(showsAllFeatures ? ComparisonFeature.all.count : 5)) { feature in
                featureRow(feature, stacked: stacked)
                Divider().padding(.horizontal, 12)
            }
            disclosure(showsAllFeatures ? "Show fewer features" : "See all features", expanded: showsAllFeatures,
                       id: "welcome.comparison.more") { showsAllFeatures.toggle() }
                .padding(.horizontal, 12)
        }
        .background(ElsepinPalette.color(.surface, style: style), in: RoundedRectangle(cornerRadius: 17))
        .overlay {
            RoundedRectangle(cornerRadius: 17).strokeBorder(ink.opacity(0.13))
                .allowsHitTesting(false)
        }
    }

    private func featureRow(_ feature: ComparisonFeature, stacked: Bool) -> some View {
        VStack(alignment: .leading, spacing: stacked ? 9 : 5) {
            Text(feature.title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(muted)
                .padding(.horizontal, 5)
            if stacked {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(ComparisonProduct.allCases) { product in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(product.name).font(.caption.weight(.semibold)).foregroundStyle(muted)
                            cell(feature[product], product: product)
                        }
                    }
                }
                .padding(.horizontal, 5)
            } else {
                HStack(alignment: .center, spacing: 6) {
                    ForEach(ComparisonProduct.allCases) { product in
                        cell(feature[product], product: product)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: 19)
                    }
                }
            }
        }
        .font(.subheadline)
        .padding(.horizontal, 7)
        .padding(.vertical, stacked ? 12 : 7)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: feature.spokenDescription))
        .accessibilityIdentifier("welcome.comparison.feature." + feature.id)
    }

    private func cell(_ value: String, product: ComparisonProduct) -> some View {
        Text(verbatim: value)
            .fontWeight(product == .elsepin ? .semibold : .regular)
            .foregroundStyle(product == .elsepin ? accent : ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var sourceDetails: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("USD prices checked December 10, 2026. Third-party signing costs may vary.")
                .font(.footnote)
                .foregroundStyle(muted)
            disclosure("Pricing and sources", expanded: showsSources,
                       id: "welcome.comparison.sources") { showsSources.toggle() }
            if showsSources {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Vanish Mobile includes a free test drive. Ghost Me also lists $14.95 billed monthly. Elsepin has no account or subscription.")
                    Text("“Unlisted” means the linked publisher pages do not specify support. Elsepin widgets and Live Activities depend on installation and signing support.")
                    VStack(alignment: .leading, spacing: 0) {
                        source("Vanish Mobile pricing", url: "https://getvanish.app/mobile", id: "vanish")
                        source("Vanish setup", url: "https://getvanish.app/iphone-location-spoofer-without-computer", id: "vanish-setup")
                        source("Vanish features", url: "https://getvanish.app/vanish-vs-imyfone", id: "vanish-features")
                        source("Ghost Me pricing", url: "https://www.getghostme.com/pricing", id: "ghost")
                        source("Ghost Me system requirements", url: "https://www.getghostme.com/pricing#requirements", id: "ghost-requirements")
                    }
                }
                .font(.footnote)
                .foregroundStyle(muted)
            }
        }
    }

    private func disclosure(_ title: String, expanded: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Text(title)
                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                    .font(.caption.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .font(.subheadline.weight(.semibold))
        }
        .buttonStyle(ElsepinActionStyle(kind: .row))
        .foregroundStyle(accent)
        .accessibilityValue(expanded ? "Expanded" : "Collapsed")
        .accessibilityIdentifier(id)
    }

    private func source(_ title: String, url: String, id: String) -> some View {
        Link(destination: URL(string: url)!) {
            HStack {
                Text(title)
                Spacer(minLength: 8)
                Image(systemName: "arrow.up.right").accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .foregroundStyle(accent)
        .accessibilityIdentifier("welcome.comparison.source." + id)
    }
}

private enum ComparisonProduct: String, CaseIterable, Identifiable {
    case vanish, ghost, elsepin

    var id: Self { self }

    var name: String {
        switch self {
        case .vanish: "Vanish Mobile"
        case .ghost: "Ghost Me"
        case .elsepin: "Elsepin"
        }
    }

    var price: String {
        switch self {
        case .vanish: "$74.99"
        case .ghost: "$69.95"
        case .elsepin: "$0"
        }
    }

    var term: String { self == .elsepin ? "Full app" : "Per year" }

    var spokenPrice: String {
        switch self {
        case .vanish: "74 dollars and 99 cents billed yearly"
        case .ghost: "69 dollars and 95 cents billed yearly"
        case .elsepin: "Zero dollars for the full app"
        }
    }
}

private struct ComparisonFeature: Identifiable {
    let id: String
    let title: String
    let vanish: String
    let ghost: String
    let elsepin: String

    subscript(product: ComparisonProduct) -> String {
        switch product {
        case .vanish: vanish
        case .ghost: ghost
        case .elsepin: elsepin
        }
    }

    var spokenDescription: String {
        ([title] + ComparisonProduct.allCases.map { "\($0.name), \(self[$0])" }).joined(separator: ". ")
    }

    static let all: [Self] = [
        .init(id: "setup", title: "First-time setup", vanish: "Mac or PC", ghost: "Mac or PC", elsepin: "Sideload & pair"),
        .init(id: "daily", title: "Location controls", vanish: "iPhone", ghost: "Mac or PC", elsepin: "iPhone"),
        .init(id: "pin", title: "Location changes on the listed plan", vanish: "Unlimited", ghost: "Unlimited", elsepin: "Unlimited"),
        .init(id: "places", title: "Saved places", vanish: "Bookmarks", ghost: "Bookmarks", elsepin: "Pins & folders"),
        .init(id: "routes", title: "Route planning", vanish: "Road routes", ghost: "Multi-stop", elsepin: "Stops & drawing"),
        .init(id: "gpx", title: "GPX routes", vanish: "Unlisted", ghost: "Unlisted", elsepin: "Import & export"),
        .init(id: "joystick", title: "Manual steering", vanish: "Unlisted", ghost: "Unlisted", elsepin: "Joystick"),
        .init(id: "widgets", title: "Saved-place widgets", vanish: "Unlisted", ghost: "Unlisted", elsepin: "Included"),
        .init(id: "activity", title: "Live Activities", vanish: "Unlisted", ghost: "Unlisted", elsepin: "Included")
    ]
}
