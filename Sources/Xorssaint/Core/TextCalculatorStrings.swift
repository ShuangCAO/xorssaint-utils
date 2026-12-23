// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

struct TextCalculatorStrings {
    let title: String
    let panelCaption: String
    let openButton: String
    let savedIndicator: String
    let pendingIndicator: String
    let syntaxHint: String
    let fontFamilyTitle: String
    let fontSizeTitle: String
    let journalStyleTitle: String
    let pinTitle: String
    let unpinTitle: String
}

extension FeatureStrings {
    static func textCalculator(_ language: AppLanguage) -> TextCalculatorStrings {
        switch language {
        case .enUS: return .enUS
        case .ptBR: return .ptBR
        case .tr: return .tr
        case .ru: return .ru
        case .es: return .es
        case .sk: return .sk
        case .de: return .de
        case .fr: return .fr
        case .it: return .it
        case .ja: return .ja
        case .ko: return .ko
        case .zhHans: return .zhHans
        case .zhTW: return .zhTW
        case .zhHK: return .zhHK
        case .uk: return .uk
        }
    }
}

extension TextCalculatorStrings {
    static let enUS = TextCalculatorStrings(
        title: "InkCalc",
        panelCaption: "Write numbers among your words: every paragraph shows its result beside it, and a click copies a result.",
        openButton: "Open InkCalc",
        savedIndicator: "Saved",
        pendingIndicator: "Unsaved",
        syntaxHint: "x/X multiply, ^ raises to a power",
        fontFamilyTitle: "Font",
        fontSizeTitle: "Size",
        journalStyleTitle: "Journal palette",
        pinTitle: "Pin the window",
        unpinTitle: "Unpin"
    )

    static let zhHans = TextCalculatorStrings(
        title: "随算",
        panelCaption: "在文字里随手写数字：每个段落旁实时显示计算结果，点击结果即可复制。",
        openButton: "打开随算",
        savedIndicator: "已保存",
        pendingIndicator: "未保存",
        syntaxHint: "x/X为乘法运算，^为乘方运算",
        fontFamilyTitle: "字体",
        fontSizeTitle: "字号",
        journalStyleTitle: "手账风配色",
        pinTitle: "钉住窗口",
        unpinTitle: "取消钉住"
    )

    static let zhTW = TextCalculatorStrings(
        title: "隨算",
        panelCaption: "在文字裡隨手寫數字：每個段落旁即時顯示計算結果，點一下結果即可複製。",
        openButton: "打開隨算",
        savedIndicator: "已儲存",
        pendingIndicator: "未儲存",
        syntaxHint: "x/X 為乘法運算，^ 為乘方運算",
        fontFamilyTitle: "字體",
        fontSizeTitle: "字號",
        journalStyleTitle: "手帳風配色",
        pinTitle: "釘選視窗",
        unpinTitle: "取消釘選"
    )

    static let zhHK = TextCalculatorStrings(
        title: "隨算",
        panelCaption: "喺文字入面隨手寫數字：每個段落旁即時顯示計算結果，撳一下結果即可複製。",
        openButton: "打開隨算",
        savedIndicator: "已儲存",
        pendingIndicator: "未儲存",
        syntaxHint: "x/X 為乘法運算，^ 為乘方運算",
        fontFamilyTitle: "字體",
        fontSizeTitle: "字號",
        journalStyleTitle: "手帳風配色",
        pinTitle: "釘選視窗",
        unpinTitle: "取消釘選"
    )

    static let ja = TextCalculatorStrings(
        title: "随算",
        panelCaption: "文章の中に数字を書くと、各段落の横に計算結果が表示されます。結果をクリックしてコピーできます。",
        openButton: "随算を開く",
        savedIndicator: "保存済み",
        pendingIndicator: "未保存",
        syntaxHint: "x/X は乗算、^ はべき乗",
        fontFamilyTitle: "フォント",
        fontSizeTitle: "サイズ",
        journalStyleTitle: "ジャーナル配色",
        pinTitle: "ウィンドウをピン留め",
        unpinTitle: "ピン留めを解除"
    )

    static let ko = TextCalculatorStrings(
        title: "인크계산",
        panelCaption: "글 사이에 숫자를 적으면 각 단락 옆에 계산 결과가 표시됩니다. 결과를 클릭하면 복사됩니다.",
        openButton: "인크계산 열기",
        savedIndicator: "저장됨",
        pendingIndicator: "저장 안 됨",
        syntaxHint: "x/X는 곱셈, ^는 거듭제곱",
        fontFamilyTitle: "글꼴",
        fontSizeTitle: "크기",
        journalStyleTitle: "저널 색상",
        pinTitle: "창 고정",
        unpinTitle: "고정 해제"
    )

    static let de = TextCalculatorStrings(
        title: "InkCalc",
        panelCaption: "Schreibe Zahlen zwischen deinen Worten: Neben jedem Absatz steht sein Ergebnis, ein Klick kopiert es.",
        openButton: "InkCalc öffnen",
        savedIndicator: "Gesichert",
        pendingIndicator: "Ungesichert",
        syntaxHint: "x/X multipliziert, ^ potenziert",
        fontFamilyTitle: "Schrift",
        fontSizeTitle: "Größe",
        journalStyleTitle: "Notizbuch-Palette",
        pinTitle: "Fenster anheften",
        unpinTitle: "Lösen"
    )

