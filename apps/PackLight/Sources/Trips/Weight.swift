// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

enum Weight {
    static func label(_ grams: Int64, pounds: Bool) -> String {
        if !pounds && grams < 1000 { return "\(grams) g" }
        let units = Double(grams) / (pounds ? 453.59237 : 1000)
        let hundredths = Int64((units * 100).rounded())
        let tail = hundredths % 100
        let fraction: String
        if tail == 0 { fraction = "" }
        else if tail % 10 == 0 { fraction = ".\(tail / 10)" }
        else { fraction = tail < 10 ? ".0\(tail)" : ".\(tail)" }
        let text = grams > 0 && hundredths == 0 ? "<0.01" : "\(hundredths / 100)\(fraction)"
        return text + (pounds ? " lb" : " kg")
    }
}
