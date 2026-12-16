import Cocoa

class WindowSwitcherPanel: NSPanel {
    private var windows: [WindowInfo] = []
    private var selectedIndex: Int = 0
    private var onSelect: ((WindowInfo) -> Void)?
    private var iconProvider: ((WindowInfo) -> NSImage?)?
    private var rows: [WindowRow] = []
    private let rowHeight: CGFloat = 46
    private var scrollView: NSScrollView?
    private var countLabel: NSTextField?
    private var appWindowCounts: [String: Int] = [:]

    init(
        windows: [WindowInfo],
        selectedIndex: Int,
        isSameAppMode: Bool,
        iconProvider: @escaping (WindowInfo) -> NSImage?,
        onSelect: @escaping (WindowInfo) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.windows = windows
        self.selectedIndex = selectedIndex
        self.iconProvider = iconProvider
        self.onSelect = onSelect
        self.appWindowCounts = Dictionary(grouping: windows, by: { $0.appKey }).mapValues(\.count)

        let titleHeight: CGFloat = 54
        let footerHeight: CGFloat = 36
        let panelWidth: CGFloat = 720
        let listPaddingV: CGFloat = 6
        let visibleRows = max(1, min(windows.count, 9))

        let listHeight = CGFloat(visibleRows) * 46 + listPaddingV * 2
        let panelHeight = titleHeight + listHeight + footerHeight

        super.init(
            contentRect: NSRect(x: 0, y: 0, width: panelWidth, height: panelHeight),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        backgroundColor = .clear
        isOpaque = false
        ignoresMouseEvents = false
        hasShadow = true
        appearance = SettingsManager.shared.resolvedAppearance()

        setupUI(
            isSameAppMode: isSameAppMode,
            panelWidth: panelWidth,
            panelHeight: panelHeight,
            titleHeight: titleHeight,
            listHeight: listHeight,
            listPaddingV: listPaddingV,
            footerHeight: footerHeight
        )
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override var acceptsFirstResponder: Bool { true }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown, !isKeyWindow { makeKey() }
        super.sendEvent(event)
    }

    private func setupUI(
        isSameAppMode: Bool,
        panelWidth: CGFloat,
        panelHeight: CGFloat,
        titleHeight: CGFloat,
        listHeight: CGFloat,
        listPaddingV: CGFloat,
        footerHeight: CGFloat
    ) {
        let container = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: panelWidth, height: panelHeight))
        container.material = .popover
        container.blendingMode = .behindWindow
        container.state = .active
        container.maskImage = Self.makeRoundedMaskImage(cornerRadius: 14)
        container.wantsLayer = true
        container.layer?.cornerRadius = 14
        container.layer?.masksToBounds = true
        container.layer?.borderWidth = 1
        let currentAppearance = self.effectiveAppearance
        currentAppearance.performAsCurrentDrawingAppearance {
            container.layer?.borderColor = Theme.panelBorder(for: currentAppearance).cgColor
        }

        let headerY = panelHeight - titleHeight + 16
        let titleLabel = NSTextField(frame: NSRect(x: 20, y: headerY, width: 300, height: 22))
        titleLabel.stringValue = "PurelyTab"
        titleLabel.font = NSFont.systemFont(ofSize: 15, weight: .semibold)
        titleLabel.textColor = Theme.primaryText
        titleLabel.isBezeled = false; titleLabel.isEditable = false; titleLabel.drawsBackground = false
        container.addSubview(titleLabel)

        let countLabel = NSTextField(frame: NSRect(x: panelWidth - 140, y: headerY + 2, width: 120, height: 18))
        countLabel.stringValue = "\(windows.count) 个窗口"
        countLabel.font = NSFont.systemFont(ofSize: 12, weight: .regular)
        countLabel.textColor = Theme.secondaryText
        countLabel.alignment = .right
        countLabel.isBezeled = false; countLabel.isEditable = false; countLabel.drawsBackground = false
        container.addSubview(countLabel)
        self.countLabel = countLabel

        let headerBorder = NSView(frame: NSRect(x: 16, y: panelHeight - titleHeight, width: panelWidth - 32, height: 1))
        headerBorder.wantsLayer = true
        currentAppearance.performAsCurrentDrawingAppearance {
            headerBorder.layer?.backgroundColor = Theme.subtleDivider(for: currentAppearance).cgColor
        }
        container.addSubview(headerBorder)

