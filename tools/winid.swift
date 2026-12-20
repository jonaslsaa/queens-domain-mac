// winid: print "<windowID> <x> <y> <w> <h> <title>" for the largest window (any Space) owned by a Wine process.
// Used to screenshot only the game window: screencapture -l <windowID> out.png
// Usage: winid ["sub1|sub2|..."]   owner-name substrings, case-insensitive (default "wine|shipping|queensdomain|.exe")
import CoreGraphics
import Foundation

let needles = (CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "wine|shipping|queensdomain|.exe").lowercased().split(separator: "|").map(String.init)
let opts: CGWindowListOption = [.optionAll, .excludeDesktopElements]   // all Spaces: a fullscreen game in another Space still counts
guard let list = CGWindowListCopyWindowInfo(opts, kCGNullWindowID) as? [[String: Any]] else { exit(1) }
var best: (id: Int, area: Double, x: Double, y: Double, w: Double, h: Double, title: String)?
for w in list {
    let owner = (w[kCGWindowOwnerName as String] as? String ?? "").lowercased()
    guard needles.contains(where: { owner.contains($0) }), (w[kCGWindowLayer as String] as? Int ?? 0) < 1000,   // Wine raises fullscreen windows to layer ~26
          let b = w[kCGWindowBounds as String] as? [String: Double],
          let id = w[kCGWindowNumber as String] as? Int else { continue }
    let width = b["Width"] ?? 0, height = b["Height"] ?? 0
    guard width >= 200, height >= 150 else { continue }   // skip tiny helper windows
    if width * height > (best?.area ?? 0) {
        best = (id, width * height, b["X"] ?? 0, b["Y"] ?? 0, width, height, w[kCGWindowName as String] as? String ?? "")
    }
}
guard let b = best else { exit(2) }
print("\(b.id) \(Int(b.x)) \(Int(b.y)) \(Int(b.w)) \(Int(b.h)) \(b.title)")
