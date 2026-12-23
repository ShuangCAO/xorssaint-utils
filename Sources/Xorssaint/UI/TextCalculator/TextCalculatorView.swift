// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// The calculator window's content: the paragraph editor with its results
/// column, over a footer bar (save status, current expression, pin, gear).
/// Ported from TextCal; colors follow `TextCalculatorPalette`, which tracks
/// Xorssaint's system colors unless the journal style is chosen.
struct TextCalculatorView: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var service = TextCalculatorService.shared
    @ObservedObject private var settings = TextCalculatorEditorSettings.shared
    @AppStorage(DefaultsKey.textCalculatorJournalStyle) private var journalStyle = false
    @State private var inputText = UserDefaults.standard.string(forKey: DefaultsKey.textCalculatorInputText) ?? ""
    @State private var saveTask: Task<Void, Never>?
    @State private var calcTask: Task<Void, Never>?
    @State private var isSavePending = false
    /// 段落下标 → 计算结果文本（只重算光标所在段落，其余沿用缓存）
    @State private var paragraphResults: [Int: String] = [:]
    @State private var paragraphCount = 0

    private var strings: TextCalculatorStrings {
        FeatureStrings.textCalculator(l10n.language)
    }

    private var palette: TextCalculatorPalette.Colors {
        TextCalculatorPalette.colors(journalStyle: journalStyle)
    }

    var body: some View {
        ZStack {
            // 全窗拖动基座：窗口边距、底栏文字等非交互区域按下即移动窗口；
            // 编辑区、结果列与按钮各自接管事件，外缘 6pt 热区仍归缩放。
            TextCalculatorDragHandle()

            VStack(spacing: 0) {
            // 主功能区：左侧文本编辑 + 右侧计算结果列，同一个滚动文档天然同步
            ParagraphedEditor(text: $inputText,
                              fontSize: settings.fontSize,
                              fontFamily: settings.fontFamily,
                              results: paragraphResults,
                              journalStyle: journalStyle)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color(nsColor: palette.border), lineWidth: 1)
                )
                .padding(.horizontal, TextCalculatorMetrics.horizontalPadding)
                .onChange(of: inputText) {
                    // 保存与计算使用独立的防抖任务
                    isSavePending = true
                    scheduleSave()
                    scheduleCalculation()
                }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
                    // 退出前兜底写入，避免防抖窗口内退出丢字
                    UserDefaults.standard.set(inputText, forKey: DefaultsKey.textCalculatorInputText)
                    isSavePending = false
                }
                .onAppear {
                    // 启动时对持久化恢复的文本做一次全量计算
                    paragraphResults = TextCalculatorEvaluator.calculateAll(text: inputText)
                    paragraphCount = inputText.components(separatedBy: .newlines).count
                }

            HStack {
                // 透明拖拽条只盖无交互的文本区：状态与当前算式；按钮必须留在
                // 覆盖范围之外，否则透明 NSView 的 hitTest 会吞掉它们的点击
                HStack {
                    Text(isSavePending ? strings.pendingIndicator : strings.savedIndicator)
                        .font(.caption)
                        .foregroundStyle(Color(nsColor: palette.mutedText))
                    Spacer()
                    Text(currentExpressionDisplay)
                        .font(.caption.monospaced())
                        .foregroundStyle(Color(nsColor: palette.results))
                        .lineLimit(1)
                    Spacer(minLength: 12)
                }
                .frame(maxWidth: .infinity)

                Button {
                    service.togglePinned()
                } label: {
                    Image(systemName: service.isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 11, weight: .medium))
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(service.isPinned
                                 ? Color(nsColor: palette.results)
                                 : Color(nsColor: palette.mutedText))
                .help(service.isPinned ? strings.unpinTitle : strings.pinTitle)
                .accessibilityLabel(service.isPinned ? strings.unpinTitle : strings.pinTitle)
                GearMenuButton(journalStyle: journalStyle)
                    .frame(width: 22, height: 22)
            }
            .padding(.leading, TextCalculatorMetrics.horizontalPadding)
            .padding(.trailing, 16)
            .padding(.vertical, 10)
            }
        }
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: palette.background))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color(nsColor: palette.border), lineWidth: 0.7)
        )
        .overlay(
            // 无边框面板的八向缩放热区，含最小尺寸钳制
            TextCalculatorResizeOverlay()
        )
    }

    /// 光标所在段落提取后的计算式（实时跟随输入与光标位置）
    private var currentExpressionDisplay: String {
        let index = TextCalculatorEvaluator.cursorParagraphIndex(
            for: inputText, cursorLocation: TextCalculatorEditorState.shared.selectionLocation
        )
        let expressions = TextCalculatorEvaluator.expressions(
            in: TextCalculatorEvaluator.paragraph(at: index, in: inputText)
        )
        return expressions.joined(separator: "  ")
    }

    /// 停止输入 saveDebounce 后写盘
    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task {
            try? await Task.sleep(for: TextCalculatorMetrics.saveDebounce)
            guard !Task.isCancelled else { return }
            UserDefaults.standard.set(inputText, forKey: DefaultsKey.textCalculatorInputText)
            isSavePending = false
        }
    }

    /// 停止输入 calculateDebounce 后重算：粘贴或段落数量变化时整体重算，
    /// 常规输入（数量不变）时只重算光标所在段落，其余段落沿用缓存
    private func scheduleCalculation() {
        calcTask?.cancel()
        calcTask = Task {
            try? await Task.sleep(for: TextCalculatorMetrics.calculateDebounce)
            guard !Task.isCancelled else { return }
            let paragraphs = inputText.components(separatedBy: .newlines)
            let editIndex = min(
                TextCalculatorEvaluator.cursorParagraphIndex(
                    for: inputText,
                    cursorLocation: TextCalculatorEditorState.shared.selectionLocation),
                max(paragraphs.count - 1, 0)
            )
            if TextCalculatorEditorState.shared.isPasting || paragraphs.count != paragraphCount {
                // 粘贴/段落数量变化可能同时改动多个段落：整体重算
                paragraphResults = TextCalculatorEvaluator.calculateAll(text: inputText)
            } else {
                // 常规输入：只重算光标所在段落，其余段落沿用缓存
                paragraphResults[editIndex] = TextCalculatorEvaluator.calculate(paragraph: paragraphs[editIndex])
            }
            TextCalculatorEditorState.shared.isPasting = false
            paragraphCount = paragraphs.count
        }
    }
}

