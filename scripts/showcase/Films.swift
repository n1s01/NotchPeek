import AppKit
import UniformTypeIdentifiers

/// Films with text exist in two languages: `hover` and `hover.ru`.
private let isRussian = CommandLine.arguments[1].hasSuffix(".ru")
private func tr(_ russian: String, _ english: String) -> String { isRussian ? russian : english }

/// Every film by the name of its file in docs/, without the language.
let films: [String: Film] = ["showcase": showcase, "swipe": swipe, "hover": hover, "install": install, "blocked": blocked]

private let away = CGPoint(x: 1010, y: 560)

/// Opens the README: the drop on a click, then on hover.
private let showcase = Film(
    length: 11,
    route: [
        (0.0, away), (0.45, away), (1.45, CGPoint(x: middle + 14, y: 15)), (2.45, CGPoint(x: middle + 14, y: 15)),
        (2.9, cell(2)), (3.15, cell(2)), (3.45, cell(3)), (4.3, cell(3)),
        // Rushing past the notch must not open anything.
        (4.9, CGPoint(x: 1010, y: 210)), (5.5, CGPoint(x: 1010, y: 210)),
        (6.0, CGPoint(x: 520, y: 14)), (6.35, CGPoint(x: 500, y: 40)),
        (6.95, CGPoint(x: middle - 10, y: 15)), (7.75, CGPoint(x: middle - 10, y: 15)),
        (8.15, cell(1)), (8.75, cell(1)), (10.0, away), (11, away),
    ],
    clicks: [2.0, 4.0, 8.55],
    camera: [
        (0.0, 0.96, 756, 491), (0.5, 0.96, 756, 491), (1.7, 2.35, 756, 205), (4.05, 2.35, 756, 205),
        (4.95, 0.96, 756, 491), (5.35, 0.96, 756, 491), (6.2, 1.7, 756, 286), (6.8, 1.7, 756, 286), (7.6, 2.35, 756, 205),
        (8.65, 2.35, 756, 205), (9.6, 0.96, 756, 491), (11, 0.96, 756, 491),
    ],
    opensOnHover: { $0 > 5 })

// MARK: Swipe

private let swipes: [(from: Double, to: Double, by: Double)] = [(0.8, 1.6, 1), (2.3, 3.1, 1), (3.9, 4.6, -1), (4.9, 5.6, -1)]

/// The icons around the notch follow the fingers.
private let swipe = Film(
    length: 6.4,
    route: [(0, CGPoint(x: 1300, y: 700)), (6.4, CGPoint(x: 1300, y: 700))],
    camera: [(0, 2.2, 756, 212), (6.4, 2.2, 756, 212)],
    menus: localMenus,
    swipe: { time in swipes.reduce(1) { $0 + $1.by * ramp(time, $1.from, $1.to) } },
    caption: { ctx, time in
        let pad = CGRect(x: canvas.width / 2 - 190, y: 690, width: 380, height: 236)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 40, color: rgb(0, 0.35))
        fill(ctx, pad, rgb(0xE9E9EC), radius: 30)
        ctx.restoreGState()
        ctx.addPath(CGPath(roundedRect: pad.insetBy(dx: 1, dy: 1), cornerWidth: 29, cornerHeight: 29, transform: nil))
        ctx.setStrokeColor(rgb(0xC4C4CA)); ctx.setLineWidth(2); ctx.strokePath()
        guard let now = swipes.first(where: { time > $0.from - 0.25 && time < $0.to + 0.25 }) else { return }
        let touch = ramp(time, now.from - 0.25, now.from - 0.05) * (1 - ramp(time, now.to, now.to + 0.2))
        let dx = -now.by * (ramp(time, now.from, now.to) - 0.5) * 130
        for (i, dy) in [16.0, -8, 4].enumerated() {
            let size = 46 + 14 * (1 - touch)
            fill(ctx, CGRect(x: pad.midX + dx + Double(i - 1) * 66 - size / 2, y: pad.midY + dy - size / 2, width: size, height: size),
                 rgb(0x3478F6, 0.85 * touch), radius: size / 2)
        }
    })

// MARK: Hover

private let menuOrigin = CGPoint(x: 922, y: 34)
private let choiceOrigin = CGPoint(x: 1208, y: 34)

