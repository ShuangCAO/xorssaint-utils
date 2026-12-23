// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// The paragraph calculator ported from TextCal: extraction from mixed prose,
/// Decimal-exact parsing, and the feature's wiring in the hub and shortcuts.
enum TextCalculatorTests {
    static func run(_ suite: TestSuite) {
        suite.run("text calculator expressions") {
            suite.expect(TextCalculatorEvaluator.calculate(paragraph: "我们今天花了146*45元") == "6570",
                   "Chinese text between digits merges into one expression")
            suite.expect(TextCalculatorEvaluator.calculate(paragraph: "2x3 X4") == "24",
                   "x and X both read as multiplication")
            suite.expect(TextCalculatorEvaluator.calculate(paragraph: "(2+3)^2") == "25",
                   "parentheses group before the power")
            suite.expect(TextCalculatorEvaluator.calculate(paragraph: "2^3^2") == "512",
                   "the power operator is right-associative")
            suite.expect(TextCalculatorEvaluator.calculate(paragraph: "-2^2") == "-4",
                   "unary minus binds looser than the power")
            suite.expect(TextCalculatorEvaluator.calculate(paragraph: "1/3")
                    == "0.33333333333333333333333333333333333333",
                   "division keeps Decimal's full 38-digit precision")
            suite.expect(TextCalculatorEvaluator.calculate(paragraph: "1/0").isEmpty,
                   "a divide-by-zero fragment is skipped, not shown")
            suite.expect(TextCalculatorEvaluator.calculate(paragraph: "没有数字").isEmpty,
                   "prose without digits has no result")
            suite.expect(TextCalculatorEvaluator.calculate(paragraph: "纯数字 42") == "42",
                   "a bare number is its own result")
        }

        suite.run("text calculator paragraphs") {
            let text = "买了3个苹果\n\n又买了(4+5)x2个橙子\n\n备注"
            let results = TextCalculatorEvaluator.calculateAll(text: text)
            suite.expect(results[0] == "3" && results[2] == "18",
                   "each paragraph keeps its own result")
            suite.expect((results[1] ?? "").isEmpty && (results[4] ?? "").isEmpty,
                   "blank and prose-only paragraphs stay empty")
            suite.expect(TextCalculatorEvaluator.cursorParagraphIndex(for: text, cursorLocation: 0) == 0,
                   "a cursor at the top is paragraph zero")
            suite.expect(TextCalculatorEvaluator.cursorParagraphIndex(for: text, cursorLocation: 100) == 4,
                   "an out-of-range cursor clamps to the last paragraph")
            suite.expect(TextCalculatorEvaluator.paragraph(at: 2, in: text) == "又买了(4+5)x2个橙子",
                   "paragraph lookup splits on newlines")
        }

        suite.run("text calculator feature wiring") {
            suite.expect(AppFeature.textCalculator.group == .tools
                    && AppFeature.textCalculator.enabledKeys.isEmpty
                    && !AppFeature.textCalculator.installedByDefault
                    && AppFeature.textCalculator.permissions.isEmpty,
                   "the calculator is an opt-in on-demand tool with no permission")
            suite.expect(AppFeature.textCalculator.settingsDestination.page == .quickTools,
                   "the calculator's settings live on the quick tools page")
            suite.expect(FeatureVisibilitySupport.features(for: .quickTools).contains(.textCalculator),
                   "the quick tools page lists the calculator")
            suite.expect(GlobalShortcutRole.textCalculator.feature == .textCalculator,
                   "the summon shortcut belongs to the calculator feature")
            suite.expect(GlobalShortcutRole.textCalculator.storageKey == DefaultsKey.textCalculatorShortcut,
                   "the shortcut persists under its own key")
            suite.expect(!FeatureStrings.textCalculator(.enUS).title.isEmpty,
                   "the calculator has a name in every language's shared shape")
        }
    }
}
