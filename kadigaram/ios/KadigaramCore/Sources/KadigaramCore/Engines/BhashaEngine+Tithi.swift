import SixPartsLib

extension BhashaEngine {
    /// The tithi with the letter of its half of the moon, such as "Sapthami (S)" for Shukla paksha or
    /// "Sapthami (K)" for Krishna paksha. Pournami and Amavasai come once a month, so they get no letter.
    /// The space doesn't break, so on a narrow screen the letter never ends up alone on the next line.
    public func tithiWithPaksha(_ tithi: String, _ paksha: Paksha) -> String {
        let name = localizedString(tithi)
        if tithi == "tithi_pournami" || tithi == "tithi_amavasai" { return name }
        return "\(name)\u{00A0}(\(localizedString("paksha_letter_\(paksha.rawValue)")))"
    }
}
