import Foundation

/// 按键分类，对应频次环图的五个分组。
enum KeyCategory: String, Codable {
    case letter        // 字母
    case spaceReturn   // 空格 / 回车
    case modifier      // 修饰键
    case punct         // 标点
    case number        // 数字
    case other         // 方向键等其他

    /// 是否产生可见字符（用于计算输入速度，排除退格 / 方向键 / 修饰键）。
    var producesText: Bool {
        switch self {
        case .letter, .number, .punct, .spaceReturn: return true
        case .modifier, .other: return false
        }
    }
}

/// 一个虚拟键码到「展示标签 + 分类」的映射。
struct KeyToken {
    let label: String
    let category: KeyCategory
}

/// macOS 虚拟键码（US ANSI）到展示标签的静态映射。
/// 标签风格与设计稿热力图一致（字母大写、特殊键用符号）。
enum KeyMap {

    static let table: [UInt16: KeyToken] = {
        var t: [UInt16: KeyToken] = [:]

        // 字母
        let letters: [(UInt16, String)] = [
            (0, "A"), (1, "S"), (2, "D"), (3, "F"), (4, "H"), (5, "G"),
            (6, "Z"), (7, "X"), (8, "C"), (9, "V"), (11, "B"), (12, "Q"),
            (13, "W"), (14, "E"), (15, "R"), (16, "Y"), (17, "T"),
            (31, "O"), (32, "U"), (34, "I"), (35, "P"), (37, "L"),
            (38, "J"), (40, "K"), (45, "N"), (46, "M")
        ]
        for (code, label) in letters {
            t[code] = KeyToken(label: label, category: .letter)
        }

        // 数字（主键区）
        let numbers: [(UInt16, String)] = [
            (18, "1"), (19, "2"), (20, "3"), (21, "4"), (23, "5"),
            (22, "6"), (26, "7"), (28, "8"), (25, "9"), (29, "0")
        ]
        for (code, label) in numbers {
            t[code] = KeyToken(label: label, category: .number)
        }

        // 标点
        let puncts: [(UInt16, String)] = [
            (24, "="), (27, "-"), (30, "]"), (33, "["), (39, "'"),
            (41, ";"), (42, "\\"), (43, ","), (44, "/"), (47, "."), (50, "`")
        ]
        for (code, label) in puncts {
            t[code] = KeyToken(label: label, category: .punct)
        }

        // 空格 / 回车
        t[49] = KeyToken(label: "␣", category: .spaceReturn)
        t[36] = KeyToken(label: "⏎", category: .spaceReturn)
        t[76] = KeyToken(label: "⏎", category: .spaceReturn) // 小键盘 Enter

        // 修饰 / 编辑键
        t[51] = KeyToken(label: "⌫", category: .modifier)   // 退格
        t[48] = KeyToken(label: "⇥", category: .modifier)   // Tab
        t[53] = KeyToken(label: "⎋", category: .modifier)
        t[55] = KeyToken(label: "⌘", category: .modifier)
        t[54] = KeyToken(label: "⌘", category: .modifier)
        t[56] = KeyToken(label: "⇧", category: .modifier)
        t[60] = KeyToken(label: "⇧", category: .modifier)
        t[57] = KeyToken(label: "⇪", category: .modifier)
        t[58] = KeyToken(label: "⌥", category: .modifier)
        t[61] = KeyToken(label: "⌥", category: .modifier)
        t[59] = KeyToken(label: "⌃", category: .modifier)
        t[62] = KeyToken(label: "⌃", category: .modifier)
        t[63] = KeyToken(label: "fn", category: .modifier)
        t[117] = KeyToken(label: "⌦", category: .modifier)  // 前删除

        // 方向键
        t[123] = KeyToken(label: "◀", category: .other)
        t[124] = KeyToken(label: "▶", category: .other)
        t[125] = KeyToken(label: "▼", category: .other)
        t[126] = KeyToken(label: "▲", category: .other)

        return t
    }()

