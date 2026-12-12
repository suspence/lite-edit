import AppKit

final class StatusBarView: NSView {
    private let lineColLabel = NSTextField(labelWithString: "Ln 1, Col 1")
    private let langLabel    = NSTextField(labelWithString: "Plain Text")
    private let encLabel     = NSTextField(labelWithString: "UTF-8")
    private let indentLabel  = NSTextField(labelWithString: "Spaces: 4")

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = Theme.statusBg.cgColor
        setup()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        // At the default 11pt: 16pt-tall labels, 100/80pt-wide left fields.
        let scale = Theme.statusFontSize / 11
        let labelH = (16 * scale).rounded()
        let midY = ((bounds.height - labelH) / 2).rounded()
        let lineColW = (100 * scale).rounded()
        lineColLabel.frame = NSRect(x: 14, y: midY, width: lineColW, height: labelH)
        indentLabel.frame = NSRect(x: 20 + lineColW, y: midY, width: (80 * scale).rounded(), height: labelH)
        langLabel.sizeToFit()
        langLabel.frame.origin = NSPoint(x: bounds.width - 14 - langLabel.frame.width, y: midY)
        encLabel.sizeToFit()
        encLabel.frame.origin = NSPoint(x: langLabel.frame.minX - 20 - encLabel.frame.width, y: midY)
    }

    private func setup() {
        let labels = [lineColLabel, langLabel, encLabel, indentLabel]
        for l in labels {
            l.font = Theme.statusFont
            l.textColor = Theme.statusText
            l.isBordered = false
            l.isEditable = false
            l.drawsBackground = false
            addSubview(l)
        }
    }

    /// Called after the editor zoom changes: the bar follows at quarter rate.
    func fontSizeDidChange() {
        for l in [lineColLabel, langLabel, encLabel, indentLabel] { l.font = Theme.statusFont }
        needsLayout = true
    }

    func updateCursor(line: Int, col: Int) {
        lineColLabel.stringValue = "Ln \(line), Col \(col)"
        needsLayout = true
    }

    func updateLanguage(_ lang: Document.Language) {
        langLabel.stringValue = lang.displayName
        needsLayout = true
    }
}