/// Choosing «По наведению» in the menu, and what it does.
private let hover = Film(
    length: 8.6,
    route: [
        (0, CGPoint(x: 1080, y: 400)), (0.3, CGPoint(x: 1080, y: 400)), (1.0, CGPoint(x: 941, y: 17)), (1.4, CGPoint(x: 941, y: 17)),
        (1.85, CGPoint(x: 1010, y: 53)), (2.1, CGPoint(x: 1010, y: 53)), (2.5, CGPoint(x: 1240, y: 54)), (2.8, CGPoint(x: 1262, y: 79)),
        (3.3, CGPoint(x: 1262, y: 79)), (4.1, CGPoint(x: middle + 10, y: 16)), (4.9, CGPoint(x: middle + 10, y: 16)),
        (5.4, cell(3)), (6.1, cell(3)), (7.1, CGPoint(x: 1080, y: 400)), (8.6, CGPoint(x: 1080, y: 400)),
    ],
    clicks: [1.2, 3.0, 5.8],
    camera: [(0, 1.75, 950, 273), (8.6, 1.75, 950, 273)],
    menus: localMenus,
    opensOnHover: { $0 > 3.2 },
    windows: { ctx, time in
        let shown = min(ramp(time, 1.2, 1.28), 1 - ramp(time, 3.1, 3.25))
        let open = time > 1.85
        menu(ctx, at: menuOrigin, width: 290, rows: [
            Row(tr("Открывать каплю", "Open the drop"), arrow: true, lit: open), Row(tr("Показывать два шага", "Show two steps"), check: true), Row(tr("Иконки в полном экране", "Icons in full screen"), arrow: true), Row(tr("Размер иконок", "Icon size"), arrow: true),
            Row(tr("Подстраиваться под меню приложений", "Fit around app menus")), nil, Row(tr("Запускать при входе", "Launch at login"), check: true), Row(tr("Выйти из NotchPeek", "Quit NotchPeek")),
        ], alpha: shown)
        let picked = time > 3.0
        menu(ctx, at: choiceOrigin, width: 158, rows: [
            Row(tr("По клику", "On click"), check: !picked, lit: time > 2.4 && time < 2.65), Row(tr("По наведению", "On hover"), check: picked, lit: time >= 2.65),
        ], alpha: min(ramp(time, 1.95, 2.05), 1 - ramp(time, 3.1, 3.25)))
    },
    menuBar: { ctx, time in appIcon(ctx, x: 941, lit: time > 1.2 && time < 3.2) },
    caption: { ctx, time in
        caption(ctx, tr("В меню NotchPeek выберите «По наведению»", "Choose “On hover” in the NotchPeek menu"), time, 0, 3.4)
        caption(ctx, tr("Задержите курсор на чёлке — капля откроется сама", "Rest the pointer on the notch and the drop opens"), time, 3.6, 8.2)
    },
    loops: true)

// MARK: Installation

private let command = "curl -fsSL https://raw.githubusercontent.com/n1s01/NotchPeek/main/scripts/install.sh | bash"