// MARK: - 主功能区

/// 主功能区：左侧为持续输入的文本区（手动换行插入双换行分段），
/// 右侧为结果列，两者在同一个滚动文档里滚动天然同步。
private struct ParagraphedEditor: NSViewRepresentable {
    @Binding var text: String
    let fontSize: CGFloat
    /// 字体族（PostScript 名）
    let fontFamily: String
    /// 段落下标 → 计算结果文本（由外部缓存维护，只更新编辑中的段落）
    let results: [Int: String]
    let journalStyle: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let container = ParagraphEditorContainer()
        container.editor.delegate = context.coordinator
        configureEditor(container.editor)
        context.coordinator.container = container

        let scrollView = NSScrollView()
        scrollView.documentView = container
        scrollView.hasVerticalScroller = false // 不显示滚动条，滚动靠触控板/滚轮
        scrollView.hasHorizontalScroller = false
        scrollView.drawsBackground = true
        scrollView.backgroundColor = TextCalculatorPalette.colors(journalStyle: journalStyle).background
        scrollView.borderType = .noBorder
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let container = context.coordinator.container else { return }
        let colors = TextCalculatorPalette.colors(journalStyle: journalStyle)
        if container.journalStyle != journalStyle {
            container.journalStyle = journalStyle
            applyColors(to: container.editor, colors: colors)
            scrollView.backgroundColor = colors.background
            container.sideColumn.needsDisplay = true
        }
        // 结果未变化（如仅光标移动）时不重绘结果列
        if container.sideColumn.results != results {
            container.sideColumn.results = results
            container.sideColumn.needsDisplay = true
        }
        if container.editor.string != text {
            container.editor.string = text
            container.editor.refreshSize()
        }
        if container.editor.font?.fontName != fontFamily
            || container.editor.font?.pointSize != fontSize
        {
            container.editor.font = TextCalculatorMetrics.font(fontSize, family: fontFamily)
            container.sideColumn.needsDisplay = true
            container.editor.refreshSize()
        }
    }

    private func configureEditor(_ editor: ParagraphEditorView) {
        editor.isRichText = false
        editor.allowsUndo = true
        editor.drawsBackground = false // 背景由滚动容器统一着色
        editor.font = TextCalculatorMetrics.font(fontSize, family: fontFamily)
        applyColors(to: editor, colors: TextCalculatorPalette.colors(journalStyle: journalStyle))
        editor.insertionPointColor = TextCalculatorPalette.colors(journalStyle: journalStyle).results
        editor.isAutomaticQuoteSubstitutionEnabled = false
        editor.isAutomaticDashSubstitutionEnabled = false
        editor.isAutomaticTextReplacementEnabled = false
        editor.isContinuousSpellCheckingEnabled = false
        editor.isVerticallyResizable = false
        editor.isHorizontallyResizable = false
        editor.textContainerInset = NSSize(width: 10, height: 10)
        // 行间距加大一点（配置项），仅影响后续输入与整体默认样式
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = TextCalculatorMetrics.lineSpacing
        editor.defaultParagraphStyle = paragraphStyle
        if let textContainer = editor.textContainer {
            textContainer.widthTracksTextView = true
            textContainer.heightTracksTextView = false
            textContainer.containerSize = NSSize(width: 200, height: CGFloat.greatestFiniteMagnitude)
        }
    }

    private func applyColors(to editor: ParagraphEditorView, colors: TextCalculatorPalette.Colors) {
        editor.textColor = colors.text
        editor.insertionPointColor = colors.results
        if let selectionBackground = colors.selectionBackground {
            editor.selectedTextAttributes = [.backgroundColor: selectionBackground]
        } else {
            editor.selectedTextAttributes = [:]  // NSTextView 系统默认选区
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        private let text: Binding<String>
        weak var container: ParagraphEditorContainer?

        init(text: Binding<String>) {
            self.text = text
            super.init()
        }

        func textDidChange(_ notification: Notification) {
            guard let editor = notification.object as? ParagraphEditorView else { return }
            TextCalculatorEditorState.shared.selectionLocation = editor.selectedRange.location
            text.wrappedValue = editor.string
            editor.refreshSize()
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let editor = notification.object as? ParagraphEditorView else { return }
            TextCalculatorEditorState.shared.selectionLocation = editor.selectedRange.location
        }
    }
}

