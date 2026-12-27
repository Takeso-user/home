import ImageIO
import StrengthHudCore
import SwiftUI
import UIKit

// MARK: - Native Animated WebP Exercise View (ImageIO / CGImageSource, iOS 16+)

private final class AnimatedWebPCache {
    static let shared = AnimatedWebPCache()
    private let cache = NSCache<NSString, UIImage>()

    func image(for exerciseId: String) -> UIImage? {
        if let hit = cache.object(forKey: exerciseId as NSString) {
            return hit
        }
        guard !exerciseId.isEmpty,
              let url = Bundle.main.url(forResource: exerciseId, withExtension: "webp", subdirectory: "ExerciseMedia")
                ?? Bundle.main.url(forResource: exerciseId, withExtension: "webp"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil)
        else {
            return nil
        }

        let count = CGImageSourceGetCount(source)
        guard count > 0 else { return nil }

        var frames: [UIImage] = []
        var totalDuration: Double = 0
        for idx in 0..<count {
            guard let cgImg = CGImageSourceCreateImageAtIndex(source, idx, nil) else { continue }
            let dur = frameDuration(source: source, index: idx)
            totalDuration += dur
            // Quantize to ~100ms slots so varying durations (e.g. 650ms hold vs 240ms mid) stay accurate in UIImage.animatedImage
            let repeats = max(1, Int((dur / 0.12).rounded()))
            let ui = UIImage(cgImage: cgImg)
            for _ in 0..<repeats {
                frames.append(ui)
            }
        }
        guard !frames.isEmpty else { return nil }
        let animated = frames.count == 1
            ? frames[0]
            : (UIImage.animatedImage(with: frames, duration: max(0.4, totalDuration)) ?? frames[0])
        cache.setObject(animated, forKey: exerciseId as NSString)
        return animated
    }

    private func frameDuration(source: CGImageSource, index: Int) -> Double {
        guard let props = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any] else {
            return 0.35
        }
        if let webp = props[kCGImagePropertyWebPDictionary] as? [CFString: Any] {
            if let unclamped = webp[kCGImagePropertyWebPUnclampedDelayTime] as? Double, unclamped > 0.01 {
                return unclamped
            }
            if let delay = webp[kCGImagePropertyWebPDelayTime] as? Double, delay > 0.01 {
                return delay
            }
        }
        return 0.35
    }
}

struct AnimatedWebPUIView: UIViewRepresentable {
    let image: UIImage

    func makeUIView(context: Context) -> UIImageView {
        let iv = UIImageView(image: image)
        iv.contentMode = .scaleAspectFit
        iv.clipsToBounds = true
        iv.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        iv.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        return iv
    }

    func updateUIView(_ uiView: UIImageView, context: Context) {
        if uiView.image !== image {
            uiView.image = image
        }
    }
}

struct ExerciseThumbnailView: View {
    let exerciseId: String
    let fallbackGroup: String
    var size: CGFloat = 54

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(red: 0.08, green: 0.095, blue: 0.12))
            if let img = AnimatedWebPCache.shared.image(for: exerciseId) {
                AnimatedWebPUIView(image: img)
            } else {
                MuscleMapView(
                    profile: ExerciseMuscleDatabase.profile(for: exerciseId, fallbackGroup: fallbackGroup),
                    lang: "en",
                    showLabels: false
                )
                .padding(4)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
    }
}

// MARK: - Native SwiftUI Anatomical Vector Muscle Map (Front + Back, 19 zones)

private enum MuscleVectorPaths {
    static let silhouette = """
    M 0,14 C 10,14 14,22 14,32 C 14,41 9.5,47 7,49 L 8,56 C 14,58 22,60 28,63
    C 35,66 39,72 41,82 L 45,112 L 50,146 L 54,162 C 55,168 51,173 47,172 C 44,171 42,166 41,160
    L 35,134 L 30,104 L 26,95 C 25,112 22,128 21,142 C 22,152 24,160 25,172
    C 26,192 24,212 20,228 C 22,244 21,264 17,280 L 19,292 C 20,296 16,299 11,299 C 7,299 5,295 6,290
    L 8,278 C 6,260 5,244 6,228 C 4,210 2,190 2,174 L 0,170
    L -2,174 C -2,190 -4,210 -6,228 C -5,244 -6,260 -8,278 L -6,290 C -5,295 -7,299 -11,299 C -16,299 -20,296 -19,292
    L -17,280 C -21,264 -22,244 -20,228 C -24,212 -26,192 -25,172 C -24,160 -22,152 -21,142 C -22,128 -25,112 -26,95
    L -30,104 L -35,134 L -41,160 C -42,166 -44,171 -47,172 C -51,173 -55,168 -54,162
    L -50,146 L -45,112 L -41,82 C -39,72 -35,66 -28,63 C -22,60 -14,58 -8,56
    L -7,49 C -9.5,47 -14,41 -14,32 C -14,22 -10,14 0,14 Z
    """