private let install = Film(
    length: 8.8,
    route: [(0, CGPoint(x: 1010, y: 470)), (8.8, CGPoint(x: 1010, y: 470))],
    camera: [(0, 1.6, 756, 300), (5.0, 1.6, 756, 300), (6.0, 2.3, 756, 205), (8.8, 2.3, 756, 205)],
    menus: localMenus, isBare: true,
    peek: { ramp($0, 4.9, 5.8) },
    windows: { ctx, time in
        fade(ctx, 1 - ramp(time, 5.4, 5.9)) { window(ctx, CGRect(x: 306, y: 124, width: 900, height: 330), color: 0x15191A, bar: 0x252B2C, title: tr("Терминал", "Terminal"), ink: 0xC9D2CF) { box in
            let font = NSFont.monospacedSystemFont(ofSize: 17, weight: .regular)
            let columns = 82
            var lines: [(String, UInt32)] = []
            let typed = Array("$ " + (time > 1.5 ? command : ""))
            for start in stride(from: 0, to: typed.count, by: columns) { lines.append((String(typed[start..<min(typed.count, start + columns)]), 0xE6EDE8)) }
            if time < 3.0, time.truncatingRemainder(dividingBy: 0.9) < 0.5 || (time > 1.4 && time < 2.2) { lines[lines.count - 1].0 += "▋" }
            if time > 3.2 { lines.append(("Downloading NotchPeek...", 0x8FA09C)) }
            if time > 4.7 { lines += [("Installed ~/Applications/NotchPeek.app", 0x9CCB8B), ("$ ▋", 0xE6EDE8)] }
            for (i, line) in lines.enumerated() {
                text(ctx, line.0, at: CGPoint(x: box.minX + 26, y: box.minY + 58 + CGFloat(i) * 29), font: font, color: rgb(line.1))
            }
        } }
    },
    menuBar: { ctx, time in appIcon(ctx, x: 941, alpha: ramp(time, 4.9, 5.3)) },
    caption: { ctx, time in
        caption(ctx, tr("1. Откройте Терминал и вставьте команду", "1. Open Terminal and paste the command"), keys: "⌘ V", pressed: abs(time - 1.5) < 0.13, time, 0, 2.3)
        caption(ctx, tr("2. Нажмите Return", "2. Press Return"), keys: "⏎", pressed: abs(time - 3.0) < 0.13, time, 2.4, 4.6)
        caption(ctx, tr("Готово: иконки соседних десктопов у чёлки", "Done: your other desktops are beside the notch"), time, 5.2, 8.4)
    },
    loops: true)

// MARK: Blocked download

private let alert = CGRect(x: middle - 150, y: 120, width: 300, height: 346)
private let pane = CGRect(x: 366, y: 90, width: 780, height: 420)
private let anyway = CGRect(x: 960, y: 350, width: 152, height: 28)