/// 文本视图：手动换行插入双换行分段。
private final class ParagraphEditorView: NSTextView {
    /// 文本变化后让容器按新内容高度重新布局
    func refreshSize() {
        superview?.needsLayout = true
    }

    /// 手动换行插入两个换行：第一行空行属于上一块，第二行开启新块，光标落在新块起始行
    override func insertNewline(_ sender: Any?) {
        insertText("\n\n", replacementRange: selectedRange())
    }

    /// 粘贴（含纯文本粘贴）可能同时改动多个段落：标记由粘贴引起，防抖计算时走全量重算
    override func paste(_ sender: Any?) {
        TextCalculatorEditorState.shared.isPasting = true
        super.paste(sender)
    }

    override func pasteAsPlainText(_ sender: Any?) {
        TextCalculatorEditorState.shared.isPasting = true
        super.pasteAsPlainText(sender)
    }

    /// 禁止拖放：文本拖入/拖出会绕过粘贴路径，计算逻辑无法感知，因此整体禁用
    override func dragSelection(with event: NSEvent, offset: NSSize, slideBack: Bool) -> Bool {
        false
    }

    override func performDragOperation(_ draggingInfo: any NSDraggingInfo) -> Bool {
        false // 拒绝一切拖放内容（文字、文件等）
    }

    fileprivate func preferredHeight() -> CGFloat {
        guard let textContainer, let layoutManager else { return bounds.height }
        layoutManager.ensureLayout(for: textContainer)
        let used = layoutManager.usedRect(for: textContainer)
        return used.height + 2 * textContainerInset.height
    }
}

/// 滚动文档容器：左文本 + 右侧结果列手动布局，分隔线可拖拽调节并持久化；
/// 高度取"内容高度"与"可见高度"的较大值。
private final class ParagraphEditorContainer: NSView {
    let editor: ParagraphEditorView
    /// 右侧结果列：在对应段落位置显示计算结果
    let sideColumn = SideColumnResultsView()
    /// 分隔线拖拽手柄：自带可见分隔线与更宽的透明热区
    private let splitHandle = SplitHandleView()
    /// 用户偏好的预留区宽度（拖拽后持久化；实际宽度受窗口宽度与最小文本宽钳制）
    private var preferredSideColumnWidth: CGFloat
    /// 当前配色模式：变化时由 updateNSView 重涂，并向结果列与分隔线传播
    var journalStyle = false {
        didSet {
            guard journalStyle != oldValue else { return }
            sideColumn.journalStyle = journalStyle
            splitHandle.journalStyle = journalStyle
            sideColumn.needsDisplay = true
            splitHandle.needsDisplay = true
        }
    }

