// 职责：标准 XMP 旁车写入：xmp:Rating / xmp:Label / dc:subject，源文件零改动。
// [DESKTOP-VERIFY] LR/C1 导入导出实测前，UI 只能写「导出标签文件」，不得写「无损交接」。
import Foundation

struct StandardXMPSidecarWriter: XMPSidecarWriter {
    func writeSidecar(for manifest: XMPManifest, sourceURL: URL) async throws -> URL {
        guard sourceURL.lastPathComponent.count > 0 else {
            throw Z30Error.invalidInput("源文件路径为空")
        }
        let sidecar = sourceURL.deletingPathExtension().appendingPathExtension("xmp")
        guard sidecar != sourceURL else {
            throw Z30Error.invalidInput("旁车路径与源文件重合，拒绝写入")
        }
        let packet = Self.render(manifest)
        do {
            try packet.write(to: sidecar, atomically: true, encoding: .utf8)
        } catch {
            throw Z30Error.system("写入 XMP 旁车失败：\(error)")
        }
        return sidecar
    }

    private static func render(_ manifest: XMPManifest) -> String {
        let label = Self.escape(manifest.color.xmpValue)
        let tags = manifest.tags.map { "         <rdf:li>\(Self.escape($0))</rdf:li>" }
            .joined(separator: "\n")
        return """
        <?xpacket begin="" id="W5M0MpCehiHzreSzNTczkc9d"?>
        <x:xmpmeta xmlns:x="adobe:ns:meta/">
          <rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
            <rdf:Description rdf:about=""
                xmlns:xmp="http://ns.adobe.com/xap/1.0/"
                xmlns:dc="http://purl.org/dc/elements/1.1/"
                xmlns:z30="https://example.invalid/z30mate/1.0/"
                xmp:Rating="\(manifest.stars)"
                xmp:Label="\(label)"
                z30:assetID="\(Self.escape(manifest.assetID))">
              <dc:subject>
                <rdf:Bag>
        \(tags)
                </rdf:Bag>
              </dc:subject>
            </rdf:Description>
          </rdf:RDF>
        </x:xmpmeta>
        <?xpacket end="w"?>
        """
    }

    private static func escape(_ text: String) -> String {
        var out = ""
        out.reserveCapacity(text.count)
        for character in text {
            switch character {
            case "&": out += "&amp;"
            case "<": out += "&lt;"
            case ">": out += "&gt;"
            case "\"": out += "&quot;"
            case "'": out += "&apos;"
            default: out.append(character)
            }
        }
        return out
    }
}
