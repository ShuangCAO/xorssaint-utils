// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// 提取流程：先去掉支持字符（数字、小数点、括号、四则运算符、x/X、^）以外的所有字符再提取
/// ——空格与其余符号一样被直接忽略，因此被中文等字符隔断的数字会合并为一个整体数字。
/// 例：「我们今天花了146*45元」→「146*45」→ 6570
enum TextCalculatorEvaluator {
    /// 表达式提取规则：数字、括号、四则运算符（含 x/X、^）组成的连续片段
    private static let regex = try? NSRegularExpression(
        pattern: #"[\d.()+\-*/xX^]*\d[\d.()+\-*/xX^]*"#
    )

    /// 支持保留的字符：数字、小数点、括号、四则运算符、x/X、^（空格与其余字符一样被忽略）
    private static let supportedCharacters = CharacterSet(charactersIn: "0123456789.()+-*/xX^")

    /// 段落中提取出的表达式列表（已归一化：x/X → *）
    static func expressions(in paragraph: String) -> [String] {
        let cleaned = removeUnsupportedCharacters(from: paragraph)
        let range = NSRange(cleaned.startIndex..., in: cleaned)
        var expressions: [String] = []
        guard let regex else { return expressions }
        for match in regex.matches(in: cleaned, range: range) {
            guard let matchRange = Range(match.range, in: cleaned) else { continue }
            guard let expression = normalize(String(cleaned[matchRange])) else { continue }
            expressions.append(expression)
        }
        return expressions
    }

    /// 段落下标 → 结果文本（多个表达式用空格连接；纯数字直接为该数字；无表达式或无法计算为空）
    static func calculate(paragraph: String) -> String {
        var results: [String] = []
        for expression in expressions(in: paragraph) {
            do {
                var parser = DecimalExpressionParser(expression)
                let value = try parser.parse()
                results.append(formatNumber(value))
            } catch {
                continue  // 无法计算的片段跳过
            }
        }
        return results.joined(separator: " ")
    }

    /// 计算全部段落（用于启动时对持久化恢复文本的初始化）
    static func calculateAll(text: String) -> [Int: String] {
        let paragraphs = text.components(separatedBy: .newlines)
        var results: [Int: String] = [:]
        for (index, paragraph) in paragraphs.enumerated() {
            results[index] = calculate(paragraph: paragraph)
        }
        return results
    }

    /// 光标所在段落的下标（0 起，钳制到最后一个段落）
    static func cursorParagraphIndex(for text: String, cursorLocation: Int) -> Int {
        let nsText = text as NSString
        guard cursorLocation >= 0 else { return 0 }
        let location = min(cursorLocation, nsText.length)
        let paragraphRange = nsText.paragraphRange(for: NSRange(location: location, length: 0))
        let prefix = nsText.substring(to: paragraphRange.location)
        return max(prefix.components(separatedBy: .newlines).count - 1, 0)
    }

    static func paragraph(at index: Int, in text: String) -> String {
        let paragraphs = text.components(separatedBy: .newlines)
        guard index < paragraphs.count else { return "" }
        return paragraphs[index]
    }

    /// 去掉支持字符以外的所有字符（空格、中文、字母等），被隔断的数字因此合并为整体
    private static func removeUnsupportedCharacters(from text: String) -> String {
        text.components(separatedBy: supportedCharacters.inverted).joined()
    }

    /// 收敛提取结果：以数字/负号/左括号开始、以数字/右括号结束，且至少包含一个数字；
    /// x/X 统一替换为乘号（^ 乘方与括号由解析器原生支持）
    private static func normalize(_ raw: String) -> String? {
        guard let startRange = raw.rangeOfCharacter(from: CharacterSet(charactersIn: "0123456789(-")),
              let endRange = raw.rangeOfCharacter(from: CharacterSet(charactersIn: "0123456789)"), options: .backwards),
              startRange.lowerBound <= endRange.lowerBound
        else { return nil }
        let trimmed = String(raw[startRange.lowerBound ... endRange.lowerBound])
        guard trimmed.contains(where: { $0.isNumber }) else { return nil }
        return trimmed
            .replacingOccurrences(of: "x", with: "*")
            .replacingOccurrences(of: "X", with: "*")
    }

    private static func formatNumber(_ value: Decimal) -> String {
        value == 0 ? "0" : String(describing: value)
    }
}

