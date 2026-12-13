import Foundation

/// Represents the Sun's annual north-south directional movement (Ayana)
///
/// In Vedic astronomy, Ayana represents the Sun's position relative to the celestial equator,
/// affecting day length, seasons, and having cultural significance in Indian traditions.
///
/// - **Uttarayanam** (उत्तरायण): The Sun's northward journey
///   - Period: December solstice to June solstice (about December 21 - June 21)
///   - During this period, days gradually lengthen in the Northern Hemisphere
///   - Culturally auspicious period in Hindu tradition; Tamil panchangams observe it from
///     Thai 1 (Makara Sankranti), about 24 days after the solstice
///
/// - **Dakshinayanam** (दक्षिणायन): The Sun's southward journey
///   - Period: June solstice to December solstice (about June 21 - December 21)
///   - During this period, days gradually shorten in the Northern Hemisphere
public enum Ayana: String, Equatable, Sendable, Codable {
    /// Uttarayanam: Sun's northward journey (December solstice → June solstice)
    /// Approximately December 21 - June 21
    case uttarayanam
    
    /// Dakshinayanam: Sun's southward journey (June solstice → December solstice)
    /// Approximately June 21 - December 21
    case dakshinayanam
}
