import SwiftUI

extension Color {
    init(rgb: Int) {
        self.init(
            .sRGB, red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
            blue: Double(rgb & 255) / 255)
    }
}
extension Light {
    var colors: [Color] {
        if effect == .off { return [.gray, .gray] }
        let c = Color(rgb: rgb)
        return effect.tintable ? [c, c] : [.cyan, .blue, .purple, .pink, .orange, .yellow, .green, .cyan]
    }
}
struct Aura: View {
    let light: Light
    var size: CGFloat = 24
    var body: some View {
        let shine = AngularGradient(colors: light.colors, center: .center)
        ZStack {
            Circle().stroke(shine, lineWidth: size * 0.15).blur(radius: size * 0.13).opacity(
                light.effect == .off ? 0 : 0.5)
            Circle().stroke(shine, lineWidth: size * 0.09)
            if light.effect != .off {
                Image(systemName: "fan.fill").font(.system(size: size * 0.65)).foregroundStyle(shine)
            } else {
                Image(systemName: "power").font(.system(size: size * 0.53)).foregroundStyle(.secondary)
            }
        }.frame(width: size, height: size).opacity(
            light.effect == .off ? 0.58 : 0.4 + Double(light.level) * 0.15)
    }
}
struct Panel: View {
    @State private var lib = Library.load()
    @State private var draft = Library.load().last ?? SceneData()
    @State private var focus: Zone? = nil
    @State private var online = false
    @State private var busy = false
    @State private var message = "正在检测灯控器…"
    @State private var failed = false
    @State private var naming = false
    @State private var name = ""
    @State private var deleteTheme: Theme?
    private let palette = [
        0xff453a, 0xff8a14, 0xffff00, 0x29ef86, 0x00d3fe, 0x416aff, 0xb55cff, 0xff509c, 0xffffff,
    ]
    private var selected: Light { draft.lights[focus?.rawValue ?? 0] }
    private var mixed: Bool { focus == nil && Set(draft.lights.map(\.effect)).count > 1 }
    private var same: Bool { draft.lights.allSatisfy { $0 == draft.lights.first } }
    private var title: String {
        if let z = focus { return z.title }
        return (lib.saved + Theme.builtins).first { $0.scene == draft }?.name ?? "自定义灯效"
    }
    private func binding<T>(_ path: WritableKeyPath<Light, T>) -> Binding<T> {
        Binding(
            get: { selected[keyPath: path] },
            set: { value in
                for z in Zone.allCases where focus == nil || focus == z {
                    draft.lights[z.rawValue][keyPath: path] = value
                }
            })
    }
    private var colorChoice: Binding<Color> {
        Binding(
            get: { Color(rgb: selected.rgb) },
            set: { value in
                guard let c = NSColor(value).usingColorSpace(.sRGB) else { return }
                let parts = [c.redComponent, c.greenComponent, c.blueComponent].map {
                    Int((min(1, max(0, $0)) * 255).rounded())
                }
                binding(\.rgb).wrappedValue = parts[0] * 65536 + parts[1] * 256 + parts[2]
            })
    }
    private func transfer(_ scene: SceneData? = nil) {
        guard !busy else { return }
        busy = true
        failed = false
        message = scene == nil ? "正在检测…" : "正在发送灯效…"
        Task {
            do {
                let count = try await Task.detached { try Controller.run(scene) }.value
                online = true
                if let scene {
                    lib.last = scene
                    lib.save()
                    message = "已发送 \(count) 条指令 · 所有分区"
                } else {
                    message = "已连接 · 点击应用后生效"
                }
            } catch {
                failed = true
                online = false
                message = error.localizedDescription
            }
            busy = false
        }
    }

