import SwiftUI
import KadigaramCore
import SixPartsLib  // Import for TamilDate

struct DualDateHeader: View {
    let gregorianDate: Date
    let vedicDate: VedicDate
    let tamilDate: TamilDate?  // Optional Tamil date
    @ObservedObject var bhashaEngine = BhashaEngine() // Should ideally be EnvironmentObject or passed in
    
    /// Theme object for consistent styling
    @EnvironmentObject var theme: AppTheme
    
    // Formatting Gregorian Date
    private var gregorianString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, d MMM yyyy"
         return formatter.string(from: gregorianDate)
    }
    
    var body: some View {
        VStack(spacing: 8) {
            // Top Line: Gregorian
            Text(gregorianString)
                .font(.title2) // Large enough, but not huge
                .fontWeight(.bold)
                .foregroundColor(theme.foregroundColor)
                .accessibilityIdentifier("gregorianDate")
            
            // Middle Line: Combined Vedic + Tamil Date with Moon Phase
            HStack(spacing: 8) {
                // Moon Phase Icon with waxing/waning arrow
                MoonPhaseView(paksha: vedicDate.paksha, illumination: vedicDate.pakshamIllumination)
                    .foregroundStyle(theme.secondaryForegroundColor)
                
                // Use Tamil date if available, otherwise fall back to Vedic month/day
                if let tamil = tamilDate {
                    Text("\(bhashaEngine.localizedString(vedicDate.samvatsara)) • \(bhashaEngine.localizedString(tamil.monthName)) \(tamil.dayNumber) • \(bhashaEngine.tithiWithPaksha(vedicDate.tithi, vedicDate.paksha))")
                        .font(.headline)
                        .foregroundColor(theme.secondaryForegroundColor)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("vedicDateLine")
                } else {
                    Text("\(bhashaEngine.localizedString(vedicDate.samvatsara)) • \(bhashaEngine.localizedString(vedicDate.maasa)) \(vedicDate.day) • \(bhashaEngine.tithiWithPaksha(vedicDate.tithi, vedicDate.paksha))")
                        .font(.headline)
                        .foregroundColor(theme.secondaryForegroundColor)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("vedicDateLine")
                }
            }
            
            // T005: Bottom Line - Nakshatra (localized) and Ritu
            HStack(spacing: 12) {
                Text(bhashaEngine.localizedString(vedicDate.nakshatra))
                    .accessibilityIdentifier("nakshatraLine")
                    .font(.subheadline)
                    .foregroundColor(theme.secondaryForegroundColor)
                
                if let ritu = vedicDate.ritu {
                    // Separator
                    Text("•")
                        .foregroundColor(theme.secondaryForegroundColor)
                    
                    RituView(ritu: ritu)
                        .foregroundStyle(theme.secondaryForegroundColor)
                }
            }
        }
        .padding()
        .background(Color.secondary.opacity(0.1))
        .cornerRadius(12)
    }
}