    static func token(for keyCode: UInt16) -> KeyToken {
        table[keyCode] ?? KeyToken(label: "•", category: .other)
    }

    /// 退格键的虚拟键码，用于统计「手滑率」。
    static let backspaceCode: UInt16 = 51

    /// 修饰键键码集合：用于区分「字符输入」与「修饰键」，计算 WPM 时排除修饰键。
    static let modifierCodes: Set<UInt16> = [54, 55, 56, 57, 58, 59, 60, 61, 62, 63]

    enum Hand { case left, right, thumb }

    /// 标准触摸打字法的手 / 手指归属（按展示标签）。用于左右手占比与「最辛苦的手指」。
    static let fingerMap: [String: (Hand, String)] = [
        // 左手
        "Q": (.left, "左小指"), "A": (.left, "左小指"), "Z": (.left, "左小指"), "1": (.left, "左小指"), "`": (.left, "左小指"),
        "W": (.left, "左无名指"), "S": (.left, "左无名指"), "X": (.left, "左无名指"), "2": (.left, "左无名指"),
        "E": (.left, "左中指"), "D": (.left, "左中指"), "C": (.left, "左中指"), "3": (.left, "左中指"),
        "R": (.left, "左食指"), "F": (.left, "左食指"), "V": (.left, "左食指"),
        "T": (.left, "左食指"), "G": (.left, "左食指"), "B": (.left, "左食指"), "4": (.left, "左食指"), "5": (.left, "左食指"),
        // 右手
        "Y": (.right, "右食指"), "H": (.right, "右食指"), "N": (.right, "右食指"),
        "U": (.right, "右食指"), "J": (.right, "右食指"), "M": (.right, "右食指"), "6": (.right, "右食指"), "7": (.right, "右食指"),
        "I": (.right, "右中指"), "K": (.right, "右中指"), ",": (.right, "右中指"), "8": (.right, "右中指"),
        "O": (.right, "右无名指"), "L": (.right, "右无名指"), ".": (.right, "右无名指"), "9": (.right, "右无名指"),
        "P": (.right, "右小指"), ";": (.right, "右小指"), "/": (.right, "右小指"), "0": (.right, "右小指"),
        "[": (.right, "右小指"), "]": (.right, "右小指"), "'": (.right, "右小指"), "-": (.right, "右小指"),
        "=": (.right, "右小指"), "\\": (.right, "右小指"), "⏎": (.right, "右小指"), "⌫": (.right, "右小指"),
        // 拇指
        "␣": (.thumb, "拇指")
    ]

    /// 设计稿热力图的固定键盘布局：每个单元是 (标签, 相对宽度)。
    static let layout: [[(String, Double)]] = [
        [("`", 1), ("1", 1), ("2", 1), ("3", 1), ("4", 1), ("5", 1), ("6", 1),
         ("7", 1), ("8", 1), ("9", 1), ("0", 1), ("-", 1), ("=", 1), ("⌫", 2)],
        [("⇥", 1.5), ("Q", 1), ("W", 1), ("E", 1), ("R", 1), ("T", 1), ("Y", 1),
         ("U", 1), ("I", 1), ("O", 1), ("P", 1), ("[", 1), ("]", 1), ("\\", 1.5)],
        [("⇪", 1.8), ("A", 1), ("S", 1), ("D", 1), ("F", 1), ("G", 1), ("H", 1),
         ("J", 1), ("K", 1), ("L", 1), (";", 1), ("'", 1), ("⏎", 1.9)],
        [("⇧", 2.3), ("Z", 1), ("X", 1), ("C", 1), ("V", 1), ("B", 1), ("N", 1),
         ("M", 1), (",", 1), (".", 1), ("/", 1), ("⇧", 2.3)],
        [("fn", 1), ("⌃", 1), ("⌥", 1), ("⌘", 1.3), ("␣", 6.5), ("⌘", 1.3),
         ("⌥", 1), ("◀", 1), ("▼", 1), ("▶", 1)]
    ]
}