    private func themeRow(_ item: Theme, custom: Bool) -> some View {
        let active = item.scene == draft && focus == nil
        return HStack(spacing: 2) {
            Button {
                draft = item.scene
                focus = nil
            } label: {
                HStack(spacing: 12) {
                    Aura(light: item.scene.lights[0], size: 19)
                    Text(item.name).lineLimit(1)
                    Spacer()
                    if active { Image(systemName: "checkmark").fontWeight(.bold).foregroundStyle(.cyan) }
                }.padding(.horizontal, 11).frame(height: 35).contentShape(Rectangle())
            }.buttonStyle(.plain)
            if custom {
                Button {
                    deleteTheme = item
                } label: {
                    Image(systemName: "trash").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain).padding(.trailing, 9).help("删除本地主题")
            }
        }.background(active ? Color.cyan.opacity(0.14) : Color.clear, in: RoundedRectangle(cornerRadius: 9))
    }
    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("LEGION").font(.custom("PingFangSC-Semibold", fixedSize: 23)).foregroundStyle(.white)
                Text("刃 7000K 超能版 · 机箱灯光").font(.caption).foregroundStyle(.secondary)
            }.padding(.leading, 9)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 3) {
                    Text("内置主题").font(.caption).foregroundStyle(.secondary).padding(.leading, 10).padding(
                        .bottom, 4)
                    ForEach(Theme.builtins) { themeRow($0, custom: false) }
                    Divider().padding(.vertical, 7)
                    Text("我的主题").font(.caption).foregroundStyle(.secondary).padding(.leading, 10).padding(
                        .bottom, 4)
                    if lib.saved.isEmpty {
                        Text("保存后可在这里切换").font(.caption).foregroundStyle(.tertiary).padding(.leading, 10)
                    }
                    ForEach(lib.saved) { themeRow($0, custom: true) }
                }
            }
            Button {
                name = ""
                naming = true
            } label: {
                Label("另存为主题", systemImage: "plus").frame(maxWidth: .infinity)
            }.controlSize(.large)
        }.padding(16).frame(width: 206).background(.white.opacity(0.035))
    }
    private var zones: some View {
        VStack(spacing: 14) {
            HStack {
                Text("分区编辑").fontWeight(.medium)
                Spacer()
                Button("全部区域") { focus = nil }.buttonStyle(.bordered).tint(focus == nil ? .cyan : .gray)
            }
            HStack(spacing: 8) {
                ForEach([Zone.front, .logo, .top, .rear, .cpu], id: \.self) { z in
                    Button {
                        focus = z
                    } label: {
                        VStack(spacing: 14) {
                            if z == .logo {
                                let l = draft.lights[z.rawValue]
                                Text("LEGION").font(.custom("PingFangSC-Semibold", fixedSize: 16))
                                    .foregroundStyle(
                                        LinearGradient(
                                            colors: l.colors, startPoint: .leading, endPoint: .trailing)
                                    )
                                    .shadow(color: l.colors[0].opacity(0.5), radius: 7).frame(height: 38)
                            } else if z == .front {
                                HStack(spacing: 4) {
                                    Aura(light: draft.lights[0], size: 28)
                                    Aura(light: draft.lights[0], size: 28)
                                }.frame(height: 38)
                            } else {
                                Aura(light: draft.lights[z.rawValue], size: 34).frame(height: 38)
                            }
                            Text(z.title).font(.system(size: 11)).lineLimit(1).minimumScaleFactor(0.85)
                        }.frame(maxWidth: .infinity).frame(height: 101)
                            .background(
                                .white.opacity(focus == z ? 0.10 : 0.045),
                                in: RoundedRectangle(cornerRadius: 12)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12).stroke(
                                    focus == z ? Color.cyan : Color.white.opacity(0.07))
                            )
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain).opacity(z == .front || z == .logo || focus == z ? 1 : 0.48)
                }
            }
            Text("顶部、后置和 CPU 灯位可选。显卡标志独立控制，暂不支持。").font(.caption).foregroundStyle(.secondary).frame(
                maxWidth: .infinity, alignment: .leading)
        }
    }
    private func steps(
        _ label: String, _ path: WritableKeyPath<Light, Int>, _ values: [String], enabled: Bool
    ) -> some View {
        HStack {
            Text(label).frame(width: 54, alignment: .leading)
            Picker(label, selection: binding(path)) {
                ForEach(1...4, id: \.self) { i in Text(values[i - 1]).tag(i) }
            }.labelsHidden().pickerStyle(.segmented)
        }.disabled(!enabled).opacity(enabled ? 1 : 0.42)
    }
    private var editor: some View {
        let mode = selected.effect
        let tint = mode.tintable && !mixed
        return VStack(alignment: .leading, spacing: 17) {
            HStack {
                Text("模式").frame(width: 54, alignment: .leading)
                Menu {
                    ForEach(Effect.allCases, id: \.self) { effect in
                        Button(effect.title) {
                            binding(\.effect).wrappedValue = effect
                            draft.sync = false
                        }
                    }
                } label: {
                    Text(mixed ? "多种模式" : mode.title).frame(width: 110)
                }
                Spacer()
                if !mixed && [.meteor, .stars].contains(mode) && focus == nil {
                    Toggle("分区轮播", isOn: $draft.sync).toggleStyle(.switch).controlSize(.small)
                } else if focus == nil && !same {
                    Text("全区编辑 · 参数以首区为准").font(.caption).foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 8) {
                Text("颜色").frame(width: 54, alignment: .leading)
                ForEach(palette, id: \.self) { rgb in
                    Button {
                        binding(\.rgb).wrappedValue = rgb
                    } label: {
                        Circle().fill(Color(rgb: rgb)).frame(width: 20, height: 20)
                            .overlay(
                                Circle().stroke(Color.white, lineWidth: 1.5).padding(-3).opacity(
                                    selected.rgb == rgb && tint ? 1 : 0))
                    }.buttonStyle(.plain).help(String(format: "#%06X", rgb))
                }
                ColorPicker("自选颜色", selection: colorChoice, supportsOpacity: false).labelsHidden()
                Spacer()
                Text(tint ? String(format: "#%06X", selected.rgb) : "自动").font(
                    .system(.caption, design: .monospaced)
                ).foregroundStyle(.secondary)
            }.disabled(!tint).opacity(tint ? 1 : 0.42)
            steps(
                "亮度", \.level, ["25%", "50%", "75%", "100%"],
                enabled: !mixed && mode != .off && mode != .breathe)
            steps("速度", \.speed, ["慢", "中", "快", "极速"], enabled: !mixed && mode.adjustable && !draft.sync)
        }
    }
    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            VStack(alignment: .leading, spacing: 19) {
                HStack {
                    Text(title).font(.system(size: 23, weight: .semibold)).lineLimit(1)
                    Spacer()
                    Circle().fill(online ? Color.mint : Color.orange).frame(width: 7, height: 7)
                    Text(online ? "C955 已连接" : "C955 未连接").font(.caption).foregroundStyle(.secondary)
                    Button {
                        transfer()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }.buttonStyle(.plain).help("重新检测灯控器")
                }
                zones
                Divider()
                editor
                Spacer(minLength: 0)
                Divider()
                HStack {
                    Text(failed || busy || (draft == lib.last) || lib.last == nil ? message : "预览中 · 尚未应用")
                        .font(.callout).foregroundStyle(failed ? Color.orange : Color.secondary).lineLimit(2)
                    Spacer()
                    if let last = lib.last, last != draft {
                        Button("撤销编辑") {
                            draft = last
                            focus = nil
                        }
                    }
                    Button {
                        transfer(draft)
                    } label: {
                        Text(busy ? "处理中…" : "应用灯效").frame(width: 80)
                    }.controlSize(.large).buttonStyle(.borderedProminent).tint(.cyan).disabled(!online)
                }
            }.padding(25)
        }.frame(width: 730, height: 562).background(Color(red: 0.075, green: 0.083, blue: 0.105))
            .preferredColorScheme(.dark).disabled(busy)
            .onAppear { transfer() }
            .alert("另存为本地主题", isPresented: $naming) {
                TextField("主题名称", text: $name)
                Button("取消", role: .cancel) {}
                Button("保存") {
                    lib.saved.insert(
                        Theme(String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(24)), draft),
                        at: 0)
                    lib.save()
                    focus = nil
                }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            } message: {
                Text("仅保存在这台 Mac 上，不写入灯控器闪存。")
            }
            .alert(
                "删除“\(deleteTheme?.name ?? "")”？",
                isPresented: Binding(get: { deleteTheme != nil }, set: { if !$0 { deleteTheme = nil } })
            ) {
                Button("取消", role: .cancel) {}
                Button("删除", role: .destructive) {
                    lib.saved.removeAll { $0.id == deleteTheme?.id }
                    lib.save()
                }
            }
    }
}
@main struct LightsApp: App {
    var body: some Scene {
        Window("刃 · 机箱灯光", id: "lights") { Panel() }
            .windowResizability(.contentSize)
            .commands { CommandGroup(replacing: .newItem) {} }
    }
}
