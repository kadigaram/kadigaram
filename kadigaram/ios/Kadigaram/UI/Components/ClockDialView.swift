//
//  ClockDialView.swift
//  Kadigaram
//
//  Created for Feature 006: Clock UI Improvements
//  Task: T016 - ClockDialView Implementation
//

import SwiftUI
import SixPartsLib
import KadigaramCore // Needed for AppConfig

/// Main view for the clock dial, integrating shapes, hands, and animations
struct ClockDialView: View {
    @ObservedObject var viewModel: ClockDialViewModel
    @EnvironmentObject var appConfig: AppConfig // Access global app settings
    
    // Computed property for localized label
    private var localizedNazhigaiLabel: String {
        switch appConfig.language {
        case .english:
            return "Nazhigai : Vinazhigai"
        case .tamil:
            return "நாழிகை : விநாழிகை"
        case .sanskrit:
            return "घटिका : विघटिका"
        case .telugu:
            return "గడియ : విగడియ"
        case .kannada:
            return "ಘಳಿಗೆ : ವಿಘಳಿಗೆ"
        case .malayalam:
            return "നാഴിക : വിനാഴിക"
        }
    }

    /// Tooltip of the running time
    private var localizedElapsedLabel: String {
        switch appConfig.language {
        case .english:
            return "Elapsed time since sunrise"
        case .tamil:
            return "உதயத்திலிருந்து கழிந்த நேரம்"
        case .sanskrit:
            return "सूर्योदयात् गतः समयः"
        case .telugu:
            return "సూర్యోదయం నుండి గడిచిన సమయం"
        case .kannada:
            return "ಸೂರ್ಯೋದಯದಿಂದ ಕಳೆದ ಸಮಯ"
        case .malayalam:
            return "സൂര്യോദയം മുതൽ കഴിഞ്ഞ സമയം"
        }
    }

    /// Start of the moving sun's tooltip; the time follows it
    private var localizedCurrentTimeLabel: String {
        switch appConfig.language {
        case .english:
            return "Current time"
        case .tamil:
            return "தற்போதைய நேரம்"
        case .sanskrit:
            return "वर्तमानसमयः"
        case .telugu:
            return "ప్రస్తుత సమయం"
        case .kannada:
            return "ಪ್ರಸ್ತುತ ಸಮಯ"
        case .malayalam:
            return "ഇപ്പോഴത്തെ സമയം"
        }
    }

    /// The parts of the dial that have a tooltip
    private enum TipTarget {
        case elapsed, sun
    }

    /// The tooltip that is open, if any
    @State private var openTip: TipTarget?

    /// A tap opens the tooltip, and another tap closes it. With a pointer, hovering opens it too.
    private func toggleTip(_ target: TipTarget) {
        openTip = openTip == target ? nil : target
    }

    private func hoverTip(_ target: TipTarget, _ isOver: Bool) {
        if isOver {
            openTip = target
        } else if openTip == target {
            openTip = nil
        }
    }

    /// The current time beside the sun, on its side nearer the dial's middle
    private func sunTip(width: CGFloat) -> some View {
        let angle = viewModel.nazhigaiAngle() * .pi / 180
        let x = width * 0.475 * sin(angle)
        let y = -width * 0.475 * cos(angle)
        let below = y <= 0
        // Keeps the whole tooltip on a narrow phone; the arrow still points at the sun.
        let left = min(max(x, -width * 0.28), width * 0.28)
        return DialTooltip(text: "\(localizedCurrentTimeLabel) \(viewModel.currentTimeText)",
                           pointsUp: below, arrowOffset: x - left, palette: viewModel.design.colorPalette)
            .accessibilityIdentifier("sunTooltip")
            .offset(x: left, y: y + (below ? 1 : -1) * (width * 0.05 + DialTooltip.reach))
    }
    
    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let radius = width / 2
            
