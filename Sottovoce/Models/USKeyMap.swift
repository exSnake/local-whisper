import CoreGraphics

/// The US keyboard layout: the virtual key code of each typeable character and whether it needs Shift.
enum USKeyMap {
    /// The key for `character`, or nil when the US layout cannot type it.
    static func key(for character: Character) -> (keyCode: CGKeyCode, shift: Bool)? {
        keys[character]
    }

    private static let keys: [Character: (keyCode: CGKeyCode, shift: Bool)] = [
        "a": (0, false),  "A": (0, true),
        "b": (11, false), "B": (11, true),
        "c": (8, false),  "C": (8, true),
        "d": (2, false),  "D": (2, true),
        "e": (14, false), "E": (14, true),
        "f": (3, false),  "F": (3, true),
        "g": (5, false),  "G": (5, true),
        "h": (4, false),  "H": (4, true),
        "i": (34, false), "I": (34, true),
        "j": (38, false), "J": (38, true),
        "k": (40, false), "K": (40, true),
        "l": (37, false), "L": (37, true),
        "m": (46, false), "M": (46, true),
        "n": (45, false), "N": (45, true),
        "o": (31, false), "O": (31, true),
        "p": (35, false), "P": (35, true),
        "q": (12, false), "Q": (12, true),
        "r": (15, false), "R": (15, true),
        "s": (1, false),  "S": (1, true),
        "t": (17, false), "T": (17, true),
        "u": (32, false), "U": (32, true),
        "v": (9, false),  "V": (9, true),
        "w": (13, false), "W": (13, true),
        "x": (7, false),  "X": (7, true),
        "y": (16, false), "Y": (16, true),
        "z": (6, false),  "Z": (6, true),
        "0": (29, false), "1": (18, false), "2": (19, false),
        "3": (20, false), "4": (21, false), "5": (23, false),
        "6": (22, false), "7": (26, false), "8": (28, false),
        "9": (25, false),
        "!": (18, true),  "@": (19, true),  "#": (20, true),
        "$": (21, true),  "%": (23, true),  "^": (22, true),
        "&": (26, true),  "*": (28, true),  "(": (25, true),
        ")": (29, true),
        " ": (49, false),
        "\n": (36, false),
        "\t": (48, false),
        "-": (27, false), "_": (27, true),
        "=": (24, false), "+": (24, true),
        "[": (33, false), "{": (33, true),
        "]": (30, false), "}": (30, true),
        "\\": (42, false), "|": (42, true),
        ";": (41, false), ":": (41, true),
        "'": (39, false), "\"": (39, true),
        ",": (43, false), "<": (43, true),
        ".": (47, false), ">": (47, true),
        "/": (44, false), "?": (44, true),
        "`": (50, false), "~": (50, true),
    ]
}