/// 轻量递归下降解析器：Decimal 精确十进制运算（38 位有效数字），自实现替代 MathParser。
/// 输入已在清洗阶段去除空白，解析器无需处理空格。
/// 语法：expression := term (('+'|'-') term)*
///       term       := unary (('*'|'/') unary)*
///       unary      := ('+'|'-') unary | power
///       power      := primary ('^' unary)?          乘方右结合，指数须为整数
///       primary    := number | '(' expression ')'
private struct DecimalExpressionParser {
    enum MathError: Error {
        case invalid          // 语法错误（如多小数点、残留非法片段）
        case divideByZero     // 除数为零
        case overflow         // 超出 Decimal 表示范围（38 位有效数字）
        case nonIntegerExponent  // 乘方指数非整数（Decimal 不支持小数次幂）
    }

    private let chars: [Character]
    private var position = 0

    init(_ input: String) {
        chars = Array(input)
    }

    mutating func parse() throws -> Decimal {
        let value = try expression()
        guard position == chars.count else { throw MathError.invalid }
        return value
    }

    private var current: Character? {
        position < chars.count ? chars[position] : nil
    }

    private mutating func expression() throws -> Decimal {
        var value = try term()
        while let op = current, op == "+" || op == "-" {
            position += 1
            let rhs = try term()
            value = try op == "+" ? checked(value + rhs, error: .overflow)
                : checked(value - rhs, error: .overflow)
        }
        return value
    }

    private mutating func term() throws -> Decimal {
        var value = try unary()
        while let op = current, op == "*" || op == "/" {
            position += 1
            let rhs = try unary()
            value = try op == "*" ? checked(value * rhs, error: .overflow)
                : checked(value / rhs, error: .divideByZero)
        }
        return value
    }

    /// 一元正负号优先级高于乘号、低于乘方（-2^2 = -4，2^-3 = 1/8）
    private mutating func unary() throws -> Decimal {
        if current == "-" {
            position += 1
            return try checked(-(unary()), error: .overflow)
        }
        if current == "+" {
            position += 1
            return try unary()
        }
        return try power()
    }

    private mutating func power() throws -> Decimal {
        let base = try primary()
        if current == "^" {
            position += 1
            let exponent = try unary()  // 右结合：2^3^2 = 2^(3^2)
            return try raise(base, to: exponent)
        }
        return base
    }

    private mutating func primary() throws -> Decimal {
        guard let current else { throw MathError.invalid }
        if current == "(" {
            position += 1
            let value = try expression()
            guard self.current == ")" else { throw MathError.invalid }
            position += 1
            return value
        }
        return try number()
    }

    private mutating func number() throws -> Decimal {
        var text = ""
        var dotSeen = false
        while let ch = current, ch.isASCII, ch.isNumber || (ch == "." && !dotSeen) {
            if ch == "." { dotSeen = true }
            text.append(ch)
            position += 1
        }
        guard text.contains(where: { $0.isNumber }) else { throw MathError.invalid }
        let value = NSDecimalNumber(string: text, locale: Locale(identifier: "en_US_POSIX")).decimalValue
        guard !value.isNaN else { throw MathError.invalid }
        return value
    }

    /// Decimal 乘方：仅支持整数次幂（快速幂）；小数次幂 Decimal 无法精确表示
    private func raise(_ base: Decimal, to exponent: Decimal) throws -> Decimal {
        var roundedExponent = Decimal()
        var source = exponent
        NSDecimalRound(&roundedExponent, &source, 0, .plain)
        guard roundedExponent == exponent else { throw MathError.nonIntegerExponent }
        guard exponent <= 999, exponent >= -999 else { throw MathError.overflow }
        guard let exponentInt = Int(exponent.description) else { throw MathError.overflow }

        let isNegative = exponentInt < 0
        var result = Decimal(1)
        var base = base
        var remaining = abs(exponentInt)
        while remaining > 0 {
            if remaining % 2 == 1 {
                result = try checked(result * base, error: .overflow)
            }
            remaining /= 2
            if remaining > 0 {
                base = try checked(base * base, error: .overflow)
            }
        }
        return isNegative ? try checked(1 / result, error: .divideByZero) : result
    }

    private func checked(_ value: Decimal, error: MathError) throws -> Decimal {
        guard !value.isNaN else { throw error }
        return value
    }
}