            ZStack {
                // 0. Static Background (Optimized)
                ClockDialBackground(design: viewModel.design)
                    .equatable() // CRITICAL: This allows SwiftUI to diff 'design' and skip body evaluation if unchanged
                
                // 3. Hour Markers
                // ...
                
                // 3. Hour Markers
                // ...
                
                // 4. Time Labels (24h clock starting from Sunrise)
                ForEach(viewModel.timeLabels) { label in
                    Text(label.text)
                        .font(.system(size: width * 0.05, weight: .bold, design: .rounded))
                        .foregroundColor(viewModel.design.colorPalette.accentBronze)
                        .fixedSize()
                        .offset(y: -radius * 1.08)
                        .rotationEffect(.degrees(label.angle))
                }
                
                // 5. Position Indicator Sphere
                let isDaytime = viewModel.vedicTime?.isDaytime ?? true
                
                Circle()
                    .fill(
                        RadialGradient(
                            gradient: Gradient(colors: [
                                .white, 
                                isDaytime ? viewModel.design.colorPalette.indicatorColor : Color.gray
                            ]),
                            center: .topLeading,
                            startRadius: width * 0.01,
                            endRadius: width * 0.05
                        )
                    )
                    .frame(width: width * 0.08, height: width * 0.08)
                    .shadow(color: .black.opacity(0.5), radius: 3, x: 0, y: 3)
                    .frame(width: width * 0.18, height: width * 0.18) // A finger needs more room than the small sun gives
                    .contentShape(Circle())
                    .onTapGesture { toggleTip(.sun) }
                    .onHover { hoverTip(.sun, $0) }
                    .accessibilityElement()
                    .accessibilityLabel("\(localizedCurrentTimeLabel) \(viewModel.currentTimeText)")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("dialSun")
                    .offset(y: -radius * 0.95)
                    .rotationEffect(.degrees(viewModel.nazhigaiAngle()))
                    .animation(viewModel.design.animationConfig.smoothHandMovement ? .linear : .spring(), value: viewModel.nazhigaiAngle())
                
                // 6. Center Digital Display
                VStack(spacing: width * 0.01) { // Reduced spacing for arrow
                    
                    // Ayana Indicator (Feature 009)
                    // Show Up arrow for Uttarayanam (Northward)
                    if let ayana = viewModel.vedicDate?.ayana, ayana == .uttarayanam {
                        Image(systemName: "arrow.up")
                            .font(.system(size: width * 0.03, weight: .bold))
                            .foregroundColor(viewModel.design.colorPalette.primaryGold)
                            .shadow(color: viewModel.design.colorPalette.primaryGold.opacity(0.5), radius: 2)
                    }
                    
                    Image(systemName: "sun.max.fill")
                        .foregroundColor(viewModel.design.colorPalette.primaryGold)
                        .font(.system(size: width * 0.08))
                        .shadow(color: viewModel.design.colorPalette.primaryGold.opacity(0.5), radius: 5)
                    
                    // Show Down arrow for Dakshinayanam (Southward)
                    if let ayana = viewModel.vedicDate?.ayana, ayana == .dakshinayanam {
                        Image(systemName: "arrow.down")
                            .font(.system(size: width * 0.03, weight: .bold))
                            .foregroundColor(viewModel.design.colorPalette.primaryGold)
                            .shadow(color: viewModel.design.colorPalette.primaryGold.opacity(0.5), radius: 2)
                    }
                    
                    if let time = viewModel.vedicTime {
                        Text("\(String(format: "%02d", time.nazhigai)) : \(String(format: "%02d", time.vinazhigai))")
                            .font(.system(size: width * 0.16, weight: .bold, design: .rounded))
                            .foregroundColor(viewModel.design.colorPalette.primaryGold)
                            .shadow(color: .black.opacity(0.3), radius: 2, x: 0, y: 1)
                            .contentTransition(.numericText(countsDown: false))
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .accessibilityIdentifier("nazhigaiValue")
                        
                        Text(localizedNazhigaiLabel)
                            .accessibilityIdentifier("nazhigaiLabel")
                            .font(.system(size: width * 0.05, weight: .medium, design: .rounded))
                            .foregroundColor(viewModel.design.colorPalette.accentBronze)
                        
                        Text(viewModel.timeSinceSunriseText)
                            .font(.system(size: width * 0.05, weight: .semibold, design: .monospaced))
                            .foregroundColor(viewModel.design.colorPalette.accentBronze)
                            .padding(.top, 4)
                            .contentShape(Rectangle().inset(by: -8))
                            .onTapGesture { toggleTip(.elapsed) }
                            .onHover { hoverTip(.elapsed, $0) }
                            .accessibilityLabel("\(localizedElapsedLabel) \(viewModel.timeSinceSunriseText)")
                            .accessibilityAddTraits(.isButton)
                            .accessibilityIdentifier("timeSinceSunrise")
                            .overlay(alignment: .bottom) {
                                if openTip == .elapsed {
                                    DialTooltip(text: localizedElapsedLabel, pointsUp: true, arrowOffset: 0,
                                                palette: viewModel.design.colorPalette)
                                        .accessibilityIdentifier("elapsedTooltip")
                                        .offset(y: DialTooltip.drop) // From over the time to right under it
                                }
                            }
                    } else {
                        Text("-- : --")
                            .font(.system(size: width * 0.16, weight: .bold, design: .rounded))
                            .foregroundColor(viewModel.design.colorPalette.primaryGold.opacity(0.5))
                    }
                }

                // 7. Tooltip of the moving sun
                if openTip == .sun {
                    sunTip(width: width)
                }
            }
            .frame(width: width, height: width) // Force container size to match dial, not Chakra
            .position(x: geometry.frame(in: .local).midX, y: geometry.frame(in: .local).midY) // Explicit center alignment
        }
        .aspectRatio(1.0, contentMode: .fit)
        .task(id: openTip) {
            // An open tooltip closes by itself after a few seconds.
            guard openTip != nil else { return }
            try? await Task.sleep(for: .seconds(6))
            if !Task.isCancelled { openTip = nil }
        }
        .onAppear {
            viewModel.startUpdating()
        }
        .onDisappear {
            viewModel.stopUpdating()
        }
    }
}

