import Foundation
import Speech
import Translation

func L(_ s: String) -> Locale { Locale(identifier: s) }

@main
struct Probe {
    static func main() async {
        print("SpeechTranscriber.isAvailable:", SpeechTranscriber.isAvailable)
        print("maximumReservedLocales:", AssetInventory.maximumReservedLocales)
        let reserved = await AssetInventory.reservedLocales
        print("reservedLocales:", reserved.map(\.identifier))

        let supported = await SpeechTranscriber.supportedLocales
        let installed = await SpeechTranscriber.installedLocales
        print("supported count:", supported.count)
        print("supported en/zh:", supported.map(\.identifier).filter { $0.hasPrefix("en") || $0.hasPrefix("zh") })
        print("installed:", installed.map(\.identifier))

        for id in ["en-US", "zh-CN"] {
            let eq = await SpeechTranscriber.supportedLocale(equivalentTo: L(id))
            let t = SpeechTranscriber(locale: L(id), preset: .progressiveTranscription)
            let status = await AssetInventory.status(forModules: [t])
            print("  \(id): equivalent=\(eq?.identifier ?? "nil") assetStatus=\(status)")
            let fmts = await t.availableCompatibleAudioFormats
            print("  \(id): formats=\(fmts.count) first=\(fmts.first.map { "\($0.sampleRate)Hz ch\($0.channelCount) \($0.commonFormat.rawValue)" } ?? "none")")
        }

        let la = LanguageAvailability()
        for (s, t) in [("en", "zh-Hans"), ("zh-Hans", "en")] {
            let st = await la.status(from: L(s).language, to: L(t).language)
            print("translate \(s)->\(t):", st)
        }
    }
}
