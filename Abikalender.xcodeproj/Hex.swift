// Color+Hex.swift
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

extension Color {
    // Liefert z. B. "#FF8800"
    func toHex() -> String {
        #if canImport(UIKit)
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        let R = Int(round(r * 255))
        let G = Int(round(g * 255))
        let B = Int(round(b * 255))
        return String(format: "#%02X%02X%02X", R, G, B)
        #else
        return "#FFFFFF"
        #endif
    }
}
