import SwiftUI

// MARK: - Container

struct PanelView: View {
    @ObservedObject var game: Game

    var body: some View {
        VStack(spacing: 0) {
            TabBar(game: game)
                .padding(.horizontal, 8)
            Divider_()
            switch game.tab {
            case .shop: ShopPanel(game: game)
            case .chips: ChipsPanel(game: game)
            case .gems: GemsPanel(game: game)
            case .tasks: TasksPanel(game: game)
            case .info: InfoPanel(game: game)
            }
        }
    }
}

struct Divider_: View {
    var opacity: Double = 0.12
    var body: some View {
        Rectangle().fill(Color.white.opacity(opacity)).frame(height: 1)
    }
}

struct TabBar: View {
    @ObservedObject var game: Game

    var body: some View {
        HStack(spacing: 0) {
            ForEach(PanelTab.allCases, id: \.self) { t in
                Button {
                    game.tab = t
                } label: {
                    VStack(spacing: 5) {
                        Text(t.label)
                            .font(.mono(11, .bold))
                            .tracking(0.5)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .foregroundColor(game.tab == t ? .white : .white.opacity(0.35))
                        Circle()
                            .fill(dotColor(t))
                            .frame(width: 4, height: 4)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func dotColor(_ t: PanelTab) -> Color {
        if badge(t) { return .nRed }
        return game.tab == t ? .white : .clear
    }

    private func badge(_ t: PanelTab) -> Bool {
        switch t {
        case .chips: return game.pendingChips > 0 || game.anyShopAffordable
        case .gems: return game.anyGemAffordable
        case .shop: return game.order != nil && game.tab != .shop
        default: return false
        }
    }
}

struct SectionTitle: View {
    let text: String
    var color: Color = .white.opacity(0.45)
    var body: some View {
        Text(text)
            .font(.mono(11, .medium))
            .tracking(1.5)
            .foregroundColor(color)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 22)
            .padding(.top, 18)
            .padding(.bottom, 6)
    }
}

struct PillButton: View {
    let enabled: Bool
    var red: Bool = false
    let action: () -> Void
    let content: AnyView

    var body: some View {
        Button(action: action) {
            content
                .frame(minWidth: 88, minHeight: 42)
                .background(enabled ? (red ? Color.nRed : Color.white) : Color.clear)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(enabled ? 0 : 0.2), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

struct DotToggle: View {
    let on: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: on ? .trailing : .leading) {
                Capsule()
                    .stroke(Color.white.opacity(0.3), lineWidth: 1)
                Circle()
                    .fill(on ? Color.nRed : Color.white.opacity(0.4))
                    .frame(width: 16, height: 16)
                    .padding(4)
            }
            .frame(width: 46, height: 26)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct MaxLabel: View {
    var body: some View {
        Text("满级")
            .font(.mono(11, .bold))
            .foregroundColor(.white.opacity(0.3))
            .frame(minWidth: 88, minHeight: 42)
    }
}

// MARK: - ЦЕХ

struct ShopPanel: View {
    @ObservedObject var game: Game
    @State private var demolishSlot: Int? = nil

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("产线 \(game.cur + 1)")
                    .font(.mono(11, .medium))
                    .tracking(1.5)
                    .foregroundColor(.white.opacity(0.45))
                Text("\(fmt(game.lineIncome(game.cur) * game.globalMult))/秒")
                    .font(.mono(11))
                    .foregroundColor(.white.opacity(0.3))
                Spacer()
                HStack(spacing: 0) {
                    ForEach(BuyMode.allCases, id: \.self) { m in
                        Button {
                            game.buyMode = m
                        } label: {
                            Text(m.label)
                                .font(.mono(11, .bold))
                                .foregroundColor(game.buyMode == m ? .black : .white.opacity(0.6))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 5)
                                .background(game.buyMode == m ? Color.white : Color.clear)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .overlay(Capsule().stroke(Color.white.opacity(0.25), lineWidth: 1))
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 8)

            Divider_(opacity: 0.08)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    if let o = game.order {
                        OrderCard(order: o, timeLeft: max(0, o.deadline - game.now))
                        Divider_(opacity: 0.08).padding(.horizontal, 22)
                    }
                    ForEach(game.rows) { row in
                        if case .station(let i) = row.kind {
                            stationRow(row, i)
                        } else {
                            UpgradeRowView(row: row) { game.buy(row.kind) }
                        }
                        Divider_(opacity: 0.08).padding(.horizontal, 22)
                    }
                    laneRow
                    if let c = game.nextLineCost {
                        NewLineRow(index: game.d.lines.count, cost: c, canBuy: game.d.money >= c) {
                            game.unlockLine()
                        }
                    }
                    Text("长按站点可拆除，并改建成其他类型。")
                        .font(.mono(10))
                        .foregroundColor(.white.opacity(0.25))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 22)
                        .padding(.top, 8)
                }
                .padding(.bottom, 30)
            }
        }
        .alert("拆除站点？", isPresented: Binding(get: { demolishSlot != nil }, set: { if !$0 { demolishSlot = nil } })) {
            Button("取消", role: .cancel) { demolishSlot = nil }
            Button("拆除", role: .destructive) {
                if let i = demolishSlot { game.demolish(i) }
                demolishSlot = nil
            }
        } message: {
            Text("站点等级将清零，已花费的钱不会返还。之后可以重新建造其他类型。")
        }
    }

    @ViewBuilder
    private func stationRow(_ row: RowModel, _ i: Int) -> some View {
        VStack(spacing: 0) {
            UpgradeRowView(row: row) { game.buy(row.kind) }
            if !row.built {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(StationType.allCases, id: \.self) { t in
                            Button {
                                game.setStationType(i, t)
                            } label: {
                                Text(t.chip)
                                    .font(.mono(11, .bold))
                                    .foregroundColor(row.stationType == t ? .black : .white.opacity(0.7))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(row.stationType == t ? Color.white : Color.clear)
                                    .clipShape(Capsule())
                                    .overlay(Capsule().stroke(Color.white.opacity(row.stationType == t ? 0 : 0.25), lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 22)
                }
                .padding(.bottom, 10)
            }
        }
        .contentShape(Rectangle())
        .onLongPressGesture(minimumDuration: 0.6) {
            if row.built { demolishSlot = i }
        }
    }

    @ViewBuilder
    private var laneRow: some View {
        let k = game.cur
        let lanes = game.d.lines[k].lanes
        if lanes < 3 {
            let locked = game.laneLocked
            let c = game.laneCost(k) ?? .infinity
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(lanes == 1 ? "第二条传送带" : "第三条传送带")
                        .font(.mono(13, .semibold))
                        .foregroundColor(.white)
                    Text(locked ? "需要宝石升级「第三条传送带」" : "并行传送带 · 流量 ×\(lanes + 1)/\(lanes)")
                        .font(.mono(11))
                        .foregroundColor(locked ? .nRed : .white.opacity(0.5))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: 8)
                if locked {
                    Button {
                        game.tab = .gems
                    } label: {
                        Text("宝石")
                            .font(.mono(11, .bold))
                            .foregroundColor(.white.opacity(0.6))
                            .frame(minWidth: 88, minHeight: 42)
                            .overlay(Capsule().stroke(Color.white.opacity(0.25), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                } else {
                    PillButton(enabled: game.d.money >= c, action: { game.buyLane() }, content: AnyView(
                        DotText(fmt(c), dot: 2, color: game.d.money >= c ? .black : .white.opacity(0.35))
                    ))
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            Divider_(opacity: 0.08).padding(.horizontal, 22)
        }
    }
}

struct OrderCard: View {
    let order: Order
    let timeLeft: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("订单")
                    .font(.mono(11, .bold))
                    .tracking(1.5)
                    .foregroundColor(.nRed)
                Spacer()
                Text("\(Int(ceil(timeLeft))) 秒")
                    .font(.mono(11, .bold))
                    .foregroundColor(timeLeft < 10 ? .nRed : .white.opacity(0.6))
            }
            Text(order.title)
                .font(.mono(13, .semibold))
                .foregroundColor(.white)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.1))
                    Capsule().fill(Color.nRed)
                        .frame(width: max(3, g.size.width * CGFloat(min(1, order.progress / max(order.target, 1e-9)))))
                }
            }
            .frame(height: 4)
            Text("奖励：\(fmt(order.reward)) · 每第 5 个订单 +1 宝石")
                .font(.mono(10))
                .foregroundColor(.white.opacity(0.45))
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
    }
}

struct UpgradeRowView: View {
    let row: RowModel
    let action: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(row.title)
                        .font(.mono(13, .semibold))
                        .foregroundColor(.white)
                    if let t = row.stationType {
                        Text(t.title)
                            .font(.mono(10, .bold))
                            .foregroundColor(row.built ? .nRed : .white.opacity(0.4))
                    }
                    if row.built {
                        Text(row.level)
                            .font(.mono(11))
                            .foregroundColor(.white.opacity(0.4))
                    }
                }
                Text(row.detail)
                    .font(.mono(11))
                    .foregroundColor(row.warn ? .nRed : .white.opacity(0.5))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 8)
            if row.maxed {
                MaxLabel()
            } else {
                PillButton(enabled: row.canBuy, action: action, content: AnyView(
                    VStack(spacing: 3) {
                        DotText(fmt(row.cost), dot: 2, color: row.canBuy ? .black : .white.opacity(0.35))
                        if row.n > 1 {
                            Text("+\(row.n)")
                                .font(.mono(9, .bold))
                                .foregroundColor(row.canBuy ? .black.opacity(0.55) : .white.opacity(0.3))
                        }
                    }
                ))
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 11)
    }
}

