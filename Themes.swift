import Foundation

struct Theme: Codable, Identifiable, Equatable {
    let id: String
    let name: String
    let scene: SceneData
    init(_ name: String, _ scene: SceneData, id: String = UUID().uuidString) {
        self.name = name
        self.scene = scene
        self.id = id
    }
    static let builtins: [Theme] = {
        let modes: [Effect] = [.rainbow, .breathe, .wave, .spectrum, .meteor, .stars]
        let presets = modes.map { effect in
            let cycle = effect == .meteor || effect == .stars
            return Theme(
                effect.title,
                SceneData(Light(effect: effect, rgb: 0x00d3fe, speed: cycle ? 3 : 2), sync: cycle),
                id: "preset-\(effect.rawValue)")
        }
        return [Theme("明黄常亮", SceneData(), id: "yellow")] + presets + [
            Theme("全部熄灭", SceneData(Light(effect: .off)), id: "off")
        ]
    }()
}
struct Library: Codable {
    var saved: [Theme] = []
    var last: SceneData?
    static let key = "lighting.v1"
    static func load() -> Library {
        guard let data = UserDefaults.standard.data(forKey: key),
            let lib = try? JSONDecoder().decode(Self.self, from: data),
            lib.saved.allSatisfy({ $0.scene.valid }), lib.last?.valid != false
        else { return Library() }
        return lib
    }
    func save() { UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: Self.key) }
}