        let listX: CGFloat = 10
        let listY: CGFloat = footerHeight
        let listWidth = panelWidth - listX * 2
        let contentHeight = CGFloat(windows.count) * rowHeight + listPaddingV * 2
        let hasScroller = contentHeight > listHeight
        let listView = NSView(frame: NSRect(x: 0, y: 0, width: listWidth, height: contentHeight))
        listView.wantsLayer = true

        let rowTrailingInset: CGFloat = hasScroller ? 14 : 4
        for (index, window) in windows.enumerated() {
            let y = contentHeight - listPaddingV - CGFloat(index + 1) * rowHeight
            let row = WindowRow(
                frame: NSRect(x: 4, y: y + 1, width: listWidth - 4 - rowTrailingInset, height: rowHeight - 2),
                index: index,
                windowInfo: window,
                appWindowCount: appWindowCounts[window.appKey] ?? 1,
                usageCount: WindowHistoryManager.shared.usageCount(for: window),
                appIcon: iconProvider?(window),
                isSelected: index == selectedIndex
            )
            row.onTap = { [weak self] in self?.selectRow(at: index) }
            rows.append(row)
            listView.addSubview(row)
        }

        let scrollView = NSScrollView(frame: NSRect(x: listX, y: listY, width: listWidth, height: listHeight))
        scrollView.drawsBackground = false; scrollView.backgroundColor = .clear
        scrollView.hasVerticalScroller = hasScroller
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .overlay
        scrollView.wantsLayer = true
        scrollView.layer?.cornerRadius = 10; scrollView.layer?.masksToBounds = true
        scrollView.documentView = listView
        self.scrollView = scrollView
        container.addSubview(scrollView)

        let footerBorder = NSView(frame: NSRect(x: 16, y: footerHeight - 1, width: panelWidth - 32, height: 1))
        footerBorder.wantsLayer = true
        currentAppearance.performAsCurrentDrawingAppearance {
            footerBorder.layer?.backgroundColor = Theme.subtleDivider(for: currentAppearance).cgColor
        }
        container.addSubview(footerBorder)

        let footerLabel = NSTextField(frame: NSRect(x: 20, y: 9, width: 200, height: 18))
        footerLabel.stringValue = isSameAppMode ? "同应用窗口" : "切换窗口"
        footerLabel.font = NSFont.systemFont(ofSize: 11.5, weight: .medium)
        footerLabel.textColor = Theme.secondaryText
        footerLabel.isBezeled = false; footerLabel.isEditable = false; footerLabel.drawsBackground = false
        container.addSubview(footerLabel)

        let hintLabel = NSTextField(frame: NSRect(x: panelWidth - 340, y: 9, width: 320, height: 18))
        hintLabel.stringValue = "1-9 直达  ·  Tab 切换  ·  ↑↓ 选择  ·  Enter 确认"
        hintLabel.font = NSFont.systemFont(ofSize: 11, weight: .regular)
        hintLabel.textColor = Theme.tertiaryText
        hintLabel.alignment = .right
        hintLabel.isBezeled = false; hintLabel.isEditable = false; hintLabel.drawsBackground = false
        container.addSubview(hintLabel)