struct NewLineRow: View {
    let index: Int
    let cost: Double
    let canBuy: Bool
    let action: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("新产线 \(index + 1)")
                    .font(.mono(13, .semibold))
                    .foregroundColor(.nRed)
                Text("点位价值 ×\(fmt(Game.lineValueMult(index))) · 并行运行 · +1 宝石")
                    .font(.mono(11))
                    .foregroundColor(.white.opacity(0.5))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 8)
            PillButton(enabled: canBuy, red: true, action: action, content: AnyView(
                DotText(fmt(cost), dot: 2, color: canBuy ? .onAccent : .white.opacity(0.35))
            ))
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
    }
}

// MARK: - ЧИПЫ

struct ChipsPanel: View {
    @ObservedObject var game: Game
    @State private var confirmReset = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                prestige
                Divider_(opacity: 0.08).padding(.horizontal, 22)

                if game.shopLevel(.autoShop) > 0 || game.shopLevel(.autoStations) > 0 {
                    SectionTitle(text: "自动化")
                    if game.shopLevel(.autoShop) > 0 {
                        ToggleRow(title: "传送带、流量、价值", on: game.d.autoShopOn) {
                            game.setAuto(shop: !game.d.autoShopOn)
                        }
                    }
                    if game.shopLevel(.autoStations) > 0 {
                        ToggleRow(title: "站点", on: game.d.autoStationsOn) {
                            game.setAuto(stations: !game.d.autoStationsOn)
                        }
                    }
                    Text("每次购买最多花费当前金钱的一半")
                        .font(.mono(10))
                        .foregroundColor(.white.opacity(0.3))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 22)
                        .padding(.bottom, 6)
                }

                SectionTitle(text: "芯片商店 · 可用 \(game.freeChips)")
                ForEach(ShopItem.allCases, id: \.self) { s in
                    shopRow(s)
                    Divider_(opacity: 0.08).padding(.horizontal, 22)
                }
            }
            .padding(.bottom, 30)
        }
        .alert("重启工厂？", isPresented: $confirmReset) {
            Button("取消", role: .cancel) {}
            Button("重启", role: .destructive) { game.prestige() }
        } message: {
            Text("金钱、产线和升级都会清零。你将获得 \(game.pendingChips) 枚芯片和 2 颗宝石。任务、宝石和商店会保留。")
        }
    }

    private var prestige: some View {
        let pending = game.pendingChips
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("重启")
                    .font(.mono(13, .semibold))
                    .foregroundColor(.nRed)
                Spacer()
                Text("总计：\(game.d.chips) · ×\(fmtMult(game.chipBonus))")
                    .font(.mono(11))
                    .foregroundColor(.white.opacity(0.5))
            }
            Text("重启工厂以获得芯片。本局赚得越多，芯片越多：1B 给 1 枚，1T 给 16 枚，1AA 给 49 枚。每枚芯片永久提供 +10% 收入，即使花掉也仍然有效。每次重启还会额外获得 2 颗宝石。升级全部满级后，多余芯片可在商店底部兑换成宝石（兑换次数与价格会在重启后重置）。")
                .font(.mono(11))
                .foregroundColor(.white.opacity(0.5))
                .fixedSize(horizontal: false, vertical: true)
            Text(pending > 0 ? "可领取芯片：\(pending)" : "下一个芯片：\(fmt(game.nextChipIn)) 后")
                .font(.mono(11))
                .foregroundColor(.white.opacity(0.75))
            Button {
                confirmReset = true
            } label: {
                Text(pending > 0 ? "重启  +\(pending)" : "还太早")
                    .font(.mono(12, .bold))
                    .foregroundColor(pending > 0 ? .onAccent : .white.opacity(0.3))
                    .frame(maxWidth: .infinity, minHeight: 42)
                    .background(pending > 0 ? Color.nRed : Color.clear)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(pending > 0 ? 0 : 0.2), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(pending == 0)
            .padding(.top, 4)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 16)
    }

    private func shopRow(_ s: ShopItem) -> some View {
        let l = game.shopLevel(s)
        let maxed = game.shopMaxed(s)
        let can = game.canBuyShop(s)
        let level = s.maxLevel > 0 ? "\(l)/\(s.maxLevel)" : (l > 0 ? "已换 \(l) 次" : "无限")
        return ShopRow(title: s.title, level: level, detail: s.detail(level: l), maxed: maxed,
                       can: can, cost: game.shopCost(s), unit: "芯片") { game.buyShop(s) }
    }
}

