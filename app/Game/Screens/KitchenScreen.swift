import SwiftUI

/// One thing for Udo's kitchen. Stars buy it, putting it up pays coins.
struct KitchenThing: Identifiable, Equatable {
    /// Sprite name, also the "decor.<id>" string key.
    let id: String
    let stars: Int
    /// Where it stands in the room, as parts of the room: x of the centre, y of the bottom, height.
    let spot: (x: CGFloat, bottom: CGFloat, height: CGFloat)

    var name: String { L("decor.\(id)") }

    static func == (a: KitchenThing, b: KitchenThing) -> Bool { a.id == b.id && a.stars == b.stars }

    /// GAME-DESIGN 7 and the prototype: 12 things, 669 stars in all.
    static let standard: [KitchenThing] = [
        KitchenThing(id: "lantern", stars: 6, spot: (0.13, 0.245, 0.22)),
        KitchenThing(id: "stool", stars: 9, spot: (0.86, 0.985, 0.27)),
        KitchenThing(id: "soy", stars: 12, spot: (0.30, 0.665, 0.15)),
        KitchenThing(id: "radio", stars: 18, spot: (0.86, 0.395, 0.15)),
        KitchenThing(id: "oil", stars: 24, spot: (0.70, 0.665, 0.18)),
        KitchenThing(id: "herbs", stars: 30, spot: (0.93, 0.665, 0.17)),
        KitchenThing(id: "frog", stars: 40, spot: (0.665, 0.395, 0.14)),
        KitchenThing(id: "steamer", stars: 55, spot: (0.10, 0.665, 0.16)),
        KitchenThing(id: "coconut", stars: 75, spot: (0.16, 0.395, 0.14)),
        KitchenThing(id: "planet", stars: 100, spot: (0.86, 0.20, 0.15)),
        KitchenThing(id: "teapot", stars: 130, spot: (0.345, 0.395, 0.12)),
        KitchenThing(id: "candles", stars: 170, spot: (0.13, 0.985, 0.29))
    ]

    /// Coins for putting up thing number `index` (0-based): 40 + 10 x index.
    static func reward(forIndex index: Int) -> Int { 40 + 10 * index }
}

/// 17_kitchen: Udo's kitchen. A room with 12 places, dashed outlines for missing things,
/// a card with the next thing, its stars and its coin reward.
struct KitchenScreen: View {
    /// Stars not yet spent on the kitchen (all stars won minus the stars of the things put up).
    let starsToSpend: Int
    /// How many things are up already (they are put up in order).
    let placedCount: Int
    /// The place shown in the window (the player's current place, 1...6).
    let world: Int
    /// Udo's hat sprite, or nil / "none".
    var hat: String? = "hat_toque"
    var things: [KitchenThing] = KitchenThing.standard
    let onPutUp: () -> Void

    private var next: KitchenThing? { placedCount < things.count ? things[placedCount] : nil }

    var body: some View {
        ZStack {
            ScrPageBackground(world: 1)
            VStack(spacing: 0) {
                ScrPageHeader(title: L("kitchen.title")) {
                    ScrHudPill(icon: "star_won", value: starsToSpend, accessibilityName: L("kitchen.title"),
                               accessibilityText: scrL("kitchen.text", ["n": starsToSpend]))
                }
                VStack(spacing: 22) {
                    ScrKitchenRoom(placed: Array(things.prefix(placedCount)), missing: Array(things.dropFirst(placedCount)),
                                world: world, hat: hat)
                        .frame(maxWidth: .infinity, minHeight: 260, maxHeight: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .background(ScrCardBackground(radius: 28, edgeWidth: 0, lipHeight: 7))
                        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(.white, lineWidth: 4))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(L("kitchen.title"))
                        .accessibilityValue(scrL("kitchen.count", ["n": placedCount, "m": things.count]))
                    nextCard
                }
                .padding(.horizontal, 14)
                .padding(.top, 4)
                .padding(.bottom, 16)
            }
        }
        .dynamicTypeSize(...SlurpTypeCap.page)
    }

