import SwiftUI

@main
struct WowTypeApp: App {
    var body: some Scene {
        WindowGroup {
            OnboardingView()
                .preferredColorScheme(.dark)
        }
    }
}

private enum Palette {
    static let ink = Color(red: 0.035, green: 0.065, blue: 0.105)
    static let deeper = Color(red: 0.02, green: 0.035, blue: 0.07)
    static let panel = Color.white.opacity(0.065)
    static let stroke = Color.white.opacity(0.09)
    static let mint = Color(red: 0.32, green: 0.88, blue: 0.77)
    static let blue = Color(red: 0.32, green: 0.60, blue: 1.0)
    static let amber = Color(red: 1.0, green: 0.76, blue: 0.40)
    static let soft = Color.white.opacity(0.68)
}

private struct Feature: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let detail: String
}

private let features = [
    Feature(icon: "book.closed.fill", title: "离线词库", detail: "雾凇拼音词库随键盘打包，断网也能打字。"),
    Feature(icon: "character.cursor.ibeam", title: "全拼 · 简拼", detail: "空格选词，数字直选，候选栏可横向滑动。"),
    Feature(icon: "wand.and.stars", title: "智能辅助", detail: "支持表情、计算、日期时间等快捷候选。"),
    Feature(icon: "lock.shield.fill", title: "本地优先", detail: "核心不联网；无需账号，不加载远程模型。"),
    Feature(icon: "keyboard.fill", title: "字母 / 数字 / 符号", detail: "专为触屏重排的 QWERTY 键盘与符号面板。"),
    Feature(icon: "globe", title: "随手切换", detail: "左下角地球键快速切回系统输入法。")
]

private struct OnboardingView: View {
    @State private var testText = ""

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Palette.ink, Palette.deeper],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    header
                    steps
                    tryIt
                    featureGrid
                    footer
                }
                .padding(.horizontal, 20)
                .padding(.top, 28)
                .padding(.bottom, 36)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .tint(Palette.mint)
    }

    private var header: some View {
        VStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 21, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Palette.mint, Palette.blue],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 76, height: 76)
                    .shadow(color: Palette.mint.opacity(0.28), radius: 22, y: 10)
                Image(systemName: "keyboard.fill")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundColor(Palette.ink)
            }
            .padding(.bottom, 4)

            Text("WowType")
                .font(.system(size: 38, weight: .heavy, design: .rounded))
                .foregroundColor(.white)

            Text("把中文输入，留在你的设备上。")
                .font(.system(size: 17, weight: .medium))
                .foregroundColor(Palette.soft)

            HStack(spacing: 8) {
                tag("iOS 16.6+")
                tag("Native Keyboard")
                tag("v0.7.18")
            }
        }
        .multilineTextAlignment(.center)
    }

    private func tag(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .foregroundColor(Palette.mint)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Palette.mint.opacity(0.10), in: Capsule())
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .foregroundColor(Palette.amber)
                Text("三步开始输入")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
            }
            .padding(.bottom, 16)

            step(number: "1", icon: "gearshape.fill", title: "添加键盘", detail: "设置 → 通用 → 键盘 → 键盘 → 添加新键盘 → 选择 WowType。")
            divider
            step(number: "2", icon: "checkmark.shield.fill", title: "启用键盘", detail: "点开 WowType 键盘。基础输入不需要联网；开启「允许完全访问」后可读取剪贴板历史。")
            divider
            step(number: "3", icon: "hand.tap.fill", title: "开始打字", detail: "在任意输入框长按地球键切换到 WowType，输入拼音，轻点候选词上屏。")
        }
        .padding(20)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Palette.stroke, lineWidth: 1)
        )
    }

    private var divider: some View {
        Rectangle()
            .fill(Palette.stroke)
            .frame(height: 1)
            .padding(.vertical, 15)
    }

    private func step(number: String, icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 13) {
            ZStack {
                Circle()
                    .fill(Palette.mint.opacity(0.13))
                    .frame(width: 36, height: 36)
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Palette.mint)
            }
            VStack(alignment: .leading, spacing: 5) {
                Text("\(number). \(title)")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                Text(detail)
                    .font(.system(size: 14))
                    .foregroundColor(Palette.soft)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var tryIt: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("试打区")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                Text("启用键盘后在此输入")
                    .font(.system(size: 12))
                    .foregroundColor(Palette.soft)
            }
            ZStack(alignment: .topLeading) {
                if testText.isEmpty {
                    Text("点这里，输入 nihao 或随意写点什么…")
                        .font(.system(size: 15))
                        .foregroundColor(Color.white.opacity(0.36))
                        .padding(.top, 9)
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                }
                TextEditor(text: $testText)
                    .font(.system(size: 16))
                    .foregroundColor(.white)
                    .frame(minHeight: 94, maxHeight: 130)
                    .scrollContentBackground(.hidden)
                    .background(Color.clear)
            }
            .padding(10)
            .background(Color.black.opacity(0.24), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Palette.stroke, lineWidth: 1)
            )
        }
        .padding(18)
        .background(Palette.panel, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Palette.stroke, lineWidth: 1)
        )
    }

    private var featureGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            ForEach(features) { feature in
                VStack(alignment: .leading, spacing: 9) {
                    Image(systemName: feature.icon)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(Palette.mint)
                    Text(feature.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                    Text(feature.detail)
                        .font(.system(size: 12.5))
                        .foregroundColor(Palette.soft)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, minHeight: 116, alignment: .topLeading)
                .padding(16)
                .background(Palette.panel, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Palette.stroke, lineWidth: 1)
                )
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 7) {
            Text("非官方 iOS 适配 · 基于 WowType 0.7.18")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Palette.soft)
            Text("未签名构建 · 安装前请使用你的证书签名")
                .font(.system(size: 11))
                .foregroundColor(Color.white.opacity(0.38))
        }
        .padding(.top, 4)
        .multilineTextAlignment(.center)
    }
}