struct ToggleRow: View {
    let title: String
    let on: Bool
    let action: () -> Void

    var body: some View {
        HStack {
            Text(title)
                .font(.mono(12))
                .foregroundColor(.white)
            Spacer()
            DotToggle(on: on, action: action)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 8)
    }
}

struct ShopRow: View {
    let title: String
    let level: String
    let detail: String
    let maxed: Bool
    let can: Bool
    let cost: Int
    let unit: String
    let action: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.mono(13, .semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(level)
                        .font(.mono(11))
                        .foregroundColor(.white.opacity(0.4))
                }
                Text(detail)
                    .font(.mono(11))
                    .foregroundColor(.white.opacity(0.5))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: 8)
            if maxed {
                MaxLabel()
            } else {
                PillButton(enabled: can, red: true, action: action, content: AnyView(
                    VStack(spacing: 2) {
                        DotText("\(cost)", dot: 2, color: can ? .onAccent : .white.opacity(0.35))
                        Text(unit)
                            .font(.mono(9, .bold))
                            .foregroundColor(can ? Color.onAccent.opacity(0.7) : .white.opacity(0.3))
                    }
                ))
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 11)
    }
}

// MARK: - ГЕМЫ

struct GemsPanel: View {
    @ObservedObject var game: Game

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        GemCount(count: game.d.gems, dot: 4)
                        Spacer()
                        Text("累计获得：\(game.d.gemsTotal)")
                            .font(.mono(11))
                            .foregroundColor(.white.opacity(0.45))
                    }
                    Text("宝石无法购买，只能赚取。游戏完全免费。")
                        .font(.mono(11, .semibold))
                        .foregroundColor(.white.opacity(0.75))
                        .fixedSize(horizontal: false, vertical: true)
                    Text("""
                    · 传送带上的稀有菱形：及时点击
                    · 每项任务：+1
                    · 重启：+2 · 新产线：+1
                    · 每第 5 个订单：+1
                    · 每日奖励：+1，第 7 天 +3
                    """)
                        .font(.mono(11))
                        .foregroundColor(.white.opacity(0.5))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 16)
                Divider_(opacity: 0.08).padding(.horizontal, 22)

                if game.gemLevel(.autoTurbo) > 0 {
                    ToggleRow(title: "自动涡轮", on: game.d.autoTurboOn) {
                        game.setAuto(turbo: !game.d.autoTurboOn)
                    }
                    Divider_(opacity: 0.08).padding(.horizontal, 22)
                }

                SectionTitle(text: "宝石商店")
                ForEach(GemItem.allCases, id: \.self) { g in
                    let l = game.gemLevel(g)
                    ShopRow(title: g.title,
                            level: g.maxLevel == 0 ? "∞" : "\(l)/\(g.maxLevel)",
                            detail: g.detail(level: l),
                            maxed: game.gemMaxed(g),
                            can: game.canBuyGem(g),
                            cost: game.gemCost(g),
                            unit: "宝石") { game.buyGem(g) }
                    Divider_(opacity: 0.08).padding(.horizontal, 22)
                }

                SectionTitle(text: "主题 · \(themeCost) 宝石")
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(themes.indices, id: \.self) { i in
                        themeTile(i)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 8)
            }
            .padding(.bottom, 30)
        }
    }

    private func themeTile(_ i: Int) -> some View {
        let owned = game.d.themesOwned.contains(i)
        let active = game.d.theme == i
        let can = owned || game.d.gems >= themeCost
        return Button {
            game.themeAction(i)
        } label: {
            HStack(spacing: 10) {
                Circle()
                    .fill(themes[i].color)
                    .frame(width: 14, height: 14)
                VStack(alignment: .leading, spacing: 2) {
                    Text(themes[i].name)
                        .font(.mono(11, .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(active ? "使用中" : owned ? "启用" : "\(themeCost) 宝石")
                        .font(.mono(10))
                        .foregroundColor(active ? themes[i].color : .white.opacity(can ? 0.5 : 0.25))
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .overlay(RoundedRectangle(cornerRadius: 12)
                .stroke(active ? themes[i].color : Color.white.opacity(0.15), lineWidth: active ? 1.5 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!can)
    }
}

// MARK: - ЗАДАЧИ

struct TasksPanel: View {
    @ObservedObject var game: Game

    var body: some View {
        let done = game.d.achieved.count
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    DotText("\(done)/\(achievements.count)", dot: 3)
                    Spacer()
                    Text("每项：收入 +5% 和 +1 宝石 · 当前 ×\(fmtMult(game.achBonus))")
                        .font(.mono(10))
                        .foregroundColor(.white.opacity(0.45))
                        .multilineTextAlignment(.trailing)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 16)
                Divider_(opacity: 0.08).padding(.horizontal, 22)

                ForEach(sortedAchievements) { a in
                    achRow(a)
                    Divider_(opacity: 0.06).padding(.horizontal, 22)
                }
            }
            .padding(.bottom, 30)
        }
    }

    private var sortedAchievements: [Ach] {
        let open = achievements.filter { !game.isDone($0) }
        let closed = achievements.filter { game.isDone($0) }
        return open + closed
    }

    private func achRow(_ a: Ach) -> some View {
        let done = game.isDone(a)
        let v = game.achValue(a.kind)
        let p = done ? 1 : min(1, max(0, progress(v, a)))
        return HStack(spacing: 14) {
            ZStack {
                Circle().stroke(Color.white.opacity(done ? 0 : 0.3), lineWidth: 1)
                if done { Circle().fill(Color.nRed) }
            }
            .frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 6) {
                Text(a.title)
                    .font(.mono(12, done ? .regular : .semibold))
                    .foregroundColor(done ? .white.opacity(0.4) : .white)
                if !done {
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.1))
                            Capsule().fill(Color.white.opacity(0.8)).frame(width: max(2, g.size.width * CGFloat(p)))
                        }
                    }
                    .frame(height: 3)
                }
            }
            Spacer(minLength: 8)
            Text(done ? "完成" : "\(fmt(v)) / \(fmt(a.target))")
                .font(.mono(10))
                .foregroundColor(.white.opacity(done ? 0.3 : 0.5))
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 11)
    }

    /// Money-like goals grow exponentially, so their bar uses a log scale.
    private func progress(_ v: Double, _ a: Ach) -> Double {
        switch a.kind {
        case .lifetime, .income:
            guard v > 1 else { return 0 }
            return log10(v) / log10(a.target)
        default:
            return v / a.target
        }
    }
}

