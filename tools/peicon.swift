// peicon: extract the largest icon from a Windows .exe and write it as a 1024px PNG.
// Used by the launcher to give the app the installed game's own icon (no Homebrew tools needed).
// Usage: peicon <file.exe> <out.png>     exit 0 on success, 1 on failure
import AppKit

func fail(_ m: String) -> Never { FileHandle.standardError.write((m + "\n").data(using: .utf8)!); exit(1) }
guard CommandLine.arguments.count == 3 else { fail("usage: peicon <file.exe> <out.png>") }
guard let d = FileManager.default.contents(atPath: CommandLine.arguments[1]) else { fail("cannot read exe") }
let b = [UInt8](d)

func u16(_ o: Int) -> Int { o + 2 <= b.count ? Int(b[o]) | Int(b[o + 1]) << 8 : 0 }
func u32(_ o: Int) -> Int { o + 4 <= b.count ? u16(o) | u16(o + 2) << 16 : 0 }

// PE headers -> resource directory RVA, section table
let pe = u32(0x3C)
guard u32(pe) == 0x4550 else { fail("not a PE file") }
let nSections = u16(pe + 6), optSize = u16(pe + 20), opt = pe + 24
let dataDirs = opt + (u16(opt) == 0x20B ? 112 : 96)
let rsrcRVA = u32(dataDirs + 2 * 8)
guard rsrcRVA != 0 else { fail("no resources") }
var sections: [(va: Int, vsize: Int, raw: Int, rawSize: Int)] = []
for i in 0..<nSections {
    let s = opt + optSize + i * 40
    sections.append((u32(s + 12), u32(s + 8), u32(s + 20), u32(s + 16)))
}
func fileOffset(_ rva: Int) -> Int? {
    for s in sections where rva >= s.va && rva < s.va + max(s.vsize, s.rawSize) { return rva - s.va + s.raw }
    return nil
}
guard let root = fileOffset(rsrcRVA) else { fail("bad resource section") }

// Walk type -> name -> language; collect RT_ICON (3) leaves
func entries(_ dir: Int) -> [(id: Int, off: Int, isDir: Bool)] {
    let n = u16(dir + 12) + u16(dir + 14)
    return (0..<n).map { i in
        let e = dir + 16 + i * 8, v = u32(e + 4)
        return (u32(e), v & 0x7FFF_FFFF, v & 0x8000_0000 != 0)
    }
}
var icons: [(off: Int, size: Int)] = []
for t in entries(root) where t.id == 3 && t.isDir {
    for n in entries(root + t.off) where n.isDir {
        for l in entries(root + n.off) where !l.isDir {
            let leaf = root + l.off
            if let o = fileOffset(u32(leaf)) { icons.append((o, u32(leaf + 4))) }
        }
    }
}
guard let best = icons.filter({ $0.off + $0.size <= b.count }).max(by: { $0.size < $1.size }) else { fail("no icons") }

// Wrap the raw icon image (PNG or DIB) in a one-image .ico so NSImage can decode either kind
let img = Array(b[best.off ..< best.off + best.size])
var w = 0, h = 0
if img.starts(with: [0x89, 0x50, 0x4E, 0x47]) {
    w = Int(img[16]) << 24 | Int(img[17]) << 16 | Int(img[18]) << 8 | Int(img[19]); h = w
} else {
    w = Int(img[4]) | Int(img[5]) << 8; h = w
}
var ico: [UInt8] = [0, 0, 1, 0, 1, 0]
ico += [UInt8(w >= 256 ? 0 : w), UInt8(h >= 256 ? 0 : h), 0, 0, 1, 0, 32, 0]
for v in [img.count, 22] { ico += [UInt8(v & 0xFF), UInt8(v >> 8 & 0xFF), UInt8(v >> 16 & 0xFF), UInt8(v >> 24 & 0xFF)] }
ico += img
guard let src = NSImage(data: Data(ico)), let cg = src.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fail("cannot decode icon")
}

// Scale to 1024x1024 PNG
let size = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSGraphicsContext.current?.imageInterpolation = .high
NSGraphicsContext.current?.cgContext.draw(cg, in: CGRect(x: 0, y: 0, width: size, height: size))
NSGraphicsContext.restoreGraphicsState()
guard let png = rep.representation(using: .png, properties: [:]) else { fail("png encode failed") }
do { try png.write(to: URL(fileURLWithPath: CommandLine.arguments[2])) } catch { fail("write failed: \(error)") }