private let blocked = Film(
    length: 10.2,
    route: [
        (0, CGPoint(x: 1010, y: 470)), (0.3, CGPoint(x: 1010, y: 470)), (0.9, CGPoint(x: middle + 6, y: 300)), (1.8, CGPoint(x: middle + 6, y: 300)),
        (2.8, CGPoint(x: middle + 20, y: 405)), (3.7, CGPoint(x: middle + 20, y: 405)), (4.8, CGPoint(x: 900, y: 450)), (5.4, CGPoint(x: 900, y: 450)),
        (6.2, CGPoint(x: anyway.midX, y: anyway.midY + 2)), (7.4, CGPoint(x: anyway.midX, y: anyway.midY + 2)), (8.4, CGPoint(x: 1010, y: 470)), (10.2, CGPoint(x: 1010, y: 470)),
    ],
    clicks: [1.1, 1.3, 3.5, 7.0],
    camera: [(0, 1.6, 756, 300), (10.2, 1.6, 756, 300)],
    menus: localMenus, isBare: true,
    peek: { ramp($0, 7.6, 8.4) },
    windows: { ctx, time in
        fade(ctx, 1 - ramp(time, 7.1, 7.4)) {
            window(ctx, CGRect(x: 456, y: 180, width: 600, height: 290), color: 0xFFFFFF, bar: 0xF3F3F4, title: tr("Загрузки", "Downloads"), ink: 0x4A4A4E) { box in
                fill(ctx, CGRect(x: middle - 52, y: 244, width: 104, height: 104), rgb(0, time > 1.05 ? 0.1 : 0), radius: 12)
                drawImage(ctx, bundleIcon, in: CGRect(x: middle - 44, y: 252, width: 88, height: 88))
                label(ctx, "NotchPeek", in: CGRect(x: box.minX, y: 356, width: box.width, height: 22), size: 14, color: 0x222224)
            }
        }
        pop(ctx, alert, min(ramp(time, 1.6, 1.8), 1 - ramp(time, 3.55, 3.7))) {
            panel(ctx, alert, color: 0xF4F4F5, radius: 22)
            drawImage(ctx, warning, in: CGRect(x: alert.midX - 28, y: alert.minY + 24, width: 56, height: 50))
            label(ctx, tr("Файл «NotchPeek» не был открыт", "“NotchPeek” Not Opened"), in: CGRect(x: alert.minX + 20, y: alert.minY + 88, width: 260, height: 20), size: 14, weight: .bold, color: 0x1D1D1F)
            label(ctx, tr("Apple не удалось подтвердить, что файл «NotchPeek» не содержит вредоносного ПО, которое может нанести вред Вашему Mac или конфиденциальности Ваших данных.", "Apple could not verify “NotchPeek” is free of malware that may harm your Mac or compromise your privacy."),
                  in: CGRect(x: alert.minX + 22, y: alert.minY + 116, width: 256, height: 100), size: 12.5, color: 0x3A3A3C)
            button(ctx, tr("Готово", "Done"), CGRect(x: alert.minX + 20, y: 386, width: 260, height: 32), color: 0x0A7AFF, ink: 0xFFFFFF)
            button(ctx, tr("Переместить в Корзину", "Move to Trash"), CGRect(x: alert.minX + 20, y: 424, width: 260, height: 32), color: 0xDFDFE2, ink: 0x1D1D1F)
        }
        pop(ctx, pane, min(ramp(time, 4.0, 4.25), 1 - ramp(time, 7.1, 7.35))) {
            window(ctx, pane, color: 0xF6F6F7, bar: 0xF6F6F7, title: "", ink: 0x1D1D1F) { box in
                fill(ctx, CGRect(x: box.minX, y: box.minY, width: 230, height: box.height), rgb(0xE8E8EB))
                lights(ctx, box)
                for (i, item) in (isRussian ? ["Основные", "Универсальный доступ", "Рабочий стол и Dock", "Экраны", "Конфиденциальность\nи безопасность", "Пользователи"] : ["General", "Accessibility", "Desktop & Dock", "Displays", "Privacy & Security", "Users & Groups"]).enumerated() {
                    let chosen = i == 4, tall: CGFloat = isRussian ? 12 : 0, y = box.minY + 56 + CGFloat(i) * 42 + (i > 4 ? tall : 0)
                    if chosen { fill(ctx, CGRect(x: box.minX + 10, y: y - 8, width: 210, height: 34 + tall), rgb(0x0A7AFF), radius: 8) }
                    fill(ctx, CGRect(x: box.minX + 20, y: y + (chosen && isRussian ? 5 : -2), width: 22, height: 22), rgb([0x8E8E93, 0x0A7AFF, 0x1D1D1F, 0x32ADE6, 0xFFFFFF, 0x34C759][i]), radius: 6)
                    label(ctx, item, in: CGRect(x: box.minX + 52, y: y, width: 170, height: 40), size: 13, color: chosen ? 0xFFFFFF : 0x1D1D1F, alignment: .left)
                }
                let x = box.minX + 254
                label(ctx, tr("Конфиденциальность и безопасность", "Privacy & Security"), in: CGRect(x: x, y: box.minY + 18, width: 480, height: 24), size: 16, weight: .bold, color: 0x1D1D1F, alignment: .left)
                for i in 0..<3 {
                    fill(ctx, CGRect(x: x, y: box.minY + 58 + CGFloat(i) * 46, width: 502, height: 38), rgb(0xFFFFFF), radius: 10)
                    fill(ctx, CGRect(x: x + 16, y: box.minY + 72 + CGFloat(i) * 46, width: 150 + CGFloat(i * 37 % 60), height: 9), rgb(0xD3D3D8), radius: 4)
                }
                label(ctx, tr("Безопасность", "Security"), in: CGRect(x: x + 4, y: box.minY + 208, width: 300, height: 20), size: 14, weight: .bold, color: 0x1D1D1F, alignment: .left)
                fill(ctx, CGRect(x: x, y: box.minY + 238, width: 502, height: 72), rgb(0xFFFFFF), radius: 10)
                label(ctx, tr("Файл «NotchPeek» заблокирован для защиты Вашего Mac.", "“NotchPeek” was blocked to protect your Mac."), in: CGRect(x: x + 16, y: box.minY + 256, width: 300, height: 40), size: 13, color: 0x1D1D1F, alignment: .left)
                button(ctx, tr("Все равно открыть", "Open Anyway"), anyway, color: time > 6 ? 0xD0D0D5 : 0xE3E3E7, ink: 0x1D1D1F)
            }
        }
    },
    menuBar: { ctx, time in appIcon(ctx, x: 941, alpha: ramp(time, 7.6, 8.0)) },
    caption: { ctx, time in
        caption(ctx, tr("1. macOS не даёт открыть — нажмите «Готово»", "1. macOS refuses to open it: click “Done”"), time, 0, 3.8)
        caption(ctx, tr("2. Настройки → Конфиденциальность и безопасность", "2. System Settings → Privacy & Security"), time, 4.0, 5.6)
        caption(ctx, tr("3. Внизу нажмите «Все равно открыть»", "3. Scroll down and click “Open Anyway”"), time, 5.8, 7.3)
        caption(ctx, tr("Готово: NotchPeek работает", "Done: NotchPeek is running"), time, 7.7, 9.8)
    },
    loops: true)

