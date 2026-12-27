import Foundation

enum Format {
    /// Three decimals, extended when rounding would claim a perfect 100%.
    static func availability(_ value: Double, locale: Locale = .current) -> String {
        for digits in 3...9 {
            let scale = pow(10, Double(digits))
            if value >= 1 || (value * 100 * scale).rounded() < 100 * scale {
                return percent(value, digits: digits, locale: locale)
            }
        }
        return ">" + percent(0.99999999999, digits: 9, locale: locale)
    }

    static func gap(_ value: Double, locale: Locale = .current) -> String {
        if value > 0, value < 0.000005 { return "<" + percent(0.00001, digits: 3, locale: locale) }
        return percent(value, digits: 3, locale: locale)
    }

    static func money(_ value: Double, locale: Locale = .current) -> String {
        // Drop float noise first so $839.50, stored as 839.4999…, rounds up like the site.
        ((value * 1e4).rounded() / 1e4).rounded().formatted(.currency(code: "USD").precision(.fractionLength(0)).locale(locale))
    }

    static func minutes(_ value: Double, locale: Locale = .current) -> String {
        value.formatted(.number.precision(.fractionLength(1)).locale(locale)) + " min"
    }

    private static func percent(_ value: Double, digits: Int, locale: Locale) -> String {
        value.formatted(.percent.precision(.fractionLength(digits)).locale(locale))
    }
}
