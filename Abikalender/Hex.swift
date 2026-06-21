// Color+Hex.swift
import SwiftUI
import UIKit

extension Color {
    /// Returns a hex string like "#RRGGBB" (or "#RRGGBBAA" if includeAlpha is true).
    func toHex(includeAlpha: Bool = false) -> String {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)

        let ri = lroundf(Float(r * 255))
        let gi = lroundf(Float(g * 255))
        let bi = lroundf(Float(b * 255))
        let ai = lroundf(Float(a * 255))

        if includeAlpha {
            return String(format: "#%02lX%02lX%02lX%02lX", ri, gi, bi, ai)
        } else {
            return String(format: "#%02lX%02lX%02lX", ri, gi, bi)
        }
    }
}