    static let frontHalf: [(AnatomicalMuscle, [String])] = [
        (.trapsUpper, ["M 6,52 C 11,55 18,59 24,62 C 19,65 13,65 7,62 Z"]),
        (.chest, ["M 1.5,67 C 9,66 19,67 24,71 C 25,79 23,88 18,93 C 12,95 5,94 1.5,90 Z"]),
        (.deltsFront, ["M 24,65 C 30,66 34,71 35,79 C 33,85 28,87 25,84 C 24,77 24,70 24,65 Z"]),
        (.deltsSide, ["M 31,66 C 37,69 40,76 40,86 C 37,89 34,87 34,81 C 34,74 33,69 31,66 Z"]),
        (.biceps, ["M 28,88 C 33,87 37,91 38,101 C 38,110 35,118 32,120 C 29,117 28,108 28,98 Z"]),
        (.forearms, ["M 34,121 C 39,120 43,127 45,140 C 46,149 45,155 42,156 C 39,154 37,145 35,134 Z"]),
        (.abs, [
            "M 1.5,96 L 10.5,97 C 11,102 10.5,107 9.5,109 L 1.5,109 Z",
            "M 1.5,111.5 L 10,111.5 C 10.5,117 10,122 9,124.5 L 1.5,124.5 Z",
            "M 1.5,127 L 9.2,127 C 9.5,133 9,138 8,140.5 L 1.5,140.5 Z",
            "M 1.5,143 L 8,143 C 7.5,151 5.5,158 1.5,161 Z"
        ]),
        (.obliques, ["M 12,97 C 17,96 22,95 23,103 C 22,115 20,129 20,141 C 18,148 14,151 11,147 C 11,134 12,115 12,97 Z"]),
        (.abductors, ["M 21,152 C 24,158 25,169 24,180 C 21,179 19,172 19,163 Z"]),
        (.adductors, ["M 3,174 C 6,174 10,179 10,192 C 9,205 7,214 5,216 C 3.5,204 3,188 3,174 Z"]),
        (.quads, [
            "M 11,168 C 17,169 23,176 23,194 C 22,208 19,218 16,221 C 13,217 11,203 11,185 Z",
            "M 8,175 C 12,175 15,186 15,204 C 14,216 11,222 8,220 C 7,210 7,192 8,175 Z"
        ]),
        (.calves, [
            "M 16,236 C 20,242 20,256 17,269 C 15,264 15,250 16,236 Z",
            "M 8,238 C 11,241 11,254 9,264 C 7,258 7,246 8,238 Z"
        ])
    ]

    static let backHalf: [(AnatomicalMuscle, [String])] = [
        (.trapsUpper, ["M 1,49 C 8,51 17,57 25,62 C 21,67 13,70 1,68 Z"]),
        (.trapsMid, ["M 1.5,70 C 10,70 18,72 20,78 C 18,88 12,98 1.5,104 Z"]),
        (.deltsRear, ["M 23,66 C 30,66 36,71 37,81 C 34,86 28,87 24,82 C 23,76 23,70 23,66 Z"]),
        (.deltsSide, ["M 33,68 C 38,71 41,78 40,86 C 37,87 35,84 35,78 Z"]),
        (.lats, ["M 19,82 C 24,84 26,92 25,104 C 23,116 20,127 16,133 C 11,126 10,115 11,105 C 14,98 17,90 19,82 Z"]),
        (.lowerBack, ["M 1.5,108 C 7,108 11,115 12,128 C 12,139 9,147 1.5,148 Z"]),
        (.triceps, ["M 28,87 C 34,86 39,92 40,104 C 40,113 37,120 33,121 C 30,115 28,104 28,87 Z"]),
        (.forearms, ["M 35,122 C 40,121 44,129 46,142 C 47,151 45,156 42,157 C 39,153 37,143 35,132 Z"]),
        (.glutes, ["M 1.5,150 C 11,149 20,154 22,164 C 23,174 19,183 11,184 C 5,184 1.5,179 1.5,171 Z"]),
        (.abductors, ["M 19,153 C 23,157 25,166 24,175 C 21,173 20,164 19,153 Z"]),
        (.hamstrings, ["M 5,186 C 12,186 20,185 21,196 C 20,211 17,223 13,227 C 8,225 5,213 5,198 Z"]),
        (.calves, ["M 8,234 C 14,233 20,240 19,254 C 18,263 14,268 11,267 C 8,262 7,248 8,234 Z"])
    ]