        self.contentView = container
        scrollSelectionToVisible(selectedIndex)
    }

    func updateSelection(_ newIndex: Int) {
        guard newIndex >= 0 && newIndex < windows.count, newIndex != selectedIndex else { return }
        if selectedIndex < rows.count { rows[selectedIndex].setSelected(false) }
        rows[newIndex].setSelected(true)
        selectedIndex = newIndex
        scrollSelectionToVisible(newIndex)
    }

    func updateWindows(_ newWindows: [WindowInfo], selectedIndex newSelectedIndex: Int) {
        print("[Panel] updateWindows called: \(newWindows.count) windows, selected=\(newSelectedIndex)")
        guard newWindows.count > 0 else {
            print("[Panel] No windows to update")
            return
        }

        windows = newWindows
        selectedIndex = newSelectedIndex
        appWindowCounts = Dictionary(grouping: windows, by: { $0.appKey }).mapValues(\.count)
        countLabel?.stringValue = "\(windows.count) 个窗口"

        // 重建行视图
        guard let scrollView = scrollView,
              let documentView = scrollView.documentView else {
            print("[Panel] No scrollView or documentView")
            return
        }

        print("[Panel] Rebuilding \(newWindows.count) rows")

        // 移除旧行
        for row in rows {
            row.removeFromSuperview()
        }
        rows.removeAll()

        // 创建新行
        let listPaddingV: CGFloat = 6
        let contentHeight = CGFloat(windows.count) * rowHeight + listPaddingV * 2
        documentView.setFrameSize(NSSize(width: documentView.bounds.width, height: contentHeight))
        let hasScroller = contentHeight > scrollView.bounds.height
        scrollView.hasVerticalScroller = hasScroller
        let rowTrailingInset: CGFloat = hasScroller ? 14 : 4

        let listWidth = documentView.bounds.width
        for (index, window) in windows.enumerated() {
            let y = contentHeight - listPaddingV - CGFloat(index + 1) * rowHeight
            let row = WindowRow(
                frame: NSRect(x: 4, y: y + 1, width: listWidth - 4 - rowTrailingInset, height: rowHeight - 2),
                index: index,
                windowInfo: window,
                appWindowCount: appWindowCounts[window.appKey] ?? 1,
                usageCount: WindowHistoryManager.shared.usageCount(for: window),
                appIcon: iconProvider?(window),
                isSelected: index == selectedIndex
            )
            row.onTap = { [weak self] in self?.selectRow(at: index) }
            rows.append(row)
            documentView.addSubview(row)
        }

        print("[Panel] Rows rebuilt, scrolling to \(selectedIndex)")
        scrollSelectionToVisible(selectedIndex)
    }

    private func selectRow(at index: Int) {
        guard index >= 0 && index < windows.count else { return }
        onSelect?(windows[index])
    }

    private func scrollSelectionToVisible(_ index: Int) {
        guard index >= 0 && index < rows.count,
              let documentView = scrollView?.documentView,
              let clipView = scrollView?.contentView else { return }
        let rowFrame = rows[index].frame
        if !clipView.documentVisibleRect.contains(rowFrame) {
            documentView.scrollToVisible(rowFrame.insetBy(dx: 0, dy: -2))
        }
    }

    private static func makeRoundedMaskImage(cornerRadius: CGFloat) -> NSImage {
        let edge = cornerRadius * 2 + 2
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: cornerRadius, left: cornerRadius, bottom: cornerRadius, right: cornerRadius)
        image.resizingMode = .stretch
        return image
    }
}

private extension WindowInfo {
    var appKey: String { bundleIdentifier ?? ownerName }
}

private enum Theme {
    static func isDark(_ appearance: NSAppearance) -> Bool {
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }
    static func panelBorder(for appearance: NSAppearance) -> NSColor {
        isDark(appearance) ? NSColor.white.withAlphaComponent(0.14) : NSColor.black.withAlphaComponent(0.10)
    }
    static func subtleDivider(for appearance: NSAppearance) -> NSColor {
        isDark(appearance) ? NSColor.white.withAlphaComponent(0.10) : NSColor.black.withAlphaComponent(0.07)
    }
    static func selectedRow(for appearance: NSAppearance) -> NSColor {
        isDark(appearance) ? NSColor.white.withAlphaComponent(0.14) : NSColor.black.withAlphaComponent(0.09)
    }
    static func hoveredRow(for appearance: NSAppearance) -> NSColor {
        isDark(appearance) ? NSColor.white.withAlphaComponent(0.07) : NSColor.black.withAlphaComponent(0.04)
    }
    static func badgeBackground(for appearance: NSAppearance) -> NSColor {
        isDark(appearance) ? NSColor.white.withAlphaComponent(0.12) : NSColor.black.withAlphaComponent(0.08)
    }
    static func selectedBadgeBackground(for appearance: NSAppearance) -> NSColor {
        isDark(appearance) ? NSColor.white.withAlphaComponent(0.22) : NSColor.black.withAlphaComponent(0.14)
    }
    static func badgeText(for appearance: NSAppearance) -> NSColor {
        isDark(appearance) ? NSColor.white.withAlphaComponent(0.75) : NSColor.black.withAlphaComponent(0.55)
    }
    static func selectedBadgeText(for appearance: NSAppearance) -> NSColor {
        isDark(appearance) ? NSColor.white.withAlphaComponent(0.95) : NSColor.black.withAlphaComponent(0.88)
    }
    static var primaryText: NSColor             { NSColor.labelColor }
    static var secondaryText: NSColor           { NSColor.secondaryLabelColor }
    static var tertiaryText: NSColor            { NSColor.tertiaryLabelColor }
}

// MARK: - WindowRow

class WindowRow: NSView {
    private let index: Int
    private let windowInfo: WindowInfo
    private let appWindowCount: Int
    private let usageCount: Int
    private let appIcon: NSImage?
    private var isSelected: Bool
    private var isHovered = false

