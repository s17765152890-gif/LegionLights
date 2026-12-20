import Foundation
import IOKit.hid

enum Zone: Int, CaseIterable, Codable {
    case front, top, rear, cpu, logo
    var title: String { ["进气风扇 × 2", "顶部风扇", "后置风扇", "CPU 风扇", "前面板标志"][rawValue] }
    var ids: [UInt8] { [[16, 20, 22], [18, 21], [17], [19], [23]][rawValue] }
}
enum Effect: Int, CaseIterable, Codable {
    case solid = 1
    case breathe = 3
    case rainbow = 9
    case wave = 4
    case spectrum = 6
    case meteor = 11
    case stars = 12
    case random = 10
    case blink = 2
    case off = 0
    var title: String {
        switch self {
        case .solid: return "常亮"
        case .breathe: return "静谧呼吸"
        case .rainbow: return "幻夜彩虹"
        case .wave: return "彩虹波浪"
        case .spectrum: return "旋转光谱"
        case .meteor: return "流星"
        case .stars: return "彩虹流星"
        case .random: return "随机"
        case .blink: return "闪烁"
        case .off: return "熄灭"
        }
    }
    var tintable: Bool { [.solid, .blink, .breathe, .spectrum, .meteor].contains(self) }
    var adjustable: Bool { ![.solid, .stars, .off].contains(self) }
}
struct Light: Codable, Equatable {
    var effect: Effect = .solid
    var rgb: Int = 0xffff00
    var level: Int = 4
    var speed: Int = 2
    var valid: Bool { (1...4).contains(speed) && (1...4).contains(level) && (0...0xffffff).contains(rgb) }
    var bytes: [UInt8] { [16, 8, 0].map { UInt8((rgb >> $0) & 255) } }
}
struct SceneData: Codable, Equatable {
    var lights: [Light]
    var sync: Bool
    init(_ light: Light = Light(), sync: Bool = false) {
        lights = Array(repeating: light, count: Zone.allCases.count)
        self.sync = sync
    }
    var valid: Bool {
        lights.count == Zone.allCases.count && lights.allSatisfy(\.valid)
            && (!sync
                || (Set(lights.map(\.effect)).count == 1 && [.meteor, .stars].contains(lights[0].effect)))
    }
    func reports() throws -> [[UInt8]] {
        guard valid else { throw LightError("主题参数无效") }
        var packets: [[UInt8]] = [[0xcc, 0x42, 0]]
        for zone in Zone.allCases {
            let light = lights[zone.rawValue]
            let mode = light.effect
            let color = mode.tintable ? light.bytes : [0, 211, 254]
            let speed = mode.adjustable && !sync ? light.speed : 4
            let brightness = mode == .breathe || mode == .off ? 4 : light.level
            for id in zone.ids {
                packets.append([0xcc, id, UInt8(mode.rawValue), UInt8(speed), UInt8(brightness)] + color)
            }
        }
        packets.append([0xcc, 0x2d, 0xff, 0xff])
        if sync { packets += [[0xcc, 0x41, 0xff], [0xcc, 0x42, 1]] }
        return packets.map { $0 + [UInt8](repeating: 0, count: 64 - $0.count) }
    }
}
struct LightError: LocalizedError {
    var errorDescription: String?
    init(_ text: String) { errorDescription = text }
}
enum Controller {
    static func run(_ scene: SceneData? = nil) throws -> Int {
        let packets = try scene?.reports() ?? []
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, 0)
        defer { IOHIDManagerClose(manager, 0) }
        IOHIDManagerSetDeviceMatching(
            manager,
            ["VendorID": 0x17ef, "ProductID": 0xc955, "PrimaryUsagePage": 0xff89, "Transport": "USB"]
                as CFDictionary)
        guard let devices = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice>,
            devices.count == 1, let dev = devices.first,
            IOHIDDeviceGetProperty(dev, "Product" as CFString) as? String == "ITE Device(8297)",
            IOHIDDeviceGetProperty(dev, "MaxFeatureReportSize" as CFString) as? Int == 64,
            let desc = IOHIDDeviceGetProperty(dev, "ReportDescriptor" as CFString) as? Data,
            desc.range(of: Data([0x85, 0xcc, 0x09, 1, 0x15, 0, 0x26, 0xff, 0, 0x75, 8, 0x95, 0x3f, 0xb1]))
                != nil
        else { throw LightError("未找到唯一匹配的联想 C955 灯控器") }
        let result = IOHIDDeviceOpen(dev, 0)
        guard result == 0 else { throw LightError(String(format: "打开灯控器失败 0x%08X", result)) }
        defer { IOHIDDeviceClose(dev, 0) }
        for (i, packet) in packets.enumerated() {
            let status = IOHIDDeviceSetReport(dev, kIOHIDReportTypeFeature, 0xcc, packet, packet.count)
            guard status == 0 else {
                throw LightError(String(format: "第 %d 包发送失败 0x%08X，请重新应用", i + 1, status))
            }
            Thread.sleep(forTimeInterval: 0.05)
        }
        return packets.count
    }
}
