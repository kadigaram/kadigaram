import SixPartsLib

extension BhashaEngine {
    /// The tithi with the letter of its half of the moon, such as "Sapthami (S)" for Shukla paksha or
    /// "Sapthami (K)" for Krishna paksha. Pournami and Amavasai come once a month, so they get no letter.
    public func tithiWithPaksha(_ tithi: String, _ paksha: Paksha) -> String {
        let name = localizedString(tithi)
        if tithi == "tithi_pournami" || tithi == "tithi_amavasai" { return name }
        return "\(name) (\(localizedString("paksha_letter_\(paksha.rawValue)")))"
    }
}