// MARK: Parts

private let localMenus = isRussian ? ["Файл", "Правка", "Вид", "Окно"] : ["File", "Edit", "View", "Window"]
private let bundleIcon: CGImage = {
    var box = CGRect(x: 0, y: 0, width: 512, height: 512)
    return NSWorkspace.shared.icon(for: .applicationBundle).cgImage(forProposedRect: &box, context: nil, hints: nil)!
}()
private let warning: CGImage = {
    let config = NSImage.SymbolConfiguration(pointSize: 90, weight: .regular).applying(.init(paletteColors: [.white, .systemYellow]))
    let image = NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: nil)!.withSymbolConfiguration(config)!
    var box = CGRect(origin: .zero, size: image.size)
    return image.cgImage(forProposedRect: &box, context: nil, hints: nil)!
}()
private let menuIcon = symbol("rectangle.split.3x1")

private struct Row {
    let title: String, check: Bool, arrow: Bool, lit: Bool
    init(_ title: String, check: Bool = false, arrow: Bool = false, lit: Bool = false) { (self.title, self.check, self.arrow, self.lit) = (title, check, arrow, lit) }
}

private func fade(_ ctx: CGContext, _ alpha: Double, _ body: () -> Void) {
    guard alpha > 0.004 else { return }
    ctx.saveGState()
    ctx.setAlpha(alpha)
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    body()
    ctx.endTransparencyLayer()
    ctx.restoreGState()
}

/// Fades a window in while it grows a little.
private func pop(_ ctx: CGContext, _ box: CGRect, _ shown: Double, _ body: () -> Void) {
    ctx.saveGState()
    let size = 0.94 + 0.06 * shown
    ctx.translateBy(x: box.midX, y: box.midY); ctx.scaleBy(x: size, y: size); ctx.translateBy(x: -box.midX, y: -box.midY)
    fade(ctx, shown, body)
    ctx.restoreGState()
}

private func panel(_ ctx: CGContext, _ box: CGRect, color: UInt32, radius: CGFloat) {
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 50, color: rgb(0, 0.4))
    fill(ctx, box, rgb(color), radius: radius)
    ctx.restoreGState()
}

private func lights(_ ctx: CGContext, _ box: CGRect) {
    for (i, color) in [UInt32(0xFF5F57), 0xFEBC2E, 0x28C840].enumerated() {
        fill(ctx, CGRect(x: box.minX + 16 + CGFloat(i) * 20, y: box.minY + 12, width: 12, height: 12), rgb(color), radius: 6)
    }
}

private func window(_ ctx: CGContext, _ box: CGRect, color: UInt32, bar: UInt32, title: String, ink: UInt32, _ body: (CGRect) -> Void) {
    panel(ctx, box, color: color, radius: 14)
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: box, cornerWidth: 14, cornerHeight: 14, transform: nil))
    ctx.clip()
    fill(ctx, CGRect(x: box.minX, y: box.minY, width: box.width, height: 36), rgb(bar))
    label(ctx, title, in: CGRect(x: box.minX, y: box.minY + 9, width: box.width, height: 20), size: 13.5, weight: .semibold, color: ink)
    lights(ctx, box)
    body(box)
    ctx.restoreGState()
}

private func label(_ ctx: CGContext, _ string: String, in box: CGRect, size: CGFloat, weight: NSFont.Weight = .regular, color: UInt32,
                   alignment: NSTextAlignment = .center) {
    let style = NSMutableParagraphStyle()
    style.alignment = alignment
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
    (string as NSString).draw(in: box, withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .paragraphStyle: style,
                                                        .foregroundColor: NSColor(cgColor: rgb(color))!])
    NSGraphicsContext.restoreGraphicsState()
}