    private var indexLabel: NSTextField!
    private var iconView: NSImageView!
    private var titleLabel: NSTextField!
    private var appLabel: NSTextField!
    private var usageBadgeLayer: CALayer?
    private var usageTextLayer: CATextLayer?
    // badge 容器 + CATextLayer（彻底绕开 NSTextField 的内置 inset）
    private var minimizedBadgeLayer: CALayer?
    private var minimizedTextLayer: CATextLayer?

    var onTap: (() -> Void)?

    init(frame frameRect: NSRect, index: Int, windowInfo: WindowInfo, appWindowCount: Int, usageCount: Int, appIcon: NSImage?, isSelected: Bool) {
        self.index = index
        self.windowInfo = windowInfo
        self.appWindowCount = appWindowCount
        self.usageCount = usageCount
        self.appIcon = appIcon
        self.isSelected = isSelected
        super.init(frame: frameRect)
        setupUI()
        updateAppearance()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setupUI() {
        wantsLayer = true
        layer?.cornerRadius = 8

        let indexWidth: CGFloat = 22
        let indexX: CGFloat = 10
        let indexY: CGFloat = (frame.height - 16) / 2
        indexLabel = NSTextField(frame: NSRect(x: indexX, y: indexY, width: indexWidth, height: 16))
        indexLabel.stringValue = index < 9 ? "\(index + 1)" : ""
        indexLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
        indexLabel.alignment = .center
        indexLabel.usesSingleLineMode = true
        indexLabel.lineBreakMode = .byClipping
        indexLabel.isBezeled = false; indexLabel.isEditable = false; indexLabel.drawsBackground = false
        addSubview(indexLabel)

        let iconSize: CGFloat = 28
        let iconX: CGFloat = indexX + indexWidth + 8
        let iconY: CGFloat = (frame.height - iconSize) / 2

        iconView = NSImageView(frame: NSRect(x: iconX, y: iconY, width: iconSize, height: iconSize))
        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.wantsLayer = true
        iconView.layer?.cornerRadius = 7
        iconView.layer?.masksToBounds = true
        iconView.image = appIcon ?? Self.makeFallbackIcon(for: windowInfo.ownerName)
        addSubview(iconView)

        // ── Minimized badge ──
        let badgeW: CGFloat = 52
        let badgeH: CGFloat = 18
        let trailingPadding: CGFloat = 12

        // ── Usage count pill (far right) ──
        let usageBadgeW: CGFloat = 38
        let usageBadgeH: CGFloat = 18
        let usageBadgeX = frame.width - usageBadgeW - trailingPadding
        let usageBadgeY = (frame.height - usageBadgeH) / 2

        let usageBg = CALayer()
        usageBg.frame = CGRect(x: usageBadgeX, y: usageBadgeY, width: usageBadgeW, height: usageBadgeH)
        usageBg.cornerRadius = usageBadgeH / 2
        layer?.addSublayer(usageBg)
        usageBadgeLayer = usageBg

        let usageFont = NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .medium)
        let usageText = CATextLayer()
        usageText.string = "\(usageCount)次"
        usageText.font = usageFont
        usageText.fontSize = 10.5
        usageText.alignmentMode = .center
        usageText.contentsScale = NSScreen.main?.backingScaleFactor ?? 2.0
        usageText.truncationMode = .none
        usageText.isWrapped = false
        let usageTextH: CGFloat = 13
        usageText.frame = CGRect(x: 0, y: (usageBadgeH - usageTextH) / 2, width: usageBadgeW, height: usageTextH)
        usageBg.addSublayer(usageText)
        usageTextLayer = usageText

        if windowInfo.isMinimized {
            let badgeX = usageBadgeX - badgeW - 6
            let badgeY = (frame.height - badgeH) / 2   // 容器本身垂直居中

            // 背景用纯 CALayer，完全可控
            let bgLayer = CALayer()
            bgLayer.frame = CGRect(x: badgeX, y: badgeY, width: badgeW, height: badgeH)
            bgLayer.cornerRadius = 5
            layer?.addSublayer(bgLayer)
            minimizedBadgeLayer = bgLayer

            // 文字用 CATextLayer，verticallyResizesToFit 不管用，
            // 改为手动把 frame 撑满容器并设 alignmentMode = center，
            // 再用 contentsScale 避免模糊。
            let font = NSFont.systemFont(ofSize: 10, weight: .regular)
            let textLayer = CATextLayer()
            textLayer.string = "最小化"
            textLayer.font = font
            textLayer.fontSize = 10
            textLayer.alignmentMode = .center
            textLayer.contentsScale = NSScreen.main?.backingScaleFactor ?? 2.0
            textLayer.truncationMode = .none
            textLayer.isWrapped = false

            // 精确计算文字实际高度，把 frame 垂直居中放在 bgLayer 内
            let textH: CGFloat = 12   // 10pt 字体实际行高约 12pt
            let textY = (badgeH - textH) / 2
            textLayer.frame = CGRect(x: 0, y: textY, width: badgeW, height: textH)
            bgLayer.addSublayer(textLayer)
            minimizedTextLayer = textLayer
        }

        // ── 文字 ──
        let textX: CGFloat = iconX + iconSize + 12
        let usageReserve: CGFloat = usageBadgeW + trailingPadding + 8
        let badgeReserve: CGFloat = usageReserve + (windowInfo.isMinimized ? (badgeW + 6) : 0)
        let appWidth: CGFloat = 130
        let appX = frame.width - appWidth - badgeReserve
        let titleWidth = max(100, appX - textX - 12)
        let textY: CGFloat = (frame.height - 18) / 2

        titleLabel = NSTextField(frame: NSRect(x: textX, y: textY, width: titleWidth, height: 18))
        titleLabel.stringValue = windowInfo.displayTitle(appWindowCount: appWindowCount)
        titleLabel.font = NSFont.systemFont(ofSize: 13.5, weight: isSelected ? .medium : .regular)
        titleLabel.isBezeled = false; titleLabel.isEditable = false
        titleLabel.lineBreakMode = .byTruncatingTail; titleLabel.drawsBackground = false
        addSubview(titleLabel)

        appLabel = NSTextField(frame: NSRect(x: appX, y: textY, width: appWidth, height: 18))
        appLabel.stringValue = windowInfo.ownerName
        appLabel.font = NSFont.systemFont(ofSize: 12, weight: .regular)
        appLabel.alignment = .right
        appLabel.isBezeled = false; appLabel.isEditable = false
        appLabel.lineBreakMode = .byTruncatingTail; appLabel.drawsBackground = false
        addSubview(appLabel)

        addTrackingArea(NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self, userInfo: nil
        ))
    }

    override func mouseDown(with event: NSEvent) { onTap?() }
    override func mouseUp(with event: NSEvent) {}
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseEntered(with event: NSEvent) { isHovered = true;  updateAppearance() }
    override func mouseExited(with event: NSEvent)  { isHovered = false; updateAppearance() }
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateAppearance()
    }

    func setSelected(_ selected: Bool) { isSelected = selected; updateAppearance() }

    private func updateAppearance() {
        let appearance = self.effectiveAppearance
        appearance.performAsCurrentDrawingAppearance {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            if isSelected {
                layer?.backgroundColor = Theme.selectedRow(for: appearance).cgColor
            } else if isHovered {
                layer?.backgroundColor = Theme.hoveredRow(for: appearance).cgColor
            } else {
                layer?.backgroundColor = NSColor.clear.cgColor
            }
            titleLabel?.font = NSFont.systemFont(ofSize: 13.5, weight: isSelected ? .medium : .regular)
            titleLabel?.textColor = Theme.primaryText
            indexLabel?.textColor = isSelected ? Theme.primaryText : Theme.tertiaryText
            appLabel?.textColor   = isSelected ? Theme.secondaryText : Theme.tertiaryText
            let badgeBg = (isSelected ? Theme.selectedBadgeBackground(for: appearance) : Theme.badgeBackground(for: appearance)).cgColor
            let badgeFg = (isSelected ? Theme.selectedBadgeText(for: appearance) : Theme.badgeText(for: appearance)).cgColor
            usageBadgeLayer?.backgroundColor = badgeBg
            usageTextLayer?.foregroundColor  = badgeFg
            minimizedBadgeLayer?.backgroundColor = badgeBg
            minimizedTextLayer?.foregroundColor  = badgeFg
            CATransaction.commit()
        }
    }

    private static func makeFallbackIcon(for appName: String) -> NSImage {
        let size = NSSize(width: 26, height: 26)
        let image = NSImage(size: size)
        let initial = appName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(1).uppercased()
        image.lockFocus()
        NSColor(calibratedWhite: 0.78, alpha: 1.0).setFill()
        NSBezierPath(roundedRect: NSRect(origin: .zero, size: size), xRadius: 6, yRadius: 6).fill()
        let para = NSMutableParagraphStyle(); para.alignment = .center
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .medium),
            .foregroundColor: NSColor(calibratedWhite: 0.08, alpha: 1.0),
            .paragraphStyle: para
        ]
        (initial.isEmpty ? "?" : initial).draw(in: NSRect(x: 0, y: 5, width: size.width, height: 16), withAttributes: attrs)
        image.unlockFocus()
        return image
    }
}