    static let fr = TextCalculatorStrings(
        title: "InkCalc",
        panelCaption: "Écris des nombres au fil de ton texte\u{00A0}: chaque paragraphe affiche son résultat à côté, un clic le copie.",
        openButton: "Ouvrir InkCalc",
        savedIndicator: "Enregistré",
        pendingIndicator: "Non enregistré",
        syntaxHint: "x/X multiplie, ^ élève à la puissance",
        fontFamilyTitle: "Police",
        fontSizeTitle: "Taille",
        journalStyleTitle: "Palette carnet",
        pinTitle: "Épingler la fenêtre",
        unpinTitle: "Désépingler"
    )

    static let es = TextCalculatorStrings(
        title: "InkCalc",
        panelCaption: "Escribe números entre tus palabras: cada párrafo muestra su resultado al lado, y un clic lo copia.",
        openButton: "Abrir InkCalc",
        savedIndicator: "Guardado",
        pendingIndicator: "Sin guardar",
        syntaxHint: "x/X multiplica, ^ eleva a una potencia",
        fontFamilyTitle: "Fuente",
        fontSizeTitle: "Tamaño",
        journalStyleTitle: "Paleta de cuaderno",
        pinTitle: "Fijar la ventana",
        unpinTitle: "Quitar fijado"
    )

    static let it = TextCalculatorStrings(
        title: "InkCalc",
        panelCaption: "Scrivi numeri tra le parole: ogni paragrafo mostra il suo risultato accanto, un clic lo copia.",
        openButton: "Apri InkCalc",
        savedIndicator: "Salvato",
        pendingIndicator: "Non salvato",
        syntaxHint: "x/X moltiplica, ^ eleva a potenza",
        fontFamilyTitle: "Carattere",
        fontSizeTitle: "Dimensione",
        journalStyleTitle: "Palette quaderno",
        pinTitle: "Fissa la finestra",
        unpinTitle: "Sblocca"
    )

    static let ptBR = TextCalculatorStrings(
        title: "InkCalc",
        panelCaption: "Escreva números no meio do texto: cada parágrafo mostra seu resultado ao lado, e um clique o copia.",
        openButton: "Abrir o InkCalc",
        savedIndicator: "Salvo",
        pendingIndicator: "Não salvo",
        syntaxHint: "x/X multiplica, ^ eleva à potência",
        fontFamilyTitle: "Fonte",
        fontSizeTitle: "Tamanho",
        journalStyleTitle: "Paleta de caderno",
        pinTitle: "Fixar a janela",
        unpinTitle: "Desafixar"
    )

    static let tr = TextCalculatorStrings(
        title: "InkCalc",
        panelCaption: "Kelimelerin arasına sayı yaz: her paragrafın yanında sonucu görünür, bir tıklamayla kopyalanır.",
        openButton: "InkCalc’i aç",
        savedIndicator: "Kaydedildi",
        pendingIndicator: "Kaydedilmedi",
        syntaxHint: "x/X çarpar, ^ kuvvet alır",
        fontFamilyTitle: "Yazı tipi",
        fontSizeTitle: "Boyut",
        journalStyleTitle: "Günlük paleti",
        pinTitle: "Pencereyi sabitle",
        unpinTitle: "Sabitlemeyi kaldır"
    )

    static let ru = TextCalculatorStrings(
        title: "InkCalc",
        panelCaption: "Пишите числа среди текста: рядом с каждым абзацем появляется результат, клик копирует его.",
        openButton: "Открыть InkCalc",
        savedIndicator: "Сохранено",
        pendingIndicator: "Не сохранено",
        syntaxHint: "x/X умножает, ^ возводит в степень",
        fontFamilyTitle: "Шрифт",
        fontSizeTitle: "Размер",
        journalStyleTitle: "Палитра блокнота",
        pinTitle: "Закрепить окно",
        unpinTitle: "Открепить"
    )

    static let uk = TextCalculatorStrings(
        title: "InkCalc",
        panelCaption: "Пишіть числа серед тексту: поруч із кожним абзацом з’являється результат, клік копіює його.",
        openButton: "Відкрити InkCalc",
        savedIndicator: "Збережено",
        pendingIndicator: "Не збережено",
        syntaxHint: "x/X множить, ^ підносить до степеня",
        fontFamilyTitle: "Шрифт",
        fontSizeTitle: "Розмір",
        journalStyleTitle: "Палітра зошита",
        pinTitle: "Закріпити вікно",
        unpinTitle: "Відкріпити"
    )

    static let sk = TextCalculatorStrings(
        title: "InkCalc",
        panelCaption: "Píš čísla medzi slovami: vedľa každého odstavca sa zobrazí výsledok, kliknutím ho skopíruješ.",
        openButton: "Otvoriť InkCalc",
        savedIndicator: "Uložené",
        pendingIndicator: "Neuložené",
        syntaxHint: "x/X násobí, ^ umocňuje",
        fontFamilyTitle: "Písmo",
        fontSizeTitle: "Veľkosť",
        journalStyleTitle: "Paleta zápisníka",
        pinTitle: "Pripnúť okno",
        unpinTitle: "Odopnúť"
    )
}
