import AppKit

enum Theme {
    // Monokai-inspired palette
    static let background       = NSColor(srgbRed: 0.153, green: 0.157, blue: 0.133, alpha: 1) // #272822
    static let foreground       = NSColor(srgbRed: 0.973, green: 0.973, blue: 0.949, alpha: 1) // #F8F8F2
    static let comment          = NSColor(srgbRed: 0.459, green: 0.443, blue: 0.369, alpha: 1) // #75715E
    static let string           = NSColor(srgbRed: 0.902, green: 0.859, blue: 0.455, alpha: 1) // #E6DB74
    static let keyword          = NSColor(srgbRed: 0.976, green: 0.149, blue: 0.447, alpha: 1) // #F92672
    static let function         = NSColor(srgbRed: 0.651, green: 0.886, blue: 0.182, alpha: 1) // #A6E22E
    static let number           = NSColor(srgbRed: 0.682, green: 0.506, blue: 1.000, alpha: 1) // #AE81FF
    static let type             = NSColor(srgbRed: 0.400, green: 0.851, blue: 0.937, alpha: 1) // #66D9EF

    static let selection        = NSColor(srgbRed: 0.286, green: 0.282, blue: 0.235, alpha: 1)
    static let cursor           = NSColor(srgbRed: 0.973, green: 0.973, blue: 0.949, alpha: 1)

    static let gutterBg         = NSColor(srgbRed: 0.184, green: 0.184, blue: 0.165, alpha: 1)
    static let gutterText       = NSColor(srgbRed: 0.565, green: 0.565, blue: 0.541, alpha: 1)
    static let gutterActiveText = NSColor(srgbRed: 0.800, green: 0.800, blue: 0.780, alpha: 1)

    static let sidebarBg        = NSColor(srgbRed: 0.141, green: 0.145, blue: 0.122, alpha: 1)
    static let sidebarText      = NSColor(srgbRed: 0.800, green: 0.800, blue: 0.780, alpha: 1)

    static let tabBarBg         = NSColor(srgbRed: 0.130, green: 0.133, blue: 0.114, alpha: 1)
    static let tabActive        = background // seamless with editor
    static let tabInactive      = NSColor(srgbRed: 0.130, green: 0.133, blue: 0.114, alpha: 1)
    static let tabText          = NSColor(srgbRed: 0.550, green: 0.545, blue: 0.520, alpha: 1)
    static let tabTextActive    = NSColor(srgbRed: 0.973, green: 0.973, blue: 0.949, alpha: 1)
    static let border           = NSColor(srgbRed: 0.180, green: 0.184, blue: 0.161, alpha: 1)

    static let statusBg         = NSColor(srgbRed: 0.110, green: 0.114, blue: 0.098, alpha: 1)
    static let statusText       = NSColor(srgbRed: 0.565, green: 0.565, blue: 0.541, alpha: 1)
    static let accent           = NSColor(srgbRed: 0.976, green: 0.149, blue: 0.447, alpha: 1)

    static let findBarBg        = NSColor(srgbRed: 0.180, green: 0.184, blue: 0.161, alpha: 1)

    static let uiFont           = NSFont.systemFont(ofSize: 12, weight: .regular)
    static let uiFontSmall      = NSFont.systemFont(ofSize: 11, weight: .regular)

    // MARK: - Editor font size (zoom)

    /// Zoom changes the real font point size (never a scale transform), so
    /// glyphs are always rasterized at their final size and stay sharp.
    static let defaultEditorFontSize: CGFloat = 13
    static let editorFontSizes: [CGFloat] = [8, 9, 10, 11, 12, 13, 14, 15, 16, 18, 20, 22, 24, 28, 32, 36, 48]
    static let editorFontSizeDidChange = Notification.Name("LiteEditEditorFontSizeDidChange")
    private static let editorFontSizeKey = "EditorFontSize"

    static private(set) var editorFontSize: CGFloat = {
        let saved = UserDefaults.standard.double(forKey: editorFontSizeKey)
        return saved > 0 ? clampFontSize(CGFloat(saved)) : defaultEditorFontSize
    }()
    static private(set) var editorFont  = makeEditorFont(editorFontSize)
    static private(set) var lineNumFont = makeLineNumFont(editorFontSize)

    static func zoomIn() {
        setEditorFontSize(step(editorFontSize, up: true, in: editorFontSizes))
    }

    static func zoomOut() {
        setEditorFontSize(step(editorFontSize, up: false, in: editorFontSizes))
    }

    static func resetZoom() {
        setEditorFontSize(defaultEditorFontSize)
    }

    static func setEditorFontSize(_ size: CGFloat) {
        let newSize = clampFontSize(size)
        guard newSize != editorFontSize else { return }
        editorFontSize = newSize
        editorFont = makeEditorFont(newSize)
        lineNumFont = makeLineNumFont(newSize)
        if newSize == defaultEditorFontSize {
            UserDefaults.standard.removeObject(forKey: editorFontSizeKey)
        } else {
            UserDefaults.standard.set(Double(newSize), forKey: editorFontSizeKey)
        }
        NotificationCenter.default.post(name: editorFontSizeDidChange, object: nil)
    }

