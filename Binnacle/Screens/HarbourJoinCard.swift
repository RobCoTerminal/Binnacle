import SwiftUI
import BinnacleCore

// Joining (docs/social.md, "Where it lives"): an order card over the dimmed
// compass, raised only from Settings → Harbour → Join, never by itself. Four
// plain facts, an 18+ switch that starts off, and a consent line; Join stays
// off until the switch is on. Joining is consent on this phone (rule 13):
// nothing is made or sent yet. The card's cloth, shade and spring are the
// passenger order's.

/// The dimmed room behind the join card. A tap outside the card is Not now.
struct HarbourJoinShade: View {
    let harbour: HarbourModel
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        Palette.navyDeep
            .opacity(reduceTransparency ? 0.85 : 0.62)
            .ignoresSafeArea()
            .onTapGesture { harbour.joinCardUp = false }
            .accessibilityHidden(true)
    }
}

struct HarbourJoinCard: View {
    let harbour: HarbourModel
    @Environment(InstrumentDriver.self) private var instrument: InstrumentDriver?
    @Environment(AppModel.self) private var model
    /// Off every time the card comes up.
    @State private var ageConfirmed = false
    @State private var showTerms = false
    @AccessibilityFocusState private var headlineFocused: Bool

    /// The least of the facts kept in sight while the heading above them and
    /// the age row and the buttons below are pinned (the SE, and the larger
    /// text sizes).
    private static let factsFloor: CGFloat = 120

    var body: some View {
        let light = instrument?.room ?? .studio
        ViewThatFits(in: .vertical) {
            // Everything in sight.
            VStack(spacing: 0) {
                message
                pinned
            }
            // The facts scroll between the heading and the age row, the
            // consent line and the buttons, which stay put. With the heading
            // in the scroll too, at AX3 it filled the scroll exactly and the
            // facts sat out of sight below it, with nothing cut to say they
            // were there (run 50236439048).
            VStack(spacing: 0) {
                VStack(spacing: 12) {
                    heading
                    scrolling { facts }
                        .frame(minHeight: Self.factsFloor, idealHeight: Self.factsFloor)
                }
                pinned
            }
            // Too tall for even that (the largest sizes on a small phone):
            // the whole card scrolls, so the age switch and Join stay in reach.
            scrolling {
                VStack(spacing: 0) {
                    message
                    pinned
                }
            }
        }
        .padding(.top, 24)
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
        .background(alignment: .top) { HarbourCardCloth(light: light) }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityIdentifier("harbour.joinCard")
        .accessibilityAction(.escape) { harbour.joinCardUp = false }
        .onAppear { headlineFocused = true }
        .sheet(isPresented: $showTerms) {
            NavigationStack {
                HarbourHowItWorks()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(HarbourText.done) { showTerms = false }
                        }
                    }
            }
            .tint(Palette.brassLight)
        }
    }

    private func scrolling<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ScrollView { content() }
            .scrollIndicatorsFlash(onAppear: true)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(Palette.brass.opacity(0.25))
                    .frame(height: 0.7)
                    .accessibilityHidden(true)
            }
    }

    // MARK: The words

    private var message: some View {
        VStack(spacing: 12) {
            heading
            facts
        }
    }

    /// The lantern, the card's title and its lede.
    private var heading: some View {
        VStack(spacing: 12) {
            LanternMark(lit: true, size: 36)
            Text(HarbourText.joinTitle)
                .capsLabel(.caption)
                .accessibilityIdentifier(CapsLabel.identifier)
                .foregroundStyle(Palette.brass)
            Text(HarbourText.joinLede)
                .typeface(.serif(.title3, weight: .semibold))
                .foregroundStyle(Palette.ivory)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($headlineFocused)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
    }

    private var facts: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(HarbourText.joinFacts.indices, id: \.self) { i in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    HarbourGlyph(icon: Self.factMarks[i % Self.factMarks.count], size: 18)
                        .foregroundStyle(Palette.brass)
                        .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 3 }
                    Text(HarbourText.joinFacts[i])
                        .typeface(.serif(.subheadline))
                        .foregroundStyle(Palette.mist)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(.top, 4)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
    }

    /// Lantern, crew, anchor and rose, one beside each fact.
    private static let factMarks: [HarbourIcon] = [.lantern, .crew, .anchor, .rose]

    // MARK: The age row, consent and the buttons

    /// Always its full height: the stack around it splits the card's height
    /// between the facts and this, so without it the consent line was given
    /// less than its words and overprinted the age row. The facts scroll in
    /// what's left; the card's ViewThatFits keeps that to `factsFloor` or more.
    private var pinned: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Palette.brass.opacity(0.25))
                .frame(height: 0.7)
                .padding(.top, 14)
                .accessibilityHidden(true)
            HStack(spacing: 14) {
                Text(HarbourText.ageLine)
                    .typeface(.serif(.subheadline))
                    .foregroundStyle(Palette.ivory)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
                BrassToggle(isOn: ageConfirmed, label: HarbourText.ageLine, haptics: model.haptics) { on in
                    ageConfirmed = on
                    return true
                }
            }
            .padding(.top, 10)
            consent
            VStack(spacing: 10) {
                Button(HarbourText.join) {
                    harbour.join(ageConfirmed: ageConfirmed)
                }
                .buttonStyle(BrassButtonStyle())
                .disabled(!ageConfirmed)
                Button(HarbourText.notNow) { harbour.joinCardUp = false }
                    .buttonStyle(GhostButtonStyle())
            }
            .padding(.top, 14)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The consent line, a button that opens the terms; "Harbour terms" in brass light.
    private var consent: some View {
        let full = HarbourText.consentLine
        let parts = full.components(separatedBy: HarbourText.harbourTerms)
        let before = parts.first ?? full
        let after = parts.count > 1 ? parts[1] : ""
        return Button { showTerms = true } label: {
            Text("\(Text(before))\(Text(HarbourText.harbourTerms).foregroundStyle(Palette.brassLight))\(Text(after))")
                .typeface(.menuNote)
                .foregroundStyle(Palette.seaGrey)
                .multilineTextAlignment(.center)
                // Whole, always: what joining accepts is never cut short. The
                // facts above scroll instead.
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .accessibilityLabel(HarbourText.consentLine)
        .padding(.top, 6)
    }
}

/// The card's cloth: the board's wool lifted 6 %, rounded at the top, with a
/// brass hairline along its top edge. The join card's and bring aboard's.
struct HarbourCardCloth: View {
    var light: SurfaceLight

    var body: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 20, topTrailingRadius: 20, style: .continuous)
        ZStack(alignment: .top) {
            shape.fill(Palette.navy)
            WoolBackground(fillsScreen: false, room: light, lift: 1.06)
                .clipShape(shape)
            CardTopEdge(radius: 20)
                .stroke(Palette.brass, lineWidth: 0.8)
        }
        .ignoresSafeArea(edges: .bottom)
    }
}

/// The top edge of a panel with rounded top corners, for its brass hairline.
private struct CardTopEdge: Shape {
    var radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let r = min(radius, rect.width / 2, rect.height)
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addQuadCurve(to: CGPoint(x: rect.minX + r, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + r), control: CGPoint(x: rect.maxX, y: rect.minY))
        return p
    }
}