    init() {
        editor = ParagraphEditorView(frame: .zero)
        // double(forKey:) 在键不存在时返回 0，必须先判键存在再读，否则默认值永远不生效
        let defaults = UserDefaults.standard
        let widthKey = DefaultsKey.textCalculatorSideColumnWidth
        if defaults.object(forKey: widthKey) != nil {
            let saved = defaults.double(forKey: widthKey)
            let withinLimits = saved >= TextCalculatorMetrics.sideColumnMinWidth
                && saved <= TextCalculatorMetrics.sideColumnMaxWidth
            preferredSideColumnWidth = withinLimits ? saved : TextCalculatorMetrics.sideColumnDefaultWidth
        } else {
            preferredSideColumnWidth = TextCalculatorMetrics.sideColumnDefaultWidth
        }
        super.init(frame: .zero)
        autoresizingMask = [.width]
        autoresizesSubviews = false
        addSubview(editor)
        addSubview(sideColumn)
        // 手柄最后添加保持在最上层，避免右侧结果列盖住手柄的右半热区
        addSubview(splitHandle)
        sideColumn.editor = editor

        splitHandle.currentSideWidth = { [weak self] containerWidth in
            self?.effectiveSideColumnWidth(containerWidth: containerWidth) ?? 0
        }
        splitHandle.onDrag = { [weak self] newSideWidth in
            guard let self else { return }
            let maxSide = max(bounds.width - TextCalculatorMetrics.minTextWidth,
                              TextCalculatorMetrics.sideColumnMinWidth)
            preferredSideColumnWidth = min(max(newSideWidth, TextCalculatorMetrics.sideColumnMinWidth), maxSide)
            needsLayout = true
        }
        splitHandle.onDragEnd = { [weak self] in
            guard let self else { return }
            UserDefaults.standard.set(
                Double(preferredSideColumnWidth),
                forKey: DefaultsKey.textCalculatorSideColumnWidth
            )
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isFlipped: Bool { true }

    override func layout() {
        super.layout()
        relayout()
    }

    /// 实际生效的预留区宽度：用户偏好受当前窗口宽度与最小文本宽钳制
    private func effectiveSideColumnWidth(containerWidth: CGFloat) -> CGFloat {
        min(preferredSideColumnWidth, max(containerWidth - TextCalculatorMetrics.minTextWidth, 0))
    }

    private func relayout() {
        let width = bounds.width
        let sideColumnWidth = effectiveSideColumnWidth(containerWidth: width)
        let textWidth = max(width - sideColumnWidth, 0)
        let contentHeight = editor.preferredHeight()
        let visibleHeight = enclosingScrollView?.contentView.bounds.height ?? 0
        // 结果块较长时扩展文档高度，避免结果底部超出窗口被遮挡
        let height = max(visibleHeight, contentHeight, sideColumn.requiredHeight)

        editor.setFrameSize(NSSize(width: textWidth, height: height))
        editor.setFrameOrigin(.zero)
        let handleWidth = TextCalculatorMetrics.splitHitZoneWidth
        splitHandle.setFrameSize(NSSize(width: handleWidth, height: height))
        splitHandle.setFrameOrigin(NSPoint(x: textWidth - handleWidth / 2, y: 0))
        sideColumn.setFrameSize(NSSize(width: sideColumnWidth, height: height))
        sideColumn.setFrameOrigin(NSPoint(x: textWidth, y: 0))

        if frame.height != height {
            // 更新文档高度，滚动范围随之变化；高度不变时不再触发，避免布局循环
            setFrameSize(NSSize(width: width, height: height))
        }
    }
}

/// 右侧结果列：在对应段落首行的位置显示其计算结果；
/// 悬停时反色并显示手型光标，点击复制该数字。
private final class SideColumnResultsView: NSView {
    weak var editor: ParagraphEditorView?
    /// 段落下标 → 结果文本
    var results: [Int: String] = [:] { didSet { needsDisplay = true } }
    /// 结果块所需的文档高度（绘制时更新），容器据此扩展高度避免底部遮挡
    private(set) var requiredHeight: CGFloat = 0

    private struct ResultItem {
        let index: Int
        let text: String
        let frame: NSRect
    }

    /// 绘制时记录各结果的命中区域，供悬停检测与光标矩形使用
    private var resultItems: [ResultItem] = []
    /// 当前悬停的段落下标
    private var hoveredIndex: Int? {
        didSet { needsDisplay = true }
    }

    /// 当前配色（journalStyle 由外部同步）
    var journalStyle = false

    override var isFlipped: Bool { true }

    init() {
        super.init(frame: .zero)
        addTrackingArea(
            NSTrackingArea(
                rect: .zero,
                options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                owner: self
            )
        )
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func mouseMoved(with event: NSEvent) {
        updateHover(with: event)
    }

    override func mouseEntered(with event: NSEvent) {
        updateHover(with: event)
    }

    override func mouseExited(with event: NSEvent) {
        setHover(nil)
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard let item = resultItems.first(where: { $0.frame.contains(point) }) else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(item.text, forType: .string)
    }

    private func updateHover(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        setHover(resultItems.first(where: { $0.frame.contains(point) })?.index)
    }

    private func setHover(_ index: Int?) {
        guard hoveredIndex != index else { return }
        hoveredIndex = index
    }

    override func resetCursorRects() {
        for item in resultItems {
            addCursorRect(item.frame, cursor: .pointingHand)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let colors = TextCalculatorPalette.colors(journalStyle: journalStyle)
        // 显式绘制与左侧一致的底色，避免透明合成的细微色差
        colors.background.setFill()
        bounds.fill()
        guard let editor, let layoutManager = editor.layoutManager,
              let storage = layoutManager.textStorage
        else { return }
        let inset = editor.textContainerInset
        // 结果字号与左侧正文一致（等宽数字便于对齐）
        let resultFontSize = editor.font?.pointSize ?? TextCalculatorMetrics.defaultFontSize
        let resultFont = TextCalculatorMetrics.font(resultFontSize,
                                                     family: TextCalculatorEditorSettings.shared.fontFamily)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: resultFont,
            .foregroundColor: colors.results,
        ]
        let hoverAttributes: [NSAttributedString.Key: Any] = [
            .font: resultFont,
            .foregroundColor: colors.hoverText,
        ]

        NSGraphicsContext.current?.saveGraphicsState()
        NSBezierPath(rect: bounds).addClip()

        var items: [ResultItem] = []
        let nsString = storage.string as NSString
        var location = 0
        var index = 0
        while location < nsString.length {
            let paragraphRange = nsString.paragraphRange(for: NSRange(location: location, length: 0))
            defer {
                location = NSMaxRange(paragraphRange)
                index += 1
            }
            guard let result = results[index], !result.isEmpty else { continue }
            // 段落首行的矩形（容器坐标，左上原点）
            let glyphRange = layoutManager.glyphRange(
                forCharacterRange: NSRange(location: paragraphRange.location, length: min(paragraphRange.length, 1)),
                actualCharacterRange: nil
            )
            guard glyphRange.length > 0 else { continue }
            var firstLineRect = NSRect.zero
            var found = false
            layoutManager.enumerateLineFragments(forGlyphRange: glyphRange) { _, lineRect, _, _, _ in
                if !found {
                    firstLineRect = lineRect
                    found = true
                }
            }
            guard found else { continue }

            let isHovered = hoveredIndex == index
            let drawingAttributes = isHovered ? hoverAttributes : attributes
            // 限制在列宽内自动换行，避免长数字被窗口裁切
            let maxWidth = max(bounds.width - 12 - 8, 40)
            let wrappedRect = (result as NSString).boundingRect(
                with: NSSize(width: maxWidth, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin],
                attributes: drawingAttributes
            )
            let x: CGFloat = 12 // 结果左对齐，固定边距
            // 结果块顶部与段落首行顶部对齐，向下排布；首段落贴顶时也不会被裁切
            let y = firstLineRect.minY + inset.height
            let frame = NSRect(x: x - 4, y: y - 2, width: wrappedRect.width + 8, height: wrappedRect.height + 4)

            if isHovered {
                // 反色：主色底 + 反色文字
                let background = NSBezierPath(roundedRect: frame, xRadius: 4, yRadius: 4)
                colors.hoverBackground.setFill()
                background.fill()
            }
            (result as NSString).draw(
                in: NSRect(x: x, y: y, width: maxWidth, height: wrappedRect.height + 4),
                withAttributes: drawingAttributes
            )
            items.append(ResultItem(index: index, text: result, frame: frame))
        }

        resultItems = items
        // 结果块所需的文档高度，容器据此扩展高度避免底部遮挡
        let neededHeight = (items.map { $0.frame.maxY }.max() ?? 0) + 4
        if requiredHeight != neededHeight {
            requiredHeight = neededHeight
            superview?.needsLayout = true
        }
        NSGraphicsContext.current?.restoreGraphicsState()
        window?.invalidateCursorRects(for: self)
    }
}

/// 分栏拖拽手柄：绘制可见分隔线并覆盖更宽的透明热区，悬停显示左右拖拽光标与高亮；
/// 拖动时实时回调新的预留区宽度，松手后回调持久化
private final class SplitHandleView: NSView {
    /// 拖拽起点查询：给定容器宽度返回当前预留区宽度
    var currentSideWidth: ((CGFloat) -> CGFloat)?
    /// 拖拽中实时回调新的预留区宽度（未钳制，由容器决定边界）
    var onDrag: ((CGFloat) -> Void)?
    /// 拖拽结束，持久化时机
    var onDragEnd: (() -> Void)?
    var journalStyle = false

    private var isHovering = false { didSet { needsDisplay = true } }
    private var dragStartSideWidth: CGFloat = 0
    private var dragStartMouseX: CGFloat = 0

    override var isFlipped: Bool { true }

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: TextCalculatorMetrics.splitHitZoneWidth, height: 28))
        addTrackingArea(
            NSTrackingArea(
                rect: .zero,
                options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                owner: self
            )
        )
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var mouseDownCanMoveWindow: Bool { false }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .resizeLeftRight)
    }

    override func mouseEntered(with event: NSEvent) { isHovering = true }

    override func mouseExited(with event: NSEvent) { isHovering = false }

    override func mouseDown(with event: NSEvent) {
        let containerWidth = superview?.bounds.width ?? 0
        dragStartMouseX = NSEvent.mouseLocation.x
        dragStartSideWidth = currentSideWidth?(containerWidth) ?? 0
    }

    override func mouseDragged(with event: NSEvent) {
        // 向右拖 dx 为正，预留区变窄
        onDrag?(dragStartSideWidth - (NSEvent.mouseLocation.x - dragStartMouseX))
    }

    override func mouseUp(with event: NSEvent) {
        onDragEnd?()
    }

    override func draw(_ dirtyRect: NSRect) {
        let colors = TextCalculatorPalette.colors(journalStyle: journalStyle)
        // 平时显示分隔线（边框色）；悬停时变为主色高亮线
        let lineWidth = TextCalculatorMetrics.splitLineWidth
        let lineColor = isHovering ? colors.results : colors.border
        lineColor.setFill()
        NSRect(x: bounds.midX.rounded(.down), y: bounds.minY, width: lineWidth, height: bounds.height).fill()
    }
}

