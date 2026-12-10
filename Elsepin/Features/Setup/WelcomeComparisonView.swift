import SwiftUI

enum WelcomeComparisonPriority: String {
    case places, routes, pricing

    var summary: String {
        switch self {
        case .places: "Pins & folders"
        case .routes: "Routes & GPX"
        case .pricing: "No subscription"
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

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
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

            VStack(alignment: .leading, spacing: 0) {
                if typeSize >= .xxLarge {
                    matrix(stacked: true)
                } else {
                    ViewThatFits(in: .horizontal) {
                        matrix(stacked: false).frame(minWidth: 280)
                        matrix(stacked: true)
                    }
                }

                Button {
                    showsAllFeatures.toggle()
                } label: {
                    HStack(spacing: 8) {
                        Text(showsAllFeatures ? "Show fewer features" : "See all \(ComparisonFeature.all.count) features")
                        Image(systemName: showsAllFeatures ? "chevron.up" : "chevron.down")
                            .font(.footnote.weight(.semibold))
                            .accessibilityHidden(true)
                    }
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(accent)
                .accessibilityValue(showsAllFeatures ? "Expanded" : "Collapsed")
                .accessibilityIdentifier("welcome.comparison.more")
            }
            .background(ElsepinPalette.color(.surface, style: style),
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                    .allowsHitTesting(false)
            }

            sourceDetails
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func matrix(stacked: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            let layout = stacked
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(alignment: .top, spacing: 4))
            layout {
                ForEach(ComparisonProduct.allCases) { product in
                    productHeader(product, stacked: stacked)
                }
            }
            .padding(6)

            ForEach(ComparisonFeature.all.prefix(showsAllFeatures ? ComparisonFeature.all.count : 5)) { feature in
                Divider()
                VStack(alignment: .leading, spacing: stacked ? 8 : 4) {
                    Text(feature.title)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 10)
                    if stacked {
                        VStack(alignment: .leading, spacing: 5) {
                            ForEach(ComparisonProduct.allCases) { product in
                                LabeledContent(product.name) {
                                    cell(feature[product], product: product)
                                }
                            }
                        }
                        .padding(.horizontal, 10)
                    } else {
                        HStack(alignment: .center, spacing: 4) {
                            ForEach(ComparisonProduct.allCases) { product in
                                cell(feature[product], product: product)
                                    .multilineTextAlignment(.center)
                                    .frame(maxWidth: .infinity, minHeight: 22)
                            }
                        }
                    }
                }
                .font(.subheadline)
                .padding(.horizontal, 6)
                .padding(.vertical, 8)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: feature.spokenDescription))
                .accessibilityIdentifier("welcome.comparison.feature." + feature.id)
            }
            Divider()
        }
    }

    private func productHeader(_ product: ComparisonProduct, stacked: Bool) -> some View {
        let featured = product == .elsepin
        return VStack(alignment: stacked ? .leading : .center, spacing: 1) {
            Text(product.name).font(.subheadline.weight(.semibold))
            Text(product.price)
                .font(featured ? .title.bold() : .title3.weight(.semibold))
                .monospacedDigit()
                .frame(minHeight: 37, alignment: .bottom)
            Text(product.term)
                .font(.footnote)
                .multilineTextAlignment(stacked ? .leading : .center)
        }
        .frame(maxWidth: .infinity, alignment: stacked ? .leading : .center)
        .padding(.horizontal, stacked ? 12 : 2)
        .padding(.vertical, 10)
        .foregroundStyle(featured ? ElsepinPalette.color(.onAccent, style: style) : Color.primary)
        .background {
            if featured {
                RoundedRectangle(cornerRadius: 13, style: .continuous).fill(accent)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(product.name). \(product.spokenPrice)."))
        .accessibilityIdentifier("welcome.comparison." + product.rawValue)
    }

    private func cell(_ value: String, product: ComparisonProduct) -> some View {
        Text(verbatim: value)
            .fontWeight(product == .elsepin ? .semibold : .regular)
            .foregroundStyle(product == .elsepin ? accent : Color.primary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var sourceDetails: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("US offers, December 10, 2026. GeoPort also offers a free tier with timed sessions. The PRO price shown covers two devices.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button {
                showsSources.toggle()
            } label: {
                HStack(spacing: 8) {
                    Text("Prices, setup and sources")
                    Image(systemName: showsSources ? "chevron.up" : "chevron.down")
                        .font(.footnote.weight(.semibold)).accessibilityHidden(true)
                }
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(accent)
            .accessibilityValue(showsSources ? "Expanded" : "Collapsed")
            .accessibilityIdentifier("welcome.comparison.sources")
            if showsSources {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Vanish’s US mobile guide describes a one-time desktop install. Elsepin and GeoPort can connect on-device on supported iOS 27 installations. Earlier systems use a computer for the initial connection. Elsepin requires sideloading. Third-party signing costs vary.")
                    Text("“Unlisted” means the publisher’s linked pages don’t specify support. Elsepin widgets and Live Activities depend on the installation’s signing capabilities.")
                    VStack(alignment: .leading, spacing: 0) {
                        source("Vanish Mobile plans and setup", url: "https://getvanish.app/mobile", id: "vanish")
                        source("Vanish GPS features", url: "https://getvanish.app/vanish-vs-imyfone", id: "vanish-features")
                        source("GeoPort for iOS plans and features", url: "https://geoport.me/ios.html", id: "geoport")
                    }
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.vertical, 4)
            }
        }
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
    // This order is also the physical left-to-right order of the three columns.
    case vanish, elsepin, geoport
    var id: Self { self }

    var name: String {
        switch self {
        case .vanish: "Vanish"
        case .elsepin: "Elsepin"
        case .geoport: "GeoPort"
        }
    }

    var price: String {
        switch self {
        case .vanish: "$74.99"
        case .elsepin: "$0"
        case .geoport: "$14.99"
        }
    }

    var term: String {
        switch self {
        case .vanish: "Per year"
        case .elsepin: "Full app"
        case .geoport: "Per 12 months"
        }
    }

    var spokenPrice: String {
        switch self {
        case .vanish: "Mobile Pro, 74 dollars and 99 cents billed yearly"
        case .elsepin: "Zero dollars, full app"
        case .geoport: "Free limited tier or 14 dollars and 99 cents for 12 months of PRO"
        }
    }
}

private struct ComparisonFeature: Identifiable {
    let id: String
    let title: String
    let vanish: String
    let elsepin: String
    let geoport: String

    subscript(product: ComparisonProduct) -> String {
        switch product {
        case .vanish: vanish
        case .elsepin: elsepin
        case .geoport: geoport
        }
    }

    var spokenDescription: String {
        let values = ComparisonProduct.allCases.map { "\($0.name), \(self[$0])" }
        return ([title] + values).joined(separator: ". ")
    }

    static let all: [Self] = [
        .init(id: "setup", title: "First-time setup", vanish: "Desktop install", elsepin: "Sideload app", geoport: "Desktop or sideload"),
        .init(id: "daily", title: "Everyday controls", vanish: "iPhone", elsepin: "iPhone", geoport: "iPhone"),
        .init(id: "pin", title: "Free location changes", vanish: "Test drive", elsepin: "No daily limit", geoport: "5 per day"),
        .init(id: "places", title: "Saved places", vanish: "Bookmarks", elsepin: "Pins & folders", geoport: "Saved places"),
        .init(id: "routes", title: "Route planning", vanish: "Road routes", elsepin: "Stops & drawing", geoport: "Street routes"),
        .init(id: "gpx", title: "GPX route import", vanish: "Unavailable", elsepin: "Included", geoport: "Included"),
        .init(id: "joystick", title: "Manual controls", vanish: "Unavailable", elsepin: "Joystick", geoport: "D-pad"),
        .init(id: "widgets", title: "Home Screen place shortcuts", vanish: "Unlisted", elsepin: "Widgets", geoport: "Unlisted"),
        .init(id: "activity", title: "Lock Screen trip progress", vanish: "Unlisted", elsepin: "Live Activity", geoport: "Unlisted")
    ]
}