    static func parseSVGPath(_ d: String, mirrorX: Bool = false) -> Path {
        var path = Path()
        let tokens = d.replacingOccurrences(of: ",", with: " ")
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
        var i = 0
        var cmd = ""
        func nextVal() -> CGFloat {
            defer { i += 1 }
            return CGFloat(Double(tokens[i]) ?? 0)
        }
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: mirrorX ? -x : x, y: y)
        }
        while i < tokens.count {
            let t = tokens[i]
            if t == "M" || t == "L" || t == "C" || t == "Q" || t == "Z" {
                cmd = t
                i += 1
                if cmd == "Z" { path.closeSubpath() }
                continue
            }
            switch cmd {
            case "M":
                let x = nextVal(), y = nextVal()
                path.move(to: pt(x, y))
                cmd = "L"
            case "L":
                let x = nextVal(), y = nextVal()
                path.addLine(to: pt(x, y))
            case "Q":
                let cx = nextVal(), cy = nextVal(), x = nextVal(), y = nextVal()
                path.addQuadCurve(to: pt(x, y), control: pt(cx, cy))
            case "C":
                let c1x = nextVal(), c1y = nextVal(), c2x = nextVal(), c2y = nextVal(), x = nextVal(), y = nextVal()
                path.addCurve(to: pt(x, y), control1: pt(c1x, c1y), control2: pt(c2x, c2y))
            default:
                i += 1
            }
        }
        return path
    }
}

struct MuscleMapView: View {
    let profile: ExerciseMuscleProfile
    let lang: String
    var showLabels: Bool = true

    private var frontLabel: String {
        switch lang {
        case "ru": return "СПЕРЕДИ"
        case "pl": return "PRZÓD"
        case "de": return "VORNE"
        case "es": return "FRENTE"
        case "fr": return "FACE"
        default: return "FRONT"
        }
    }

    private var backLabel: String {
        switch lang {
        case "ru": return "СЗАДИ"
        case "pl": return "TYŁ"
        case "de": return "HINTEN"
        case "es": return "ESPALDA"
        case "fr": return "DOS"
        default: return "BACK"
        }
    }