// MARK: - 齿轮菜单

/// 齿轮按钮：点击弹出 NSMenu。普通菜单项点击会收起菜单，只有用视图型菜单项
/// 才能实现"加减号连点、菜单不消失"，所以整体用 NSMenu 而不是 SwiftUI Menu。
private struct GearMenuButton: NSViewRepresentable {
    let journalStyle: Bool

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSButton {
        let button = HoverGearButton(frame: .zero)
        button.image = NSImage(systemSymbolName: "gearshape",
                                accessibilityDescription: FeatureStrings.textCalculator(L10n.shared.language).title)
        button.isBordered = false
        button.imagePosition = .imageOnly
        button.contentTintColor = TextCalculatorPalette.colors(journalStyle: journalStyle).mutedText
        button.target = context.coordinator
        button.action = #selector(Coordinator.showMenu(_:))
        return button
    }

    func updateNSView(_ button: NSButton, context: Context) {
        button.contentTintColor = TextCalculatorPalette.colors(journalStyle: journalStyle).mutedText
    }

    /// 悬停时颜色加深的齿轮按钮
    final class HoverGearButton: NSButton {
        private var isHovering = false {
            didSet {
                contentTintColor = isHovering ? .labelColor : .secondaryLabelColor
            }
        }

        override init(frame frameRect: NSRect) {
            super.init(frame: frameRect)
            addTrackingArea(
                NSTrackingArea(
                    rect: .zero,
                    options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                    owner: self
                )
            )
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func mouseEntered(with event: NSEvent) { isHovering = true }

        override func mouseExited(with event: NSEvent) { isHovering = false }
    }

