import SwiftUI
import KadigaramCore

struct DashboardView: View {
    @StateObject private var viewModel: DashboardViewModel
    @StateObject private var bhashaEngine = BhashaEngine()
    @StateObject private var appConfig: AppConfig
    @StateObject private var clockViewModel = ClockDialViewModel() // New clock VM
    @State private var showSettings = false
    @State private var showAlarms = false
    @State private var showHelp = false
    @Environment(\.scenePhase) private var scenePhase
    
    /// Theme object injected from app root
    @EnvironmentObject var theme: AppTheme
    
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(appConfig: AppConfig = AppConfig()) {
        _appConfig = StateObject(wrappedValue: appConfig)
        _viewModel = StateObject(wrappedValue: DashboardViewModel(appConfig: appConfig))
    }
    
    /// Update theme with current accessibility settings
    private func updateAccessibilitySettings() {
        print("🎨 [Theme] Updating accessibility settings - colorScheme: \(colorScheme)")
        print("🎨 [Theme] Background color: \(theme.backgroundColor)")
        
        theme.updateAccessibilitySettings(
            increaseContrast: colorSchemeContrast == .increased,
            reduceTransparency: reduceTransparency,
            dynamicTypeSize: dynamicTypeSize,
            reduceMotion: reduceMotion
        )
        theme.applyIncreasedContrast()
    }

    
    var body: some View {
        ZStack {
            theme.backgroundColor.ignoresSafeArea()
            
            VStack {
                // Header
                DualDateHeader(gregorianDate: viewModel.currentDate, vedicDate: viewModel.vedicDate, tamilDate: viewModel.tamilDate, bhashaEngine: bhashaEngine)
                    .padding(.top)
                
                Spacer()

                HStack(spacing: 6) {
                    Image(systemName: "mappin.and.ellipse")
                        .accessibilityHidden(true)
                    Text(viewModel.currentLocation.name)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .accessibilityIdentifier("currentLocation")
                }
                .font(.subheadline)
                .foregroundStyle(theme.secondaryForegroundColor)
                .padding(.horizontal)
                
                // Adaptive Clock Dial (Replacing NazhigaiWheel)
                AdaptiveClockDialView(viewModel: clockViewModel)
                    .padding()
                
                Spacer()
                
                menuBar
            }
        }
        .onChange(of: viewModel.vedicTime) { _, newTime in
            clockViewModel.updateVedicTime(newTime, date: viewModel.vedicDate)
        }
        .onChange(of: viewModel.vedicDate) { _, newDate in
            clockViewModel.updateVedicTime(viewModel.vedicTime, date: newDate)
        }
        .onChange(of: viewModel.currentDate) { _, newDate in
            clockViewModel.updateCurrentTime(to: newDate)
        }
        .onChange(of: bhashaEngine.currentLanguage) { _, newLanguage in
            // The menu changes BhashaEngine's language; the dial's labels read AppConfig's.
            appConfig.language = newLanguage
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(appConfig: appConfig)
        }
        .sheet(isPresented: $showAlarms) {
            AlarmListView()
        }
        .sheet(isPresented: $showHelp) {
            HelpView(bhashaEngine: bhashaEngine)
        }
        .onChange(of: colorScheme) { _, newScheme in
            theme.updateColorScheme(newScheme)
        }
        .modifier(AccessibilityUpdater(
            colorSchemeContrast: colorSchemeContrast,
            reduceTransparency: reduceTransparency,
            dynamicTypeSize: dynamicTypeSize,
            reduceMotion: reduceMotion,
            action: updateAccessibilitySettings
        ))
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                NotificationService.shared.rescheduleFromPersistence()
            }
        }
        .onAppear {
            theme.updateColorScheme(colorScheme)
            updateAccessibilitySettings()
        }
        .environmentObject(appConfig) // Inject AppConfig for child views (ClockDialView)
    }
    
    private var menuBar: some View {
        HStack {
            Menu {
                Button(action: { showSettings = true }) {
                    Label("Settings", systemImage: "gear")
                }
                Button(action: { showAlarms = true }) {
                    Label("Alarms", systemImage: "bell.fill")
                }
                Button(action: { showHelp = true }) {
                    Label("Help", systemImage: "questionmark.circle")
                }
                LanguageToggle(bhashaEngine: bhashaEngine)
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.title2)
                    .padding()
            }
            .accessibilityIdentifier("mainMenu")
            
            Spacer()
        }
    }

    struct AccessibilityUpdater: ViewModifier {
        let colorSchemeContrast: ColorSchemeContrast
        let reduceTransparency: Bool
        let dynamicTypeSize: DynamicTypeSize
        let reduceMotion: Bool
        let action: () -> Void

        func body(content: Content) -> some View {
            content
                .onChange(of: colorSchemeContrast) { _, _ in action() }
                .onChange(of: reduceTransparency) { _, _ in action() }
                .onChange(of: dynamicTypeSize) { _, _ in action() }
                .onChange(of: reduceMotion) { _, _ in action() }
        }
    }
    

}

#Preview {
    DashboardView()
        .environmentObject(AppTheme.default())
}
