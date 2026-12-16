import Foundation

struct AresVoiceContextTypes {
    let view: String
    let model: String
    let services: String
    let audio: String
    let identity: String
}

private let nativeVoiceTypes = AresVoiceContextTypes(
    view: "EDFalcon.VoiceMessageContentView",
    model: "EDFalcon.V92RxLgs9lmfLzg6BBe8We9MbynSst5q.Model",
    services: "EDFalcon.XI9XTzVFiAvedgdtMvHa2tmP8lDPFsrk",
    audio: "GWFalconCobalt.Domain.AudioMessage",
    identity: "GWFalconCobalt.U5nykitbUYy6ULNIobOVw8iVaT7tiPvm"
)

private func present(_ value: Any?) -> Any? {
    guard let value else { return nil }
    // Inspect the standard Optional container directly. Casting nil optionals
    // to an optional protocol existential can collapse a valid absent value.
    if String(reflecting: Swift.type(of: value)).hasPrefix("Swift.Optional<") {
        let mirror = Mirror(reflecting: value)
        guard mirror.displayStyle == .optional, mirror.children.count <= 1 else { return nil }
        return mirror.children.first?.value
    }
    return value
}

private func absentIdentity(_ value: Any?, type: String) -> Bool {
    guard let value, String(reflecting: Swift.type(of: value)) == "Swift.Optional<\(type)>" else { return false }
    let mirror = Mirror(reflecting: value)
    return mirror.displayStyle == .optional && mirror.children.isEmpty
}

private func fields(_ value: Any?, type: String?, style: Mirror.DisplayStyle,
                    labels: Set<String>) -> [String: Any]? {
    guard let value = present(value), !(value is any CustomReflectable),
          type == nil || String(reflecting: Swift.type(of: value)) == type else { return nil }
    let mirror = Mirror(reflecting: value)
    guard mirror.displayStyle == style, mirror.children.count <= 32 else { return nil }
    var selected: [String: Any] = [:]
    for child in mirror.children {
        guard let label = child.label, labels.contains(label) else { continue }
        guard selected[label] == nil else { return nil }
        selected[label] = child.value
    }
    return selected.count == labels.count ? selected : nil
}

// Read the fields recorded in the verified binaries. Only scalar identity and
// the already-provided Ogg URL leave this function. Native callbacks are unused.
func AresReadVoiceContext(_ view: Any, types: AresVoiceContextTypes) -> NSDictionary? {
    guard let root = fields(view, type: types.view, style: .class, labels: ["model", "services"]),
          let model = fields(root["model"], type: types.model, style: .struct,
                             labels: ["duration", "isOutgoing", "source"]),
          model["isOutgoing"] as? Bool == true,
          let duration = model["duration"] as? Int, duration > 0,
          let services = fields(root["services"], type: types.services, style: .struct, labels: ["host"]),
          let host = services["host"] as? Int, host > 0,
          let source = present(model["source"]), !(source is any CustomReflectable) else { return nil }
    let sourceName = String(reflecting: Swift.type(of: source))
    guard sourceName.hasPrefix(types.model + "."), sourceName.hasSuffix(".Source") else { return nil }
    let sourceMirror = Mirror(reflecting: source)
    guard sourceMirror.displayStyle == .enum, sourceMirror.children.count == 1,
          let remote = sourceMirror.children.first, remote.label == "remote",
          let payload = fields(remote.value, type: nil, style: .tuple,
                               labels: ["audioMessage", "rootUMID", "messageUMID", "attachmentIndex"]),
          absentIdentity(payload["rootUMID"], type: types.identity),
          let index = payload["attachmentIndex"] as? Int, index >= 0,
          let identity = fields(payload["messageUMID"], type: types.identity, style: .struct, labels: ["peer", "cmid"]),
          let peer = identity["peer"] as? Int, peer != 0,
          let cmid = identity["cmid"] as? Int, cmid > 0,
          let audio = fields(payload["audioMessage"], type: types.audio, style: .struct,
                             labels: ["id", "owner_id", "duration", "link_ogg"]),
          let audioID = audio["id"] as? Int, audioID > 0,
          let owner = audio["owner_id"] as? Int, owner == host,
          audio["duration"] as? Int == duration,
          let url = audio["link_ogg"] as? String, !url.isEmpty, url.utf8.count <= 8192 else { return nil }
    return ["url": url, "peer": peer, "cmid": cmid, "attachmentIndex": index,
            "audioID": audioID, "ownerID": owner, "duration": duration, "host": host]
}

@objc(AresVoiceContextBridge)
final class AresVoiceContextBridge: NSObject {
    @objc(contextForView:)
    static func context(forView view: NSObject) -> NSDictionary? {
        guard Thread.isMainThread else { return nil }
        return AresReadVoiceContext(view, types: nativeVoiceTypes)
    }
}