    @ViewBuilder
    private var nextCard: some View {
        if let next {
            let ready = starsToSpend >= next.stars
            HStack(spacing: 12) {
                Image(next.id)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 70, height: 72)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(next.name)
                        .font(SlurpFont.display(19))
                        .foregroundStyle(ScrColor.text)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                    ScrProgressBar(value: min(starsToSpend, next.stars), total: next.stars)
                    Text(ready ? scrL("kitchen.reward", ["n": KitchenThing.reward(forIndex: placedCount)])
                               : scrL(next.stars - starsToSpend == 1 ? "kitchen.need.one" : "kitchen.need", ["n": next.stars - starsToSpend]))
                        .font(SlurpFont.body(14.5))
                        .foregroundStyle(ScrColor.textSoft)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                ScrGlossyButton(title: L("kitchen.put"), color: ready ? .green : .grey, fontSize: 16, height: 48,
                                radius: 19, fillsWidth: false, action: onPutUp)
                    .fixedSize()
            }
            .accessibilityElement(children: .contain)
            .scrCard()
        } else {
            Text(L("kitchen.done"))
                .font(SlurpFont.display(19))
                .foregroundStyle(ScrColor.text)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .scrCard()
        }
    }
}

/// Orange-gold bar with "n / m" on it (".prog").
struct ScrProgressBar: View {
    let value: Int
    let total: Int