    /// Whole points only: fractional sizes land glyphs on sub-pixel
    /// boundaries and look soft.
    private static func clampFontSize(_ size: CGFloat) -> CGFloat {
        clamp(size, to: editorFontSizes)
    }

    private static func clamp(_ size: CGFloat, to sizes: [CGFloat]) -> CGFloat {
        min(max(size.rounded(), sizes.first!), sizes.last!)
    }

    private static func step(_ size: CGFloat, up: Bool, in sizes: [CGFloat]) -> CGFloat {
        (up ? sizes.first(where: { $0 > size }) : sizes.last(where: { $0 < size })) ?? size
    }

    private static func makeEditorFont(_ size: CGFloat) -> NSFont {
        NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
    }

    /// Line numbers keep the original 11:13 ratio to the editor text.
    private static func makeLineNumFont(_ size: CGFloat) -> NSFont {
        let s = max(8, (size * 11 / 13).rounded())
        return NSFont.monospacedSystemFont(ofSize: s, weight: .regular)
    }

    // MARK: - Tab bar size (follows editor zoom at half rate)

    /// Tab titles grow by half the editor's change from its default size,
    /// rounded to whole points (e.g. editor 13 -> 17pt gives tabs 12 -> 14pt).
    static var tabFontSize: CGFloat {
        max(9, (12 + (editorFontSize - defaultEditorFontSize) / 2).rounded())
    }
    static var tabBarHeight: CGFloat { (32 * tabFontSize / 12).rounded() }
    static var tabWidth: CGFloat { (180 * tabFontSize / 12).rounded() }

    // MARK: - Status bar size (follows editor zoom at quarter rate)

    /// Status bar text grows by a quarter of the editor's change from its
    /// default size, rounded to whole points (editor 13 -> 21pt gives 11 -> 13pt).
    static var statusFontSize: CGFloat {
        max(9, (11 + (editorFontSize - defaultEditorFontSize) / 4).rounded())
    }
    static var statusFont: NSFont { NSFont.systemFont(ofSize: statusFontSize, weight: .regular) }
    static var statusBarHeight: CGFloat { (24 * statusFontSize / 11).rounded() }

    // MARK: - Sidebar font size

    /// By default the sidebar follows the editor zoom at a quarter rate, like
    /// the status bar. Zooming the sidebar while it has focus pins it to its
    /// own size (remembered across launches); resetting it there un-pins it.
    static let defaultSidebarFontSize: CGFloat = 11
    static let sidebarFontSizes: [CGFloat] = [8, 9, 10, 11, 12, 13, 14, 15, 16, 18, 20, 22, 24]
    static let sidebarFontSizeDidChange = Notification.Name("LiteEditSidebarFontSizeDidChange")
    private static let sidebarFontSizeKey = "SidebarFontSize"

    /// The sidebar's own size, or nil while it follows the editor.
    static private(set) var sidebarPinnedFontSize: CGFloat? = {
        let saved = UserDefaults.standard.double(forKey: sidebarFontSizeKey)
        return saved > 0 ? clamp(CGFloat(saved), to: sidebarFontSizes) : nil
    }()

    static var sidebarFontSize: CGFloat {
        sidebarPinnedFontSize
            ?? max(9, (defaultSidebarFontSize + (editorFontSize - defaultEditorFontSize) / 4).rounded())
    }

    static var sidebarFont: NSFont { NSFont.systemFont(ofSize: sidebarFontSize, weight: .regular) }
    static var sidebarHeaderFont: NSFont { NSFont.systemFont(ofSize: sidebarFontSize, weight: .semibold) }
    /// Row height and icon size keep their 11pt proportions (24pt rows, 16pt icons).
    static var sidebarRowHeight: CGFloat { (24 * sidebarFontSize / defaultSidebarFontSize).rounded() }
    static var sidebarIconSize: CGFloat { (16 * sidebarFontSize / defaultSidebarFontSize).rounded() }

    static func zoomSidebarIn()  { pinSidebarFontSize(step(sidebarFontSize, up: true, in: sidebarFontSizes)) }
    static func zoomSidebarOut() { pinSidebarFontSize(step(sidebarFontSize, up: false, in: sidebarFontSizes)) }

    /// Un-pins the sidebar so it follows the editor zoom again.
    static func resetSidebarZoom() {
        guard sidebarPinnedFontSize != nil else { return }
        sidebarPinnedFontSize = nil
        UserDefaults.standard.removeObject(forKey: sidebarFontSizeKey)
        NotificationCenter.default.post(name: sidebarFontSizeDidChange, object: nil)
    }

    private static func pinSidebarFontSize(_ size: CGFloat) {
        let newSize = clamp(size, to: sidebarFontSizes)
        let changed = newSize != sidebarFontSize
        sidebarPinnedFontSize = newSize
        UserDefaults.standard.set(Double(newSize), forKey: sidebarFontSizeKey)
        if changed { NotificationCenter.default.post(name: sidebarFontSizeDidChange, object: nil) }
    }
}