    final class Coordinator: NSObject {
        private let menuTarget = TextCalculatorGearMenuTarget()

        @objc func showMenu(_ sender: NSButton) {
            menuTarget.buildMenu().popUp(
                positioning: nil,
                at: NSPoint(x: sender.bounds.midX, y: sender.bounds.maxY + 2),
                in: sender
            )
        }
    }
}

/// 齿轮菜单的内容与动作：语法提示、手账风配色开关、字体族与字号调节。
private final class TextCalculatorGearMenuTarget: NSObject {
    private weak var fontLabel: NSTextField?
    private let strings = FeatureStrings.textCalculator(L10n.shared.language)

    /// 菜单行首的小图标（12pt）
    private func symbolImage(_ symbolName: String) -> NSImage? {
        let base = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)
        return base?.withSymbolConfiguration(.init(pointSize: 12, weight: .regular))
    }

    private func makeIconView(_ symbolName: String) -> NSImageView {
        let imageView = NSImageView()
        imageView.image = symbolImage(symbolName)
        imageView.contentTintColor = .secondaryLabelColor
        return imageView
    }

    @objc private func toggleJournalStyle() {
        UserDefaults.standard.set(
            !UserDefaults.standard.bool(forKey: DefaultsKey.textCalculatorJournalStyle),
            forKey: DefaultsKey.textCalculatorJournalStyle
        )
    }

    @objc private func increaseFontSize() {
        TextCalculatorEditorSettings.shared.increaseFontSize()
        fontLabel?.stringValue = currentFontSizeText
    }

    @objc private func decreaseFontSize() {
        TextCalculatorEditorSettings.shared.decreaseFontSize()
        fontLabel?.stringValue = currentFontSizeText
    }

    private var currentFontSizeText: String {
        "\(Int(TextCalculatorEditorSettings.shared.fontSize))"
    }

    func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self

        // 首行提示文本：与其他行同样式（行首图标 + 灰字），视图型菜单项无交互、悬停不高亮
        menu.addItem(makeHintRowItem())
        menu.addItem(.separator())