    var body: some View {
        GeometryReader { geo in
            let part = total > 0 ? CGFloat(value) / CGFloat(total) : 1
            ZStack(alignment: .leading) {
                Capsule().fill(ScrColor.hex(0xE4C79F))
                Capsule()
                    .fill(LinearGradient(colors: [ScrColor.hex(0xFFD45C), ScrColor.hex(0xF08C00)], startPoint: .top, endPoint: .bottom))
                    .frame(width: max(22, geo.size.width * min(1, part)))
                    .opacity(part > 0 ? 1 : 0)
                Text("\(value) / \(total)")
                    .font(SlurpFont.heavy(13.5))
                    .foregroundStyle(ScrColor.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 22)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(value) / \(total)")
    }
}

/// The painted room, ported from the prototype's drawKitchen(): wall, window with the current place,
/// shelf, tiles, counter, Udo with his hat and bowl, the things that are up, dashed outlines for the rest.
struct ScrKitchenRoom: View {
    let placed: [KitchenThing]
    let missing: [KitchenThing]
    let world: Int
    let hat: String?

    var body: some View {
        Canvas { ctx, size in
            draw(&ctx, size)
        }
    }

    private func c(_ hex: UInt32, _ alpha: Double = 1) -> Color { ScrColor.hex(hex, alpha) }

    private func rr(_ ctx: inout GraphicsContext, _ rect: CGRect, _ radius: CGFloat, _ color: Color) {
        ctx.fill(Path(roundedRect: rect, cornerRadius: max(0, min(radius, rect.width / 2, rect.height / 2))), with: .color(color))
    }

    private func glow(_ ctx: inout GraphicsContext, _ center: CGPoint, _ radius: CGFloat, _ hex: UInt32, _ alpha: Double) {
        let gradient = Gradient(stops: [
            .init(color: c(hex, alpha), location: 0),
            .init(color: c(hex, alpha * 0.45), location: 0.35),
            .init(color: c(hex, 0), location: 1)
        ])
        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        ctx.fill(Path(rect), with: .radialGradient(gradient, center: center, startRadius: 0, endRadius: radius))
    }

    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let w = size.width, h = size.height
        guard w > 20, h > 20 else { return }

        // Wall with soft stripes.
        ctx.fill(Path(CGRect(origin: .zero, size: size)),
                 with: .linearGradient(Gradient(colors: [c(0xF7A05A), c(0xE8784A), c(0xC9553F)]),
                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        for i in 0..<12 {
            let color = i % 2 == 1 ? c(0xFFDCA0, 0.12) : c(0x78141E, 0.05)
            ctx.fill(Path(CGRect(x: CGFloat(i) * w / 12, y: 0, width: w / 12, height: h * 0.66)), with: .color(color))
        }

        // Tiles behind the counter.
        let ty = h * 0.43, th = h * 0.235, s = th / 4
        let tileColors = [c(0xFFF3DC), c(0xFFE9C6), c(0xFFF8EA)]
        for j in 0..<4 {
            for i in -1...(Int(w / (s * 2)) + 1) {
                let x = CGFloat(i) * s * 2 + (j % 2 == 1 ? s : 0), y = ty + CGFloat(j) * s
                rr(&ctx, CGRect(x: x + 1, y: y + 1, width: s * 2 - 2, height: s - 2), 3, tileColors[((i * 3 + j * 5 + 9) % 3 + 3) % 3])
                ctx.fill(Path(CGRect(x: x + 4, y: y + 3, width: s * 1.2, height: 1.5)), with: .color(.white.opacity(0.7)))
            }
        }

        // Window with the current place.
        let wx = w * 0.34, wy = h * 0.045, ww = w * 0.32, wh = h * 0.205
        rr(&ctx, CGRect(x: wx - 8, y: wy - 6, width: ww + 16, height: wh + 16), 12, c(0x6B2F1C))
        rr(&ctx, CGRect(x: wx - 6, y: wy - 6, width: ww + 12, height: wh + 11), 11, c(0xA8582F))
        ctx.drawLayer { layer in
            let windowRect = CGRect(x: wx, y: wy, width: ww, height: wh)
            layer.clip(to: Path(roundedRect: windowRect, cornerRadius: 7))
            let room = layer.resolve(Image(ScrPlace.room(world)))
            let scale = max(ww / max(1, room.size.width), wh / max(1, room.size.height))
            let rw = room.size.width * scale, rh = room.size.height * scale
            layer.draw(room, in: CGRect(x: wx + (ww - rw) / 2, y: wy + (wh - rh) / 2, width: rw, height: rh))
        }
        ctx.fill(Path(CGRect(x: wx + ww / 2 - 2.5, y: wy, width: 5, height: wh)), with: .color(c(0xA8582F)))
        glow(&ctx, CGPoint(x: w * 0.5, y: h * 0.15), w * 0.5, 0xFFE6A0, 0.35)

        // Shelf.
        let sy = h * 0.395
        ctx.fill(Path(CGRect(x: w * 0.04, y: sy + 9, width: w * 0.92, height: 12)), with: .color(c(0x500A14, 0.28)))
        rr(&ctx, CGRect(x: w * 0.03, y: sy - 2, width: w * 0.94, height: 13), 5, c(0x7A3A1E))
        rr(&ctx, CGRect(x: w * 0.03, y: sy - 4, width: w * 0.94, height: 9), 4, c(0xC9773A))
        ctx.fill(Path(CGRect(x: w * 0.04, y: sy - 3, width: w * 0.92, height: 1.6)), with: .color(c(0xFFE6B4, 0.6)))

        // Counter with six doors, floor below.
        let cy = h * 0.665
        ctx.fill(Path(CGRect(x: 0, y: cy, width: w, height: h - cy)),
                 with: .linearGradient(Gradient(colors: [c(0x8A3A22), c(0x5A2018)]),
                                       startPoint: CGPoint(x: 0, y: cy), endPoint: CGPoint(x: 0, y: h)))
        for i in 0..<6 {
            let x = CGFloat(i) * w / 6 + 4, dw = w / 6 - 8
            rr(&ctx, CGRect(x: x, y: cy + 26, width: dw, height: h * 0.20), 9, c(0x4A1712))
            rr(&ctx, CGRect(x: x + 2, y: cy + 26, width: dw - 4, height: h * 0.20 - 4), 8, c(0xA84A2A))
            rr(&ctx, CGRect(x: x + 7, y: cy + 32, width: dw - 14, height: h * 0.20 - 17), 6, c(0x93402A))
        }
        ctx.fill(Path(CGRect(x: 0, y: h * 0.925, width: w, height: h * 0.075)),
                 with: .linearGradient(Gradient(colors: [c(0x4A2A4A), c(0x2F1836)]),
                                       startPoint: CGPoint(x: 0, y: h * 0.93), endPoint: CGPoint(x: 0, y: h)))

        let back = placed.filter { $0.spot.bottom < 0.5 }
        let mid = placed.filter { $0.spot.bottom > 0.5 && $0.spot.bottom < 0.7 }
        let front = placed.filter { $0.spot.bottom > 0.9 }
        for thing in back { put(&ctx, thing, w, h) }

        // Udo behind the counter.
        let uh = h * 0.33, ux = w * 0.5, ub = cy + uh * 0.12
        let udo = ctx.resolve(Image("udo_happy"))
        ctx.draw(udo, in: CGRect(x: ux - uh / 2, y: ub - uh, width: uh, height: uh))
        if let hat, hat != "none" {
            let hatImage = ctx.resolve(Image(hat))
            let ratio = hatImage.size.width > 0 ? hatImage.size.height / hatImage.size.width : 704.0 / 512.0
            ctx.draw(hatImage, in: CGRect(x: ux - uh / 2, y: ub - uh * ratio, width: uh, height: uh * ratio))
        }

        // Counter top.
        ctx.fill(Path(CGRect(x: 0, y: cy - 3, width: w, height: 4)), with: .color(c(0x280614, 0.35)))
        rr(&ctx, CGRect(x: -6, y: cy - 2, width: w + 12, height: 20), 4, c(0x6B2A18))
        rr(&ctx, CGRect(x: -6, y: cy - 5, width: w + 12, height: 16), 4, c(0xE09A52))
        ctx.fill(Path(CGRect(x: 0, y: cy - 4, width: w, height: 2)), with: .color(c(0xFFF0C8, 0.75)))

        for thing in mid { put(&ctx, thing, w, h) }
        let bowl = ctx.resolve(Image("bowl"))
        let bw = h * 0.20
        let bh = bowl.size.width > 0 ? bw * bowl.size.height / bowl.size.width : bw * 0.7
        ctx.draw(bowl, in: CGRect(x: ux - bw / 2, y: cy - bw * 0.30, width: bw, height: bh))
        for thing in front { put(&ctx, thing, w, h) }

        // Empty places: dashed outlines.
        for thing in missing {
            let image = ctx.resolve(Image(thing.id))
            let aspect = image.size.height > 0 ? image.size.width / image.size.height : 1
            let oh = thing.spot.height * h * 0.8
            let ow = min(oh, oh * aspect)
            let rect = CGRect(x: thing.spot.x * w - ow / 2, y: thing.spot.bottom * h - oh - 4, width: ow, height: oh)
            let path = Path(roundedRect: rect, cornerRadius: 12)
            ctx.fill(path, with: .color(c(0x460E1E, 0.26)))
            ctx.stroke(path, with: .color(c(0xFFFAEB, 0.85)), style: StrokeStyle(lineWidth: 2.2, dash: [5, 5]))
        }
    }

    private func put(_ ctx: inout GraphicsContext, _ thing: KitchenThing, _ w: CGFloat, _ h: CGFloat) {
        let image = ctx.resolve(Image(thing.id))
        let ih = thing.spot.height * h
        let iw = image.size.height > 0 ? ih * image.size.width / image.size.height : ih
        let x = thing.spot.x * w, bottom = thing.spot.bottom * h
        if thing.id == "lantern" || thing.id == "planet" {
            var line = Path()
            line.move(to: CGPoint(x: x, y: 0))
            line.addLine(to: CGPoint(x: x, y: bottom - ih + 4))
            ctx.stroke(line, with: .color(c(0x4A1712)), lineWidth: 2)
            glow(&ctx, CGPoint(x: x, y: bottom - ih / 2), ih * 1.1, thing.id == "lantern" ? 0xFF8A3A : 0xC08BFF, 0.6)
        } else {
            ctx.drawLayer { layer in
                layer.addFilter(.blur(radius: 4))
                let shadow = CGRect(x: x - iw * 0.52, y: bottom - 2 - 7, width: iw * 1.04, height: 14)
                layer.fill(Path(ellipseIn: shadow), with: .color(c(0x140410, 0.45)))
            }
        }
        ctx.draw(image, in: CGRect(x: x - iw / 2, y: bottom - ih, width: iw, height: ih))
    }
}

#Preview("Kitchen, 7 things up") {
    KitchenScreen(starsToSpend: 102, placedCount: 7, world: 2, hat: "hat_toque", onPutUp: {})
        .safeAreaInset(edge: .bottom, spacing: 0) { ScrPreviewTabBar() }
}

#Preview("Kitchen, needs stars") {
    KitchenScreen(starsToSpend: 3, placedCount: 1, world: 1, hat: "hat_boater", onPutUp: {})
        .safeAreaInset(edge: .bottom, spacing: 0) { ScrPreviewTabBar() }
}

#Preview("Kitchen, complete") {
    KitchenScreen(starsToSpend: 40, placedCount: 12, world: 6, hat: "hat_crown", onPutUp: {})
        .safeAreaInset(edge: .bottom, spacing: 0) { ScrPreviewTabBar() }
}