/// A small dark label with an arrow that points at the part of the dial it explains
private struct DialTooltip: View {
    let text: String
    /// True when the tooltip sits under what it explains, so its arrow points up
    let pointsUp: Bool
    /// How far the arrow is from the tooltip's middle
    let arrowOffset: CGFloat
    let palette: DialColorPalette

    static let arrowHeight: CGFloat = 7
    private static let height: CGFloat = 32
    /// From the arrow's tip to the tooltip's middle
    static let reach = arrowHeight + height / 2
    /// From the arrow's tip to the tooltip's far side
    static let drop = arrowHeight + height

    private var fill: Color { Color(red: 28 / 255, green: 22 / 255, blue: 16 / 255) }

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .medium, design: .rounded).monospacedDigit())
            .foregroundColor(Color(red: 250 / 255, green: 240 / 255, blue: 215 / 255))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 12)
            .frame(height: Self.height)
            .background {
                RoundedRectangle(cornerRadius: 10)
                    .fill(fill)
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(palette.primaryGold, lineWidth: 1))
            }
            .overlay(alignment: pointsUp ? .top : .bottom) {
                DialTooltipArrow()
                    .fill(fill)
                    .overlay(DialTooltipArrow().stroke(palette.primaryGold, lineWidth: 1))
                    .frame(width: 14, height: Self.arrowHeight)
                    .rotationEffect(.degrees(pointsUp ? 0 : 180))
                    .offset(x: arrowOffset, y: pointsUp ? 1 - Self.arrowHeight : Self.arrowHeight - 1)
            }
            .allowsHitTesting(false)
    }
}

/// The two sloping sides of an arrow that points up; its base is open, so it joins the tooltip
private struct DialTooltipArrow: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        return path
    }
}

// MARK: - Previews

#Preview("Clock Dial View - Live") {
    ZStack {
        Color.black.ignoresSafeArea()
        
        ClockDialView(viewModel: ClockDialViewModel())
            .environmentObject(AppConfig()) // Inject AppConfig
            .padding()
    }
}

#Preview("Clock Dial View - Static 10:10") {
    ZStack {
        Color.black.ignoresSafeArea()
        
        ClockDialView(viewModel: ClockDialViewModel.preview(hour: 10, minute: 10))
            .environmentObject(AppConfig()) // Inject AppConfig
            .padding()
    }
}