        let journalItem = NSMenuItem(
            title: strings.journalStyleTitle,
            action: #selector(toggleJournalStyle),
            keyEquivalent: ""
        )
        journalItem.image = symbolImage("paintpalette")
        journalItem.target = self
        journalItem.state = UserDefaults.standard.bool(forKey: DefaultsKey.textCalculatorJournalStyle)
            ? .on : .off
        menu.addItem(journalItem)
        menu.addItem(.separator())
        menu.addItem(makeFontFamilyItem())
        menu.addItem(makeFontRowItem())
        return menu
    }

    /// 提示行：行首信息图标 + 灰字，视图型菜单项无交互
    private func makeHintRowItem() -> NSMenuItem {
        let title = NSTextField(labelWithString: strings.syntaxHint)
        title.textColor = .secondaryLabelColor

        let row = NSStackView(views: [])
        row.orientation = .horizontal
        row.spacing = 10
        row.alignment = .centerY
        row.edgeInsets = NSEdgeInsets(top: 4, left: 16, bottom: 4, right: 16)
        row.setViews([makeIconView("info.circle"), title], in: .leading)
        row.setFrameSize(NSSize(width: 300, height: 28))

        let item = NSMenuItem()
        item.view = row
        return item
    }

    /// 字体选择：子菜单列出可选字体（勾选当前项；子菜单选择不影响父菜单）
    private func makeFontFamilyItem() -> NSMenuItem {
        let item = NSMenuItem(title: strings.fontFamilyTitle, action: nil, keyEquivalent: "")
        item.image = symbolImage("textformat")

        let submenu = NSMenu(title: strings.fontFamilyTitle)
        for family in TextCalculatorMetrics.fontFamilies {
            let subItem = NSMenuItem(
                title: family.name,
                action: #selector(selectFontFamily(_:)),
                keyEquivalent: ""
            )
            subItem.representedObject = family.postScript
            subItem.target = self
            subItem.state = family.postScript == TextCalculatorEditorSettings.shared.fontFamily ? .on : .off
            submenu.addItem(subItem)
        }
        item.submenu = submenu
        return item
    }

    @objc private func selectFontFamily(_ sender: NSMenuItem) {
        guard let postScript = sender.representedObject as? String else { return }
        TextCalculatorEditorSettings.shared.fontFamily = postScript
    }

    /// 字号行：标题在组件前方，随后左减号 + 数字 + 右加号；
    /// 作为视图型菜单项点击不会收起菜单，可连续调节
    private func makeFontRowItem() -> NSMenuItem {
        let title = NSTextField(labelWithString: strings.fontSizeTitle)
        title.textColor = .secondaryLabelColor
        let label = NSTextField(labelWithString: "\(Int(TextCalculatorEditorSettings.shared.fontSize))")
        label.textColor = .labelColor
        label.alignment = .center
        label.widthAnchor.constraint(greaterThanOrEqualToConstant: 30).isActive = true
        fontLabel = label

        let minus = NSButton(title: "－", target: self, action: #selector(decreaseFontSize))
        let plus = NSButton(title: "＋", target: self, action: #selector(increaseFontSize))
        for button in [minus, plus] {
            button.bezelStyle = .rounded
            button.controlSize = .small
            button.font = NSFont.systemFont(ofSize: 13)
        }

        // 字号快捷键提示，与窗口内的 ⌘＝/⌘－ 监听保持一致
        let shortcutHint = NSTextField(labelWithString: "⌘＋ / ⌘－")
        shortcutHint.font = NSFont.systemFont(ofSize: 11)
        shortcutHint.textColor = .secondaryLabelColor

        let row = NSStackView(views: [])
        row.orientation = .horizontal
        row.spacing = 10
        row.alignment = .centerY
        row.edgeInsets = NSEdgeInsets(top: 4, left: 16, bottom: 4, right: 16)
        row.setViews([makeIconView("textformat.size"), title, minus, label, plus], in: .leading)
        row.addView(shortcutHint, in: .trailing)
        row.setFrameSize(NSSize(width: 300, height: 28))

        let item = NSMenuItem()
        item.view = row
        return item
    }
}

extension TextCalculatorGearMenuTarget: NSMenuDelegate {}

// MARK: - 窗口拖动与缩放

/// 透明拖拽条：覆盖底栏，拖动即移动整个窗口，编辑区仍归文本选择。
private struct TextCalculatorDragHandle: NSViewRepresentable {
    func makeNSView(context: Context) -> DragHandleView {
        DragHandleView()
    }

    func updateNSView(_ nsView: DragHandleView, context: Context) {}

    final class DragHandleView: NSView {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            window?.performDrag(with: event)
        }
    }
}

/// 无边框面板的八向缩放热区，含最小尺寸钳制（最小值取 TextCalculatorPanelSize.min）。
private struct TextCalculatorResizeOverlay: NSViewRepresentable {
    func makeNSView(context: Context) -> ResizeBorderOverlayView {
        ResizeBorderOverlayView()
    }

    func updateNSView(_ nsView: ResizeBorderOverlayView, context: Context) {}

    final class ResizeBorderOverlayView: NSView {
        private let borderThickness: CGFloat = 6
        private let cornerSize: CGFloat = 12

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func resetCursorRects() {
            guard bounds.width > cornerSize * 2, bounds.height > cornerSize * 2 else { return }

            let bottomLeft = NSRect(x: 0, y: 0, width: cornerSize, height: cornerSize)
            let bottomRight = NSRect(x: bounds.maxX - cornerSize, y: 0, width: cornerSize, height: cornerSize)
            let topLeft = NSRect(x: 0, y: bounds.maxY - cornerSize, width: cornerSize, height: cornerSize)
            let topRight = NSRect(x: bounds.maxX - cornerSize, y: bounds.maxY - cornerSize,
                                  width: cornerSize, height: cornerSize)

            let left = NSRect(x: 0, y: cornerSize, width: borderThickness, height: bounds.height - cornerSize * 2)
            let right = NSRect(x: bounds.maxX - borderThickness, y: cornerSize,
                               width: borderThickness, height: bounds.height - cornerSize * 2)
            let bottom = NSRect(x: cornerSize, y: 0, width: bounds.width - cornerSize * 2, height: borderThickness)
            let top = NSRect(x: cornerSize, y: bounds.maxY - borderThickness,
                             width: bounds.width - cornerSize * 2, height: borderThickness)

            addCursorRect(left, cursor: .resizeLeftRight)
            addCursorRect(right, cursor: .resizeLeftRight)
            addCursorRect(top, cursor: .resizeUpDown)
            addCursorRect(bottom, cursor: .resizeUpDown)

            addCursorRect(topLeft, cursor: .resizeLeftRight)
            addCursorRect(topRight, cursor: .resizeLeftRight)
            addCursorRect(bottomLeft, cursor: .resizeLeftRight)
            addCursorRect(bottomRight, cursor: .resizeLeftRight)
        }