// MARK: - ИНФО

struct InfoPanel: View {
    @ObservedObject var game: Game
    @State private var confirmWipe = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                SectionTitle(text: "统计")
                stat("游戏时长", fmtTime(game.d.playTime))
                stat("累计赚取", fmt(game.d.lifetime))
                stat("本局赚取", fmt(game.d.runLifetime))
                stat("最佳收入", fmt(game.d.bestIncome) + "/秒")
                stat("售出点数", fmt(game.d.itemsSold))
                stat("捕获红点", "\(game.d.goldenCaught)")
                stat("完成订单", "\(game.d.ordersDone)")
                stat("收集宝石", "\(game.d.gemsTotal)")
                stat("连续天数", "\(game.d.dailyStreak)")
                stat("开启涡轮", "\(game.d.turbosUsed)")
                stat("重启次数", "\(game.d.resets)")
                stat("点击传送带", "\(game.d.taps)")

                SectionTitle(text: "倍率")
                stat("芯片", "×" + fmtMult(game.chipBonus))
                stat("任务", "×" + fmtMult(game.achBonus))
                stat("双倍收益", "×" + fmtMult(game.premiumBonus))
                stat("离线", "\(Int(game.offlineEff * 100))% 最多 \(Int(game.offlineCap / 3600)) 小时")

