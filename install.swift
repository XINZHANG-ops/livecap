import Foundation
import Speech

func L(_ s: String) -> Locale { Locale(identifier: s) }

@main
struct Install {
    static func main() async {
        let ids = ["en-US", "zh-CN"]

        for id in ids {
            do {
                let ok = try await AssetInventory.reserve(locale: L(id))
                print("reserve \(id): \(ok)")
            } catch {
                print("reserve \(id) FAILED: \(error)")
            }
        }

        let modules = ids.map { SpeechTranscriber(locale: L($0), preset: .progressiveTranscription) }
        let status = await AssetInventory.status(forModules: modules)
        print("combined status before: \(status)")

        do {
            if let req = try await AssetInventory.assetInstallationRequest(supporting: modules) {
                print("downloading… (\(req.progress.totalUnitCount) units)")
                let obs = req.progress.observe(\.fractionCompleted) { p, _ in
                    print(String(format: "  %.1f%%", p.fractionCompleted * 100))
                }
                try await req.downloadAndInstall()
                obs.invalidate()
                print("download done")
            } else {
                print("nothing to install")
            }
        } catch {
            print("install FAILED: \(error)")
        }

        print("combined status after: \(await AssetInventory.status(forModules: modules))")
        print("installed:", await SpeechTranscriber.installedLocales.map(\.identifier))
        for m in modules {
            let f = await m.availableCompatibleAudioFormats
            print("\(m.selectedLocales.map(\.identifier)) formats=\(f.count)")
            for fmt in f { print("   \(fmt.sampleRate)Hz ch\(fmt.channelCount) common=\(fmt.commonFormat.rawValue) interleaved=\(fmt.isInterleaved)") }
        }
    }
}
