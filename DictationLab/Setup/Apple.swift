// Standalone opt-in provisioning only. This source is not linked into the lab.
import Foundation
import Speech
guard CommandLine.arguments.dropFirst().elementsEqual(["--install-en-IN"]) else {
    print("No changes. Use --install-en-IN only to request Apple's Indian English speech assets.")
    exit(0)
}
Task {
    do {
        guard let locale=await SpeechTranscriber.supportedLocales.first(where:{$0.identifier.replacingOccurrences(of:"-",with:"_") == "en_IN"}) else {
            print("This system does not report support for Indian English."); exit(1)
        }
        let module=SpeechTranscriber(locale:locale,transcriptionOptions:[],reportingOptions:[.volatileResults],attributeOptions:[.audioTimeRange,.transcriptionConfidence])
        if let request = try await AssetInventory.assetInstallationRequest(supporting:[module]) {
            try await request.downloadAndInstall()
        }
        let status = await AssetInventory.status(forModules:[module])
        print(locale.identifier,status)
        exit(status == .installed ? 0 : 1)
    } catch { print(error.localizedDescription); exit(1) }
}
dispatchMain()