    var body: some View {
        let primarySet = Set(profile.primary)
        let secondarySet = Set(profile.secondary)

        Canvas { ctx, size in
            let vbW: CGFloat = 320
            let vbH: CGFloat = showLabels ? 330 : 308
            let scale = min(size.width / vbW, size.height / vbH)
            let offX = (size.width - vbW * scale) / 2
            let offY = (size.height - vbH * scale) / 2

            let baseFill = Color(red: 0.14, green: 0.18, blue: 0.24)
            let baseStroke = Color(red: 0.24, green: 0.30, blue: 0.39)
            let inactiveFill = Color(red: 0.15, green: 0.18, blue: 0.23)
            let inactiveStroke = Color(red: 0.20, green: 0.25, blue: 0.32)
            let primaryFill = Color(red: 1.0, green: 0.27, blue: 0.33)
            let secondaryFill = Color(red: 1.0, green: 0.67, blue: 0.0)

            func drawFigure(centerX: CGFloat, muscles: [(AnatomicalMuscle, [String])]) {
                let transform = CGAffineTransform(translationX: offX + centerX * scale, y: offY + 4 * scale)
                    .scaledBy(x: scale, y: scale)
                let bodyPath = MuscleVectorPaths.parseSVGPath(MuscleVectorPaths.silhouette).applying(transform)
                ctx.fill(bodyPath, with: .color(baseFill))
                ctx.stroke(bodyPath, with: .color(baseStroke), lineWidth: max(0.8, 1.3 * scale))

                for mirror in [false, true] {
                    for (muscle, dList) in muscles {
                        let isPrimary = primarySet.contains(muscle)
                        let isSecondary = secondarySet.contains(muscle)
                        let fill = isPrimary ? primaryFill : (isSecondary ? secondaryFill : inactiveFill)
                        let stroke = isPrimary ? primaryFill.opacity(0.9) : (isSecondary ? secondaryFill.opacity(0.9) : inactiveStroke)
                        for d in dList {
                            let p = MuscleVectorPaths.parseSVGPath(d, mirrorX: mirror).applying(transform)
                            ctx.fill(p, with: .color(fill))
                            ctx.stroke(p, with: .color(stroke), lineWidth: max(0.5, (isPrimary ? 1.0 : 0.7) * scale))
                        }
                    }
                }
            }

            drawFigure(centerX: 82, muscles: MuscleVectorPaths.frontHalf)
            drawFigure(centerX: 238, muscles: MuscleVectorPaths.backHalf)

            if showLabels {
                let lblFont = Font.system(size: max(8, 10 * scale), weight: .bold)
                let lblColor = Color(red: 0.45, green: 0.52, blue: 0.61)
                ctx.draw(Text(frontLabel).font(lblFont).foregroundColor(lblColor), at: CGPoint(x: offX + 82 * scale, y: offY + 318 * scale))
                ctx.draw(Text(backLabel).font(lblFont).foregroundColor(lblColor), at: CGPoint(x: offX + 238 * scale, y: offY + 318 * scale))
            }
        }
        .aspectRatio(showLabels ? 320.0 / 330.0 : 320.0 / 308.0, contentMode: .fit)
    }
}

// MARK: - Full Exercise Visual Preview Sheet

struct ExercisePreviewSheet: View {
    let exerciseId: String
    let title: String
    let groupLabel: String
    let lang: String
    var onAdd: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let profile = ExerciseMuscleDatabase.profile(for: exerciseId, fallbackGroup: groupLabel)
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let animImg = AnimatedWebPCache.shared.image(for: exerciseId) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(lang == "ru" ? "ТЕХНИКА ВЫПОЛНЕНИЯ" : (lang == "pl" ? "ANIMACJA TECHNIKI" : "EXERCISE ANIMATION"))
                                .font(.caption2.bold())
                                .foregroundColor(.secondary)
                            AnimatedWebPUIView(image: animImg)
                                .frame(maxWidth: .infinity)
                                .aspectRatio(1, contentMode: .fit)
                                .background(Color(red: 0.08, green: 0.095, blue: 0.12))
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                                )
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text(lang == "ru" ? "ЦЕЛЕВЫЕ МЫШЦЫ" : (lang == "pl" ? "DOCELOWE MIĘŚNIE" : "TARGET MUSCLES"))
                            .font(.caption2.bold())
                            .foregroundColor(.secondary)

                        MuscleMapView(profile: profile, lang: lang, showLabels: true)
                            .frame(maxWidth: .infinity, maxHeight: 260)
                            .padding(12)
                            .background(Color(red: 0.08, green: 0.095, blue: 0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
                            )

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 8)], alignment: .leading, spacing: 8) {
                            ForEach(profile.primary) { m in
                                Text(m.localizedName(lang: lang))
                                    .font(.caption.bold())
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Color.red.opacity(0.2))
                                    .foregroundColor(Color(red: 1.0, green: 0.48, blue: 0.53))
                                    .clipShape(Capsule())
                            }
                            ForEach(profile.secondary) { m in
                                Text(m.localizedName(lang: lang))
                                    .font(.caption.bold())
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Color.orange.opacity(0.18))
                                    .foregroundColor(Color(red: 1.0, green: 0.77, blue: 0.30))
                                    .clipShape(Capsule())
                            }
                        }
                    }

                    if let onAdd {
                        Button {
                            onAdd()
                            dismiss()
                        } label: {
                            Label(LocalizedStringKey("editor.add_exercise"), systemImage: "plus.circle.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.green)
                    }
                }
                .padding()
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(LocalizedStringKey("editor.done")) { dismiss() }
                }
            }
        }
    }
}
