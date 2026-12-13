import Foundation

/// Represents the Sun's annual north-south directional movement (Ayana)
///
/// In Vedic astronomy, Ayana represents the Sun's position relative to the celestial equator,
/// affecting day length, seasons, and having cultural significance in Indian traditions.
///
/// - **Uttarayanam** (उत्तरायण): The Sun's northward journey
///   - Period: Makara Sankranti to Karka Sankranti (Thai 1 to the end of Aani, about January 14 - July 15)
///   - During this period, days gradually lengthen in the Northern Hemisphere
///   - Culturally auspicious period in Hindu tradition
///
/// - **Dakshinayanam** (दक्षिणायन): The Sun's southward journey
///   - Period: Karka Sankranti to Makara Sankranti (Aadi 1 to the end of Margazhi, about July 16 - January 13)
///   - During this period, days gradually shorten in the Northern Hemisphere
public enum Ayana: String, Equatable, Sendable, Codable {
    /// Uttarayanam: Sun's northward journey (Thai 1 → end of Aani)
    /// Approximately January 14 - July 15
    case uttarayanam
    
    /// Dakshinayanam: Sun's southward journey (Aadi 1 → end of Margazhi)
    /// Approximately July 16 - January 13
    case dakshinayanam
}
