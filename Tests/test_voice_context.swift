import Foundation
import Darwin

// Test-owned types exercise the reader without impersonating native classes or
// changing the production host guard. No real message, URL or account is used.
private struct Identity { var peer = 12; var cmid = 34 }
private struct Audio {
    var id = 56
    var owner_id = 78
    var duration = 9
    var link_ogg = "https://example.test/fixture.ogg"
}
private struct Services { var host = 78 }
private struct Model {
    enum Source {
        case remote(audioMessage: Audio, rootUMID: Identity?, messageUMID: Identity, attachmentIndex: Int)
        case local(uploadKey: String, attachmentIndex: Int)
    }
    var duration = 9
    var isOutgoing = true
    var source: Source = .remote(audioMessage: Audio(), rootUMID: nil, messageUMID: Identity(), attachmentIndex: 0)
}
private final class Voice: NSObject {
    var model: Model? = Model()
    var services: Services? = Services()
}
private final class ReflectedVoice: NSObject, CustomReflectable {
    var mirrorReads = 0
    var customMirror: Mirror {
        mirrorReads += 1
        return Mirror(reflecting: Voice())
    }
}

@main
private enum VoiceContextTests {
    static func main() {
        let types = AresVoiceContextTypes(view: String(reflecting: Voice.self), model: String(reflecting: Model.self),
            services: String(reflecting: Services.self), audio: String(reflecting: Audio.self), identity: String(reflecting: Identity.self))
        func read(_ voice: Voice) -> NSDictionary? { AresReadVoiceContext(voice, types: types) }
        func rejects(_ mutate: (Voice) -> Void) {
            let voice = Voice(); mutate(voice); precondition(read(voice) == nil)
        }
        let voice = Voice()
        if read(voice) == nil {
            func shape(_ value: Any, _ path: String, _ depth: Int = 0) {
                guard depth < 5 else { return }
                let mirror = Mirror(reflecting: value)
                print("FIXTURE", path, String(reflecting: Swift.type(of: value)),
                      String(describing: mirror.displayStyle), value is any CustomReflectable,
                      mirror.children.map { $0.label ?? "<unlabelled>" })
                for child in mirror.children {
                    if mirror.displayStyle == .optional || ["model", "services", "source", "remote", "audioMessage", "messageUMID"].contains(child.label ?? "") {
                        shape(child.value, path + "." + (child.label ?? "?"), depth + 1)
                    }
                }
            }
            print("FIXTURE EXPECTED", types)
            shape(voice, "view")
            fflush(stdout)
        }
        precondition(read(voice)?.isEqual(to: ["url": "https://example.test/fixture.ogg", "peer": 12, "cmid": 34,
            "attachmentIndex": 0, "audioID": 56, "ownerID": 78, "duration": 9, "host": 78]) == true)
        rejects { $0.model = nil }
        rejects { $0.services = nil }
        rejects { $0.model?.isOutgoing = false }
        rejects { $0.model?.duration = 0 }
        rejects { $0.model?.duration = 10 }
        rejects { $0.services?.host = 0 }
        rejects { $0.services?.host = 79 }
        rejects { $0.model?.source = .local(uploadKey: "fixture", attachmentIndex: 0) }
        rejects { $0.model?.source = .remote(audioMessage: Audio(), rootUMID: Identity(), messageUMID: Identity(), attachmentIndex: 0) }
        rejects { $0.model?.source = .remote(audioMessage: Audio(), rootUMID: nil, messageUMID: Identity(peer: 0, cmid: 34), attachmentIndex: 0) }
        rejects { $0.model?.source = .remote(audioMessage: Audio(), rootUMID: nil, messageUMID: Identity(peer: 12, cmid: 0), attachmentIndex: 0) }
        rejects { $0.model?.source = .remote(audioMessage: Audio(), rootUMID: nil, messageUMID: Identity(), attachmentIndex: -1) }
        for invalid in [Audio(id: 0), Audio(owner_id: -1), Audio(duration: 0), Audio(link_ogg: ""),
                        Audio(link_ogg: String(repeating: "a", count: 8193))] {
            rejects { $0.model?.source = .remote(audioMessage: invalid, rootUMID: nil, messageUMID: Identity(), attachmentIndex: 0) }
        }
        let group = Voice()
        group.model?.source = .remote(audioMessage: Audio(), rootUMID: nil, messageUMID: Identity(peer: -12, cmid: 34), attachmentIndex: 2)
        precondition(read(group)?["peer"] as? Int == -12 && read(group)?["attachmentIndex"] as? Int == 2)
        for incorrect in [
            AresVoiceContextTypes(view: "wrong", model: types.model, services: types.services, audio: types.audio, identity: types.identity),
            AresVoiceContextTypes(view: types.view, model: "wrong", services: types.services, audio: types.audio, identity: types.identity),
            AresVoiceContextTypes(view: types.view, model: types.model, services: "wrong", audio: types.audio, identity: types.identity),
            AresVoiceContextTypes(view: types.view, model: types.model, services: types.services, audio: "wrong", identity: types.identity),
            AresVoiceContextTypes(view: types.view, model: types.model, services: types.services, audio: types.audio, identity: "wrong")
        ] { precondition(AresReadVoiceContext(voice, types: incorrect) == nil) }
        let reflected = ReflectedVoice()
        let reflectedTypes = AresVoiceContextTypes(view: String(reflecting: ReflectedVoice.self), model: types.model,
            services: types.services, audio: types.audio, identity: types.identity)
        precondition(AresReadVoiceContext(reflected, types: reflectedTypes) == nil && reflected.mirrorReads == 0)
        precondition(AresVoiceContextBridge.context(forView: NSObject()) == nil)
        print("PASS: voice identity, outgoing owner, remote case, optional root, type fingerprints and reflection boundaries (test-owned models)")
    }
}
