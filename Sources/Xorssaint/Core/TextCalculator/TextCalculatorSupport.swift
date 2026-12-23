// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Foundation

/// Ported from TextCal's AppConfig: the editor's tunable geometry, fonts and
/// debounce cadence. Colors live in `TextCalculatorPalette` instead, because
/// the calculator follows Xorssaint's system colors unless the journal style
/// is explicitly chosen.
enum TextCalculatorMetrics {
    static let defaultFontSize: CGFloat = 18
    static let minFontSize: CGFloat = 10
    static let maxFontSize: CGFloat = 36
    /// 正文行间距（附加在字体默认行高之上）
    static let lineSpacing: CGFloat = 4
    /// 文本持久化的防抖时长：停止输入该时长后才写盘
    static let saveDebounce: Duration = .seconds(1)
    /// 计算防抖时长：与保存防抖独立，停止输入该时长后计算段落表达式
    static let calculateDebounce: Duration = .milliseconds(200)
    /// 右侧预留区宽度（可拖拽调节）：默认值、范围，以及拖拽时文本区的最小宽度
    static let sideColumnDefaultWidth: CGFloat = 160
    static let sideColumnMinWidth: CGFloat = 100
    static let sideColumnMaxWidth: CGFloat = 240
    static let minTextWidth: CGFloat = 160
    /// 分隔线可见线宽与拖拽热区总宽（可见线居中于热区，其余为透明热区）
    static let splitLineWidth: CGFloat = 1
    static let splitHitZoneWidth: CGFloat = 9
    /// 功能区左右内边距
    static let horizontalPadding: CGFloat = 16
    /// 字体族默认值与可选列表（显示名, PostScript 名）
    static let defaultFontFamily = "TimesNewRomanPSMT"
    static let fontFamilies: [(name: String, postScript: String)] = [
        ("PingFang SC", "PingFangSC-Regular"),
        ("Songti SC", "SongtiSC-Regular"),
        ("Kaiti SC", "KaitiSC-Regular"),
        ("Hanzi Pen SC", "HanziPenSC-Regular"),
        ("Hannotate SC", "HannotateSC-Regular"),
        ("Arial", "Arial"),
        ("Helvetica Neue", "HelveticaNeue"),
        ("Menlo", "Menlo-Regular"),
        ("Times New Roman", "TimesNewRomanPSMT"),
    ]

    /// 字体族显示名（列表外的 PostScript 名原样显示）
    static func fontFamilyDisplayName(_ postScript: String) -> String {
        fontFamilies.first { $0.postScript == postScript }?.name ?? postScript
    }

    /// 按字体族取字体，无效时回退系统字体
    static func font(_ size: CGFloat, family: String) -> NSFont {
        NSFont(name: family, size: size) ?? .systemFont(ofSize: size)
    }
}

/// The calculator panel's size: remembered across openings, clamped to the
/// minimum the editor layout can honor.
enum TextCalculatorPanelSize {
    static let `default` = NSSize(width: 800, height: 600)
    static let min = NSSize(width: 320, height: 200)

    static func saved(defaults: UserDefaults = .standard) -> NSSize? {
        guard let saved = defaults.array(forKey: DefaultsKey.textCalculatorPanelSize) as? [Double],
              saved.count == 2
        else { return nil }
        let size = NSSize(width: saved[0], height: saved[1])
        return size.width >= min.width && size.height >= min.height ? size : nil
    }

    static func save(_ size: NSSize, defaults: UserDefaults = .standard) {
        defaults.set([size.width, size.height], forKey: DefaultsKey.textCalculatorPanelSize)
    }
}

/// Two palettes for the calculator window: the system one follows Xorssaint's
/// semantic colors (and dark mode), the journal one reproduces TextCal's cream
/// notebook look exactly, light-only.
enum TextCalculatorPalette {
    struct Colors {
        let background: NSColor
        let surface: NSColor
        let text: NSColor
        let mutedText: NSColor
        /// 结果数字与光标：单色风格下的主角
        let results: NSColor
        let border: NSColor
        /// 选区底色；nil 走 NSTextView 系统默认
        let selectionBackground: NSColor?
        /// 结果悬停时的底色与反色文字
        let hoverBackground: NSColor
        let hoverText: NSColor
    }

    static func colors(journalStyle: Bool) -> Colors {
        journalStyle ? journal : system
    }

    private static let system = Colors(
        background: .windowBackgroundColor,
        surface: .controlBackgroundColor,
        text: .labelColor,
        mutedText: .secondaryLabelColor,
        results: .labelColor,
        border: .separatorColor,
        selectionBackground: nil,
        hoverBackground: .controlAccentColor,
        hoverText: .white
    )

    /// TextCal 随算手账风：米白底 + 墨字 + 灰阶层次，无彩色
    private static let journal = Colors(
        background: color("#F7F7F5"),
        surface: color("#F0EEEC"),
        text: color("#050504"),
        mutedText: color("#6B6B69"),
        results: color("#232321"),
        border: color("#CCCCCB"),
        selectionBackground: color("#EAE9E7"),
        hoverBackground: color("#232321"),
        hoverText: color("#F7F7F5")
    )

    private static func color(_ hex: String) -> NSColor {
        let value = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard value.count == 6, let rgb = UInt64(value, radix: 16) else { return .black }
        return NSColor(
            red: CGFloat((rgb >> 16) & 0xFF) / 255.0,
            green: CGFloat((rgb >> 8) & 0xFF) / 255.0,
            blue: CGFloat(rgb & 0xFF) / 255.0,
            alpha: 1
        )
    }
}

/// The calculator's live editor settings, persisted on every change.
/// UI-thread only in practice (same as TextCal's original); left unisolated
/// so AppKit delegates and menu targets can reach it without ceremony.
final class TextCalculatorEditorSettings: ObservableObject {
    static let shared = TextCalculatorEditorSettings()

    @Published var fontFamily: String {
        didSet { UserDefaults.standard.set(fontFamily, forKey: DefaultsKey.textCalculatorFontName) }
    }
    @Published var fontSize: CGFloat {
        didSet { UserDefaults.standard.set(Double(fontSize), forKey: DefaultsKey.textCalculatorFontSize) }
    }

    func increaseFontSize() {
        fontSize = min(TextCalculatorMetrics.maxFontSize, fontSize + 1)
    }

    func decreaseFontSize() {
        fontSize = max(TextCalculatorMetrics.minFontSize, fontSize - 1)
    }

    private init() {
        let defaults = UserDefaults.standard
        let savedSize = defaults.object(forKey: DefaultsKey.textCalculatorFontSize) as? Double
        if let savedSize, savedSize >= TextCalculatorMetrics.minFontSize,
           savedSize <= TextCalculatorMetrics.maxFontSize {
            fontSize = savedSize
        } else {
            fontSize = TextCalculatorMetrics.defaultFontSize
        }
        if let savedFamily = defaults.string(forKey: DefaultsKey.textCalculatorFontName),
           NSFont(name: savedFamily, size: 12) != nil {
            fontFamily = savedFamily
        } else {
            fontFamily = TextCalculatorMetrics.defaultFontFamily
        }
    }
}

/// The calculator editor's transient state: caret position (UTF-16 offset) and
/// whether the latest change was a paste, so recalculation can pick the right
/// granularity. UI-thread only in practice.
final class TextCalculatorEditorState: ObservableObject {
    static let shared = TextCalculatorEditorState()

    var selectionLocation: Int = 0
    var isPasting = false

    private init() {}
}