                SectionTitle(text: "设置")
                ToggleRow(title: "振动", on: game.d.haptics) { game.setHaptics(!game.d.haptics) }
                Button {
                    confirmWipe = true
                } label: {
                    Text("清除全部进度")
                        .font(.mono(12))
                        .foregroundColor(.nRed)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.plain)

                SectionTitle(text: "玩法说明")
                Text("""
                点沿着传送带经过各站点，并在末端出售。

                站点共有四种类型。倍增器（圆形）提高点的价格。染色（菱形）把点染红，红点价值 ×7，点击即可收取。克隆（双圆）复制点。集装箱（方形）把 5 个点装进箱子并倍增。建造前可选择类型，长按站点可将其拆除。

                流量受传送带速度限制：如果出现「传送带跟不上」，就升级传送带。第二、第三条并行传送带会成倍提高流量。

                点击和红点会为涡轮充能。订单会奖励金钱，每第 5 个订单还会额外奖励 1 颗宝石。

                在传送带上左右滑动可切换产线。所有产线同时运行。

                当增长变慢时，重启工厂以获得芯片。宝石只能靠赚取：点击传送带上稀有的菱形。
                """)
                    .font(.mono(11))
                    .foregroundColor(.white.opacity(0.55))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 22)

                DotText("DOTLINE 0.3", dot: 1.6, color: .white.opacity(0.25))
                    .padding(.top, 24)
            }
            .padding(.bottom, 30)
        }
        .alert("清除全部进度？", isPresented: $confirmWipe) {
            Button("取消", role: .cancel) {}
            Button("清除", role: .destructive) { game.hardReset() }
        } message: {
            Text("所有内容都会消失：金钱、芯片、宝石、任务和统计。无法撤销。")
        }
    }

    private func stat(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(.mono(12))
                .foregroundColor(.white.opacity(0.6))
            Spacer()
            Text(value)
                .font(.mono(12, .semibold))
                .foregroundColor(.white)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 6)
    }
}