        override func hitTest(_ point: NSPoint) -> NSView? {
            let local = superview != nil ? convert(point, from: superview) : convert(point, from: nil)
            guard bounds.contains(local) else { return nil }

            if resizeEdge(at: local) != nil {
                return self
            }
            return nil
        }

        private enum ResizeEdge {
            case left, right, top, bottom, topLeft, topRight, bottomLeft, bottomRight
        }

        private func resizeEdge(at point: NSPoint) -> ResizeEdge? {
            let isLeft = point.x <= borderThickness
            let isRight = point.x >= bounds.width - borderThickness
            let isBottom = point.y <= borderThickness
            let isTop = point.y >= bounds.height - borderThickness

            let isCornerLeft = point.x <= cornerSize
            let isCornerRight = point.x >= bounds.width - cornerSize
            let isCornerBottom = point.y <= cornerSize
            let isCornerTop = point.y >= bounds.height - cornerSize

            if isCornerLeft && isCornerTop { return .topLeft }
            if isCornerRight && isCornerTop { return .topRight }
            if isCornerLeft && isCornerBottom { return .bottomLeft }
            if isCornerRight && isCornerBottom { return .bottomRight }

            if isLeft { return .left }
            if isRight { return .right }
            if isTop { return .top }
            if isBottom { return .bottom }

            return nil
        }

        override func mouseDown(with event: NSEvent) {
            let point = convert(event.locationInWindow, from: nil)
            guard let window, let edge = resizeEdge(at: point) else {
                super.mouseDown(with: event)
                return
            }

            let initialFrame = window.frame
            let initialMouse = NSEvent.mouseLocation
            let minWidth = TextCalculatorPanelSize.min.width
            let minHeight = TextCalculatorPanelSize.min.height

            while true {
                guard let nextEvent = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) else { break }
                if nextEvent.type == .leftMouseUp { break }

                let currentMouse = NSEvent.mouseLocation
                let deltaX = currentMouse.x - initialMouse.x
                let deltaY = currentMouse.y - initialMouse.y

                var newFrame = initialFrame

                switch edge {
                case .left:
                    let clampedDeltaX = min(deltaX, initialFrame.width - minWidth)
                    newFrame.origin.x = initialFrame.origin.x + clampedDeltaX
                    newFrame.size.width = initialFrame.width - clampedDeltaX

                case .right:
                    newFrame.size.width = max(minWidth, initialFrame.width + deltaX)

                case .top:
                    newFrame.size.height = max(minHeight, initialFrame.height + deltaY)

                case .bottom:
                    let clampedDeltaY = min(deltaY, initialFrame.height - minHeight)
                    newFrame.origin.y = initialFrame.origin.y + clampedDeltaY
                    newFrame.size.height = initialFrame.height - clampedDeltaY

                case .topLeft:
                    let clampedDeltaX = min(deltaX, initialFrame.width - minWidth)
                    newFrame.origin.x = initialFrame.origin.x + clampedDeltaX
                    newFrame.size.width = initialFrame.width - clampedDeltaX
                    newFrame.size.height = max(minHeight, initialFrame.height + deltaY)

                case .topRight:
                    newFrame.size.width = max(minWidth, initialFrame.width + deltaX)
                    newFrame.size.height = max(minHeight, initialFrame.height + deltaY)

                case .bottomLeft:
                    let clampedDeltaX = min(deltaX, initialFrame.width - minWidth)
                    let clampedDeltaY = min(deltaY, initialFrame.height - minHeight)
                    newFrame.origin.x = initialFrame.origin.x + clampedDeltaX
                    newFrame.size.width = initialFrame.width - clampedDeltaX
                    newFrame.origin.y = initialFrame.origin.y + clampedDeltaY
                    newFrame.size.height = initialFrame.height - clampedDeltaY

                case .bottomRight:
                    let clampedDeltaY = min(deltaY, initialFrame.height - minHeight)
                    newFrame.size.width = max(minWidth, initialFrame.width + deltaX)
                    newFrame.origin.y = initialFrame.origin.y + clampedDeltaY
                    newFrame.size.height = initialFrame.height - clampedDeltaY
                }

                window.setFrame(newFrame, display: true, animate: false)
            }

            TextCalculatorPanelSize.save(window.contentRect(forFrameRect: window.frame).size)
        }
    }
}
