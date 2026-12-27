import SwiftUI

// MARK: - 安卓 VectorDrawable 复刻
//
// APK 内 res/drawable/ic_widget_*.xml 是 36×36 viewport 的填充型轮廓路径，
// 这里直接解析 pathData 用 SwiftUI Path 复刻，避免 SF Symbols 与安卓线性图标不一致。
// 解析器支持 M/L/H/V/C/S/Q/T/A/Z（A 以直线近似，原图标里只用于 1px 圆点）。

struct AndroidVectorIcon: View {
    var paths: [String]
    var viewport: CGFloat = 36
    var color: Color = .primary

    var body: some View {
        AndroidVectorShape(paths: paths, viewport: viewport)
            .fill(color)
    }
}

struct AndroidVectorShape: Shape {
    var paths: [String]
    var viewport: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        for d in paths {
            VectorPathParser.append(d, to: &p)
        }
        let scale = min(rect.width, rect.height) / viewport
        let dx = rect.midX - viewport * scale / 2
        let dy = rect.midY - viewport * scale / 2
        return p
            .applying(CGAffineTransform(scaleX: scale, y: scale))
            .applying(CGAffineTransform(translationX: dx, y: dy))
    }
}

// MARK: - pathData 解析

enum VectorPathParser {

    private enum Token {
        case cmd(Character)
        case num(CGFloat)
    }

    static func append(_ d: String, to path: inout Path) {
        let tokens = tokenize(d)
        var i = 0
        var cur = CGPoint.zero
        var sub = CGPoint.zero

        func hasNumber() -> Bool {
            if i < tokens.count, case .num = tokens[i] { return true }
            return false
        }
        func next() -> CGFloat {
            if i < tokens.count, case let .num(v) = tokens[i] { i += 1; return v }
            return 0
        }
        func point(_ rel: Bool) -> CGPoint {
            var p = CGPoint(x: next(), y: next())
            if rel { p.x += cur.x; p.y += cur.y }
            return p
        }

        while i < tokens.count {
            guard case let .cmd(c) = tokens[i] else { i += 1; continue }
            i += 1
            let upper = Character(String(c).uppercased())
            let rel = String(c) != String(c).uppercased()

            switch upper {
            case "M":
                var p = point(rel)
                path.move(to: p)
                cur = p
                sub = p
                while hasNumber() {
                    p = point(rel)
                    path.addLine(to: p)
                    cur = p
                }
            case "L":
                while hasNumber() {
                    let p = point(rel)
                    path.addLine(to: p)
                    cur = p
                }
            case "H":
                while hasNumber() {
                    var x = next()
                    if rel { x += cur.x }
                    let p = CGPoint(x: x, y: cur.y)
                    path.addLine(to: p)
                    cur = p
                }
            case "V":
                while hasNumber() {
                    var y = next()
                    if rel { y += cur.y }
                    let p = CGPoint(x: cur.x, y: y)
                    path.addLine(to: p)
                    cur = p
                }
            case "C":
                while hasNumber() {
                    let c1 = point(rel)
                    let c2 = point(rel)
                    let p = point(rel)
                    path.addCurve(to: p, control1: c1, control2: c2)
                    cur = p
                }
            case "S":
                // 平滑三次：用当前点近似第一控制点
                while hasNumber() {
                    let c2 = point(rel)
                    let p = point(rel)
                    path.addCurve(to: p, control1: cur, control2: c2)
                    cur = p
                }
            case "Q", "T":
                while hasNumber() {
                    let c = point(rel)
                    let p = point(rel)
                    path.addQuadCurve(to: p, control: c)
                    cur = p
                }
            case "A":
                // rx ry rotation largeArc sweep x y —— 只用于小圆点，直线近似
                while hasNumber() {
                    _ = next(); _ = next(); _ = next(); _ = next(); _ = next()
                    var p = CGPoint(x: next(), y: next())
                    if rel { p.x += cur.x; p.y += cur.y }
                    path.addLine(to: p)
                    cur = p
                }
            case "Z":
                path.closeSubpath()
                cur = sub
            default:
                break
            }
        }
    }