private func button(_ ctx: CGContext, _ title: String, _ box: CGRect, color: UInt32, ink: UInt32) {
    fill(ctx, box, rgb(color), radius: box.height / 2)
    label(ctx, title, in: CGRect(x: box.minX, y: box.midY - 8.5, width: box.width, height: 20), size: 13, weight: .medium, color: ink)
}

/// `nil` rows are separators.
private func menu(_ ctx: CGContext, at origin: CGPoint, width: CGFloat, rows: [Row?], alpha: Double) {
    fade(ctx, alpha) {
        let height: CGFloat = rows.reduce(CGFloat(12)) { $0 + ($1 == nil ? 11 : 25) }
        panel(ctx, CGRect(x: origin.x, y: origin.y, width: width, height: height), color: 0xF5F5F6, radius: 12)
        var y = origin.y + 6
        for row in rows {
            guard let row else { fill(ctx, CGRect(x: origin.x + 14, y: y + 5, width: width - 28, height: 1), rgb(0xD5D5D9)); y += 11; continue }
            if row.lit { fill(ctx, CGRect(x: origin.x + 6, y: y, width: width - 12, height: 25), rgb(0x0A7AFF), radius: 7) }
            let ink: UInt32 = row.lit ? 0xFFFFFF : 0x1D1D1F
            if row.check { label(ctx, "✓", in: CGRect(x: origin.x + 10, y: y + 4, width: 16, height: 18), size: 13, weight: .semibold, color: ink) }
            label(ctx, row.title, in: CGRect(x: origin.x + 28, y: y + 4, width: width - 34, height: 18), size: 13, color: ink, alignment: .left)
            if row.arrow { label(ctx, "›", in: CGRect(x: origin.x + width - 26, y: y + 1, width: 16, height: 20), size: 16, color: ink) }
            y += 25
        }
    }
}

/// NotchPeek's own icon in the menu bar.
private func appIcon(_ ctx: CGContext, x: CGFloat, lit: Bool = false, alpha: Double = 1) {
    if lit { fill(ctx, CGRect(x: x - 18, y: 4, width: 36, height: 24), rgb(0xFFFFFF, 0.25), radius: 7) }
    let height: CGFloat = 13, width = height * CGFloat(menuIcon.width) / CGFloat(menuIcon.height)
    fade(ctx, alpha) { drawImage(ctx, menuIcon, in: CGRect(x: x - width / 2, y: 9.5, width: width, height: height)) }
}

/// What to do now, in large type at the bottom of the picture.
private func caption(_ ctx: CGContext, _ string: String, keys: String? = nil, pressed: Bool = false, _ time: Double, _ from: Double, _ to: Double) {
    // The first caption is there from the start, so that the loop has no gap.
    let shown = min(from == 0 ? 1 : ramp(time, from, from + 0.25), 1 - ramp(time, to - 0.2, to))
    fade(ctx, shown) {
        let font = NSFont.systemFont(ofSize: 36, weight: .semibold)
        let width = (string as NSString).size(withAttributes: [.font: font]).width
        let keyWidth: CGFloat = keys == nil ? 0 : 118
        let box = CGRect(x: (canvas.width - width - keyWidth) / 2 - 36, y: 870, width: width + keyWidth + 72, height: 84)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 30, color: rgb(0, 0.3))
        fill(ctx, box, rgb(0x141416), radius: 42)
        ctx.restoreGState()
        text(ctx, string, at: CGPoint(x: box.minX + 36, y: box.midY - 22), font: font, color: rgb(0xFFFFFF))
        if let keys {
            let key = CGRect(x: box.maxX - 122, y: box.midY - 27 + (pressed ? 3 : 0), width: 96, height: 54)
            fill(ctx, key, rgb(pressed ? 0x0A7AFF : 0x3A3A3F), radius: 14)
            label(ctx, keys, in: CGRect(x: key.minX, y: key.midY - 19, width: key.width, height: 40), size: 30, weight: .medium, color: 0xFFFFFF)
        }
    }
}
