import Foundation

@main struct Test {
    static func main() throws {
        let yellow = SceneData()
        let reports = try yellow.reports()
        precondition(
            reports.count == 10 && reports.map { $0[1] } == [66, 16, 20, 22, 18, 21, 17, 19, 23, 45])
        for report in reports[1...8] { precondition(Array(report[2...7]) == [1, 4, 4, 255, 255, 0]) }
        for effect in Effect.allCases {
            for sync in [false, true] {
                let scene = SceneData(Light(effect: effect), sync: sync)
                if !scene.valid { continue }
                let batch = try scene.reports()
                precondition(batch.allSatisfy { $0.count == 64 && $0[0] == 204 && $0[1] != 94 })
            }
        }
        for preset in Theme.builtins {
            let data = try JSONEncoder().encode(preset)
            let decoded = try JSONDecoder().decode(Theme.self, from: data)
            precondition(decoded == preset)
            let frames = try decoded.scene.reports()
            precondition(frames.count == (decoded.scene.sync ? 12 : 10))
            precondition(frames.allSatisfy { $0.count == 64 && $0[1] != 0x5e })
        }
        var split = yellow
        split.lights[Zone.logo.rawValue].rgb = 0x00d3fe
        let different = try split.reports()
        precondition(Array(different[8][5...7]) == [0, 211, 254] && different[1] == reports[1])
        split.lights[0].level = 5
        precondition(!split.valid)
        print("Offline packet and theme checks passed")
        if CommandLine.arguments.dropFirst().elementsEqual(["--probe"]) {
            _ = try Controller.run()
            print("C955 connected. No lighting packets sent.")
        }
        if CommandLine.arguments.dropFirst().elementsEqual(["--yellow"]) {
            print("Yellow #FFFF00, accepted reports:", try Controller.run(yellow))
        }
    }
}