    private static func tokenize(_ d: String) -> [Token] {
        var out: [Token] = []
        var buf = ""
        func flush() {
            if !buf.isEmpty, let v = Double(buf) {
                out.append(.num(CGFloat(v)))
            }
            buf = ""
        }
        for ch in d {
            if ch.isLetter {
                flush()
                out.append(.cmd(ch))
            } else if ch == "," || ch == " " || ch == "\n" || ch == "\t" || ch == "\r" {
                flush()
            } else {
                if (ch == "-" || ch == "+"), !buf.isEmpty,
                   !buf.hasSuffix("e"), !buf.hasSuffix("E") {
                    flush()
                }
                buf.append(ch)
            }
        }
        flush()
        return out
    }
}

// MARK: - 手绘线性图标（APK 内无对应矢量的三项 + 车况盾牌）

struct SeatLineShape: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 36
        var p = Path()
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.midX + (x - 18) * s, y: rect.midY + (y - 18) * s)
        }
        // 椅背
        p.move(to: pt(14, 8))
        p.addLine(to: pt(14, 18))
        p.addQuadCurve(to: pt(19, 23), control: pt(14, 23))
        p.addLine(to: pt(27, 23))
        // 坐垫底边
        p.move(to: pt(11, 27))
        p.addLine(to: pt(27, 27))
        return p
    }
}

struct DefrostLineShape: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 36
        var p = Path()
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.midX + (x - 18) * s, y: rect.midY + (y - 18) * s)
        }
        // 后窗外框
        p.move(to: pt(9, 9))
        p.addLine(to: pt(27, 9))
        p.addLine(to: pt(27, 27))
        p.addLine(to: pt(9, 27))
        p.closeSubpath()
        // 加热丝
        for x in [14, 18, 22] as [CGFloat] {
            p.move(to: pt(x, 14))
            p.addLine(to: pt(x, 22))
        }
        return p
    }
}

struct WaveLineShape: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 36
        var p = Path()
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.midX + (x - 18) * s, y: rect.midY + (y - 18) * s)
        }
        // 三层波纹
        p.move(to: pt(9, 16))
        p.addQuadCurve(to: pt(27, 16), control: pt(18, 7))
        p.move(to: pt(12.5, 21))
        p.addQuadCurve(to: pt(23.5, 21), control: pt(18, 15))
        p.move(to: pt(16, 26))
        p.addQuadCurve(to: pt(20, 26), control: pt(18, 23.5))
        // 中心点
        p.addEllipse(in: CGRect(x: rect.midX + (18 - 18) * s - 1.1 * s,
                                y: rect.midY + (28.5 - 18) * s - 0.9 * s,
                                width: 2.2 * s, height: 2.2 * s))
        return p
    }
}

struct ShieldCheckShape: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 36
        var p = Path()
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.midX + (x - 18) * s, y: rect.midY + (y - 18) * s)
        }
        // 盾牌
        p.move(to: pt(18, 6))
        p.addLine(to: pt(28, 10))
        p.addLine(to: pt(28, 18))
        p.addQuadCurve(to: pt(18, 30), control: pt(26, 26))
        p.addQuadCurve(to: pt(8, 18), control: pt(10, 26))
        p.addLine(to: pt(8, 10))
        p.closeSubpath()
        // 勾
        p.move(to: pt(13.5, 18))
        p.addLine(to: pt(17, 21.5))
        p.addLine(to: pt(23, 15))
        return p
    }
}

// MARK: - 快捷控车图标（按安卓资源映射）

struct QuickActionIcon: View {
    var action: QuickAction
    var size: CGFloat = 26
    var color: Color = .primary

    var body: some View {
        Group {
            switch action {
            case .lock:
                AndroidVectorIcon(paths: AndroidIconPaths.lock, color: color)
            case .unlock:
                AndroidVectorIcon(paths: AndroidIconPaths.unlock, color: color)
            case .window:
                AndroidVectorIcon(paths: AndroidIconPaths.window, color: color)
            case .tailgate:
                AndroidVectorIcon(paths: AndroidIconPaths.trunk, color: color)
            case .findCar:
                AndroidVectorIcon(paths: AndroidIconPaths.seek, color: color)
            case .rearDefrost:
                DefrostLineShape().stroke(color, style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
            case .seat:
                SeatLineShape().stroke(color, style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
            case .passiveEntry:
                WaveLineShape().stroke(color, style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
            }
        }
        .frame(width: size, height: size)
    }
}
