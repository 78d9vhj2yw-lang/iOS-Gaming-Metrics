import SwiftUI
import Charts

enum RMStyle {
    static let bg = Color(red: 0.025, green: 0.028, blue: 0.045)
    static let panel = Color(red: 0.055, green: 0.063, blue: 0.085)
    static let panel2 = Color(red: 0.085, green: 0.09, blue: 0.115)
    static let amber = Color(red: 1.0, green: 0.62, blue: 0.12)
    static let gold = Color(red: 1.0, green: 0.82, blue: 0.30)
    static let cyan = Color(red: 0.24, green: 0.83, blue: 1.0)
    static let green = Color(red: 0.35, green: 1.0, blue: 0.66)
}

struct RMCard<Content: View>: View {
    let title: String
    var accent: Color = RMStyle.amber
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 7) {
                RoundedRectangle(cornerRadius: 1).fill(accent).frame(width: 3, height: 13)
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .tracking(1.5)
                    .foregroundStyle(Color.white.opacity(0.72))
                Spacer()
                Circle().fill(accent).frame(width: 5, height: 5)
            }
            content()
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 17)
                .fill(LinearGradient(colors: [RMStyle.panel2, RMStyle.panel], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 17).stroke(accent.opacity(0.28), lineWidth: 1))
        .shadow(color: accent.opacity(0.07), radius: 14, y: 5)
    }
}

struct RMRing: View {
    let title: String
    let value: Double
    let tint: Color
    var subtitle: String = "USO"
    private var fraction: Double { min(max(value / 100, 0), 1) }
    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.07), lineWidth: 9)
                Circle().trim(from: 0, to: fraction)
                    .stroke(AngularGradient(colors: [tint.opacity(0.45), tint, RMStyle.gold], center: .center),
                            style: StrokeStyle(lineWidth: 9, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: tint.opacity(0.5), radius: 7)
                    .animation(.easeOut(duration: 0.45), value: fraction)
                VStack(spacing: 1) {
                    Text(String(format: "%.0f", value))
                        .font(.system(size: 30, weight: .black, design: .rounded))
                        .monospacedDigit()
                    Text("%").font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundStyle(.secondary)
                }
            }
            .frame(width: 112, height: 112)
            Text(title.uppercased())
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .tracking(1.3)
            Text(subtitle)
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity)
    }
}

struct MemoryBreakdownSheet: View {
    @Environment(\.dismiss) private var dismiss
    let data: MemoryBreakdown?
    private func gb(_ value: Double) -> String { String(format: "%.2f GB", value) }

    var body: some View {
        NavigationStack {
            ZStack {
                RMStyle.bg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 12) {
                        if let data {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("RAM DEL DISPOSITIVO").font(.system(size: 10, weight: .black, design: .monospaced)).foregroundStyle(.secondary)
                                    Text(gb(data.totalGB)).font(.system(size: 31, weight: .black, design: .rounded))
                                }
                                Spacer()
                                Image(systemName: "memorychip").font(.system(size: 30)).foregroundStyle(RMStyle.amber)
                            }
                            .padding(16).background(RMStyle.panel).clipShape(RoundedRectangle(cornerRadius: 16))
                            memoryLine("Activa", value: data.activeGB, total: data.totalGB, color: RMStyle.amber, detail: "Memoria usada recientemente")
                            memoryLine("Inactiva", value: data.inactiveGB, total: data.totalGB, color: RMStyle.cyan, detail: "Memoria que puede recuperarse")
                            memoryLine("Cableada", value: data.wiredGB, total: data.totalGB, color: .purple, detail: "Memoria residente del sistema")
                            memoryLine("Comprimida", value: data.compressedGB, total: data.totalGB, color: .pink, detail: "Memoria comprimida")
                            memoryLine("Libre", value: data.freeGB, total: data.totalGB, color: RMStyle.green, detail: "Memoria libre reportada")
                            HStack {
                                Text("RM MONITOR · HUELLA PROPIA")
                                Spacer()
                                Text(String(format: "%.0f MB", data.appMB))
                            }
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .padding(14)
                            .background(RMStyle.panel)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            Text("Las categorías describen la memoria global del dispositivo. La huella de RM Monitor corresponde únicamente a esta aplicación.")
                                .font(.system(size: 10)).foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }.padding(16)
                }
            }
            .navigationTitle("MEMORIA")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("CERRAR") { dismiss() }.tint(RMStyle.amber) } }
        }
        .preferredColorScheme(.dark)
    }

    private func memoryLine(_ title: String, value: Double, total: Double, color: Color, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(title.uppercased()).font(.system(size: 11, weight: .black, design: .monospaced))
                Spacer()
                Text(gb(value)).font(.system(size: 12, weight: .bold, design: .monospaced))
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.07))
                    Capsule().fill(color).frame(width: geo.size.width * min(max(value / max(total, 0.01), 0), 1))
                }
            }.frame(height: 7)
            Text(detail).font(.system(size: 9)).foregroundStyle(.secondary)
        }
        .padding(14).background(RMStyle.panel).clipShape(RoundedRectangle(cornerRadius: 13))
    }
}

struct DashboardView: View {
    @StateObject private var engine = MetricsEngine()
    @StateObject private var pip = PiPOverlay()
    @State private var showingMemoryBreakdown = false
    @State private var showSettings = false
    @State private var launchOpen = false

    var body: some View {
        let s = engine.snap
        ZStack {
            RMStyle.bg.ignoresSafeArea()
            backgroundDecor
            ScrollView(showsIndicators: false) {
                VStack(spacing: 13) {
                    header
                    mainMeters(s)
                    if s.cpuLoadTotal.value != nil { cpuCard(s) }
                    if s.gpuUtil.value != nil && s.gpuUtil.provenance == .real { gpuDetailCard(s) }
                    if s.displayFPS.value != nil && s.displayFPS.provenance == .real { fpsCard(s) }
                    if s.memoryBreakdown != nil { ramCard(s) }
                    thermalCard(s)
                    chartCard
                    if pip.supported { pipCard }
                    if showSettings { sourceCard }
                    footer
                }
                .padding(.horizontal, 15)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            launchCurtain
                .zIndex(10)
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showingMemoryBreakdown) {
            MemoryBreakdownSheet(data: s.memoryBreakdown)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .onAppear {
            engine.start()
            pip.prepare()
            engine.onUpdate = { [weak pip] snapshot in
                var lines = ["RM MONITOR"]
                if let v = snapshot.cpuLoadTotal.value { lines.append("CPU  \(String(format: "%.0f%%", v))") }
                if let v = snapshot.gpuUtil.value, snapshot.gpuUtil.provenance == .real { lines.append("GPU  \(String(format: "%.0f%%", v))") }
                if let v = snapshot.displayFPS.value, snapshot.displayFPS.provenance == .real { lines.append("FPS  \(String(format: "%.0f", v))") }
                lines.append("THERMAL  \(snapshot.thermalName)")
                pip?.render(lines: lines)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                withAnimation(.spring(response: 0.85, dampingFraction: 0.82)) { launchOpen = true }
            }
        }
    }

    private var backgroundDecor: some View {
        GeometryReader { geo in
            ZStack {
                Circle().fill(RMStyle.amber.opacity(0.08)).frame(width: 260).blur(radius: 70).offset(x: geo.size.width * 0.48, y: -geo.size.height * 0.28)
                Circle().fill(RMStyle.cyan.opacity(0.05)).frame(width: 240).blur(radius: 75).offset(x: -geo.size.width * 0.5, y: geo.size.height * 0.25)
                VStack {
                    Spacer()
                    HStack(spacing: 0) {
                        Rectangle().fill(RMStyle.amber.opacity(0.08)).frame(width: 1)
                        Spacer()
                        Rectangle().fill(RMStyle.amber.opacity(0.08)).frame(width: 1)
                    }.padding(.horizontal, 8)
                }
            }
        }.ignoresSafeArea().allowsHitTesting(false)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 13).fill(RMStyle.amber).frame(width: 43, height: 43)
                Image(systemName: "gauge.with.dots.needle.67percent").font(.system(size: 22, weight: .black)).foregroundStyle(.black)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("RM MONITOR").font(.system(size: 19, weight: .black, design: .rounded)).tracking(2.2)
                Text("GAMING TELEMETRY  //  A18").font(.system(size: 8, weight: .bold, design: .monospaced)).tracking(1.1).foregroundStyle(RMStyle.amber)
            }
            Spacer()
            HStack(spacing: 5) {
                Circle().fill(RMStyle.green).frame(width: 6, height: 6).shadow(color: RMStyle.green, radius: 5)
                Text("LIVE").font(.system(size: 9, weight: .black, design: .monospaced))
            }
            .padding(.horizontal, 9).padding(.vertical, 7)
            .background(Color.white.opacity(0.06)).clipShape(Capsule())
            Button { withAnimation(.easeInOut(duration: 0.25)) { showSettings.toggle() } } label: {
                Image(systemName: "slider.horizontal.3").font(.system(size: 17, weight: .bold)).foregroundStyle(RMStyle.gold)
                    .frame(width: 36, height: 36).background(RMStyle.panel2).clipShape(Circle())
            }
        }
        .padding(.bottom, 5)
    }

    private func mainMeters(_ s: Snapshot) -> some View {
        HStack(spacing: 9) {
            if let cpu = s.cpuLoadTotal.value {
                RMCard(title: "CPU // A18", accent: RMStyle.amber) {
                    RMRing(title: "Processor", value: cpu, tint: RMStyle.amber)
                }
            }
            if let gpu = s.gpuUtil.value, s.gpuUtil.provenance == .real {
                RMCard(title: "GPU // DVT", accent: RMStyle.cyan) {
                    RMRing(title: "Graphics", value: gpu, tint: RMStyle.cyan)
                }
            }
            if s.cpuLoadTotal.value == nil && s.gpuUtil.value == nil {
                RMCard(title: "SYSTEM", accent: RMStyle.amber) {
                    Text("Esperando telemetría…").font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 100)
                }
            }
        }
    }

   private func cpuCard(_ s: Snapshot) -> some View {
    RMCard(title: "CPU CORE ACTIVITY", accent: RMStyle.amber) {
        HStack(alignment: .bottom, spacing: 7) {
            ForEach(s.cpuLoadPerCore.indices, id: \.self) { index in
                cpuCoreBar(
                    index: index,
                    value: s.cpuLoadPerCore[index]
                )
            }
        }
    }
}

private func cpuCoreBar(index: Int, value: Double) -> some View {
    VStack(spacing: 5) {
        Text(String(format: "%.0f", value))
            .font(.system(size: 9, weight: .bold, design: .monospaced))
            .foregroundStyle(.white.opacity(0.8))

        GeometryReader { proxy in
            VStack {
                Spacer()
                RoundedRectangle(cornerRadius: 4)
                    .fill(
                        LinearGradient(
                            colors: [RMStyle.gold, RMStyle.amber],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(
                        height: max(
                            3,
                            proxy.size.height * min(max(value / 100, 0), 1)
                        )
                    )
            }
        }
        .frame(height: 56)

        Text("C\(index)")
            .font(.system(size: 8, weight: .bold, design: .monospaced))
            .foregroundStyle(.secondary)
    }
    .frame(maxWidth: .infinity)
}

    private func gpuDetailCard(_ s: Snapshot) -> some View {
        RMCard(title: "GPU TELEMETRY", accent: RMStyle.cyan) {
            HStack {
                metricPill("DEVICE", value: s.gpuUtil.value, tint: RMStyle.cyan)
                if s.gpuRenderer.value != nil { metricPill("RENDERER", value: s.gpuRenderer.value, tint: RMStyle.amber) }
                if s.gpuTiler.value != nil { metricPill("TILER", value: s.gpuTiler.value, tint: RMStyle.gold) }
            }
        }
    }

    private func metricPill(_ title: String, value: Double?, tint: Color) -> some View {
        VStack(spacing: 4) {
            Text(value.map { String(format: "%.0f%%", $0) } ?? "—")
                .font(.system(size: 20, weight: .black, design: .rounded)).foregroundStyle(tint).monospacedDigit()
            Text(title).font(.system(size: 8, weight: .black, design: .monospaced)).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity).padding(.vertical, 8).background(Color.black.opacity(0.18)).clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func fpsCard(_ s: Snapshot) -> some View {
        RMCard(title: "DISPLAY FRAME RATE", accent: RMStyle.green) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(String(format: "%.0f", s.displayFPS.value ?? 0))
                    .font(.system(size: 42, weight: .black, design: .rounded)).foregroundStyle(RMStyle.green).monospacedDigit()
                Text("FPS").font(.system(size: 12, weight: .black, design: .monospaced)).foregroundStyle(.secondary)
                Spacer()
                Image(systemName: "display").font(.system(size: 26)).foregroundStyle(RMStyle.green.opacity(0.7))
            }
        }
    }

    private func ramCard(_ s: Snapshot) -> some View {
        Button { showingMemoryBreakdown = true } label: {
            RMCard(title: "MEMORY // RAM", accent: RMStyle.gold) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(String(format: "%.0f MB", s.ramApp.value ?? 0))
                            .font(.system(size: 27, weight: .black, design: .rounded)).foregroundStyle(.white).monospacedDigit()
                        Text("HUELLA DE ESTA APP").font(.system(size: 9, weight: .bold, design: .monospaced)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 3) {
                        Text(String(format: "%.1f GB", s.ramTotalGB))
                            .font(.system(size: 17, weight: .black, design: .rounded)).foregroundStyle(RMStyle.gold)
                        Text("RAM FÍSICA").font(.system(size: 8, weight: .bold, design: .monospaced)).foregroundStyle(.secondary)
                    }
                    Image(systemName: "memorychip").font(.system(size: 22)).foregroundStyle(RMStyle.gold)
                    Image(systemName: "chevron.right").font(.system(size: 10, weight: .black)).foregroundStyle(.secondary)
                }
                Text("TOCA PARA VER EL DESGLOSE").font(.system(size: 8, weight: .black, design: .monospaced)).tracking(1.1).foregroundStyle(RMStyle.gold)
            }
        }.buttonStyle(.plain)
    }

    private func thermalCard(_ s: Snapshot) -> some View {
        RMCard(title: "THERMAL STATUS", accent: s.thermalLevel >= 2 ? RMStyle.amber : RMStyle.green) {
            HStack {
                Image(systemName: "thermometer.medium").font(.system(size: 22))
                    .foregroundStyle(s.thermalLevel >= 2 ? RMStyle.amber : RMStyle.green)
                Text(s.thermalName).font(.system(size: 17, weight: .black, design: .monospaced))
                Spacer()
                Text("iOS").font(.system(size: 9, weight: .black, design: .monospaced)).foregroundStyle(.secondary)
            }
            if s.lowPower {
                Text("LOW POWER MODE").font(.system(size: 9, weight: .black, design: .monospaced)).foregroundStyle(RMStyle.amber)
            }
        }
    }

    private var chartCard: some View {
        RMCard(title: "PERFORMANCE HISTORY", accent: RMStyle.cyan) {
            Chart(engine.history) { h in
                AreaMark(x: .value("Time", h.t), y: .value("CPU", h.cpuPct))
                    .foregroundStyle(RMStyle.amber.opacity(0.18))
                LineMark(x: .value("Time", h.t), y: .value("CPU", h.cpuPct))
                    .foregroundStyle(RMStyle.amber)
            }
            .chartYScale(domain: 0...100)
            .chartXAxis(.hidden)
            .frame(height: 105)
        }
    }

    private var pipCard: some View {
        RMCard(title: "GAME HUD // FLOATING", accent: RMStyle.amber) {
            HStack(spacing: 12) {
                Image(systemName: "pip").font(.system(size: 24)).foregroundStyle(RMStyle.amber)
                VStack(alignment: .leading, spacing: 3) {
                    Text("MONITOR SOBRE EL JUEGO").font(.system(size: 10, weight: .black, design: .monospaced))
                    Text("Activa PiP y cambia al juego. iOS decide la continuidad en segundo plano.")
                        .font(.system(size: 9)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Button {
                    engine.probeEnabled = false
                    if pip.active { pip.stop() } else { pip.start() }
                } label: {
                    Text(pip.active ? "STOP" : "START")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .padding(.horizontal, 12).padding(.vertical, 9)
                        .background(RMStyle.amber).foregroundStyle(.black).clipShape(Capsule())
                }.disabled(!pip.supported).opacity(pip.supported ? 1 : 0.45)
            }
            if pip.active {
                Text("PICTURE IN PICTURE ACTIVE").font(.system(size: 8, weight: .black, design: .monospaced)).foregroundStyle(RMStyle.green)
            }
            if let e = pip.lastError { Text(e).font(.system(size: 9)).foregroundStyle(RMStyle.amber) }
        }
    }

    private var sourceCard: some View {
        RMCard(title: "DVT LINK // MAC / PC", accent: RMStyle.cyan) {
            TextField("IP:PUERTO", text: $engine.externalHost)
                .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                .font(.system(size: 11, design: .monospaced)).padding(10)
                .background(Color.black.opacity(0.25)).clipShape(RoundedRectangle(cornerRadius: 8))
            SecureField("TOKEN", text: $engine.externalToken)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .font(.system(size: 11, design: .monospaced)).padding(10)
                .background(Color.black.opacity(0.25)).clipShape(RoundedRectangle(cornerRadius: 8))
            Text(engine.externalStatus).font(.system(size: 9, design: .monospaced)).foregroundStyle(.secondary)
        }
    }

    private var footer: some View {
        VStack(spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.25)) { showSettings.toggle() }
            } label: {
                Label(showSettings ? "OCULTAR CONEXIÓN DVT" : "CONFIGURAR CONEXIÓN DVT", systemImage: "antenna.radiowaves.left.and.right")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundStyle(RMStyle.cyan)
            }
            ShareLink(item: CSVFile(text: engine.csv()), preview: SharePreview("RM Monitor history.csv")) {
                Label("EXPORTAR HISTORIAL", systemImage: "square.and.arrow.up")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.65))
            }
            Text("REDMAGIC-STYLE INTERFACE  //  RM MONITOR")
                .font(.system(size: 7, weight: .bold, design: .monospaced)).tracking(1.5).foregroundStyle(.white.opacity(0.25))
        }.frame(maxWidth: .infinity).padding(.top, 4)
    }

    private var launchCurtain: some View {
        GeometryReader { geo in
            ZStack {
                HStack(spacing: 0) {
                    launchPanel(isLeft: true, width: geo.size.width / 2)
                        .offset(x: launchOpen ? -geo.size.width : 0)
                    launchPanel(isLeft: false, width: geo.size.width / 2)
                        .offset(x: launchOpen ? geo.size.width : 0)
                }
                VStack(spacing: 9) {
                    Image(systemName: "gauge.with.dots.needle.67percent")
                        .font(.system(size: 42, weight: .black)).foregroundStyle(RMStyle.amber)
                        .shadow(color: RMStyle.amber.opacity(0.8), radius: 18)
                    Text("RM MONITOR").font(.system(size: 24, weight: .black, design: .rounded)).tracking(4)
                    Text("GAMING TELEMETRY").font(.system(size: 9, weight: .black, design: .monospaced)).tracking(3).foregroundStyle(RMStyle.gold)
                }
                .opacity(launchOpen ? 0 : 1)
                .scaleEffect(launchOpen ? 1.18 : 1)
                .animation(.easeOut(duration: 0.22), value: launchOpen)
            }
            .ignoresSafeArea()
        }
        .allowsHitTesting(false)
    }

    private func launchPanel(isLeft: Bool, width: CGFloat) -> some View {
        ZStack {
            RMStyle.panel
            LinearGradient(colors: [RMStyle.panel2, RMStyle.bg], startPoint: isLeft ? .topLeading : .topTrailing, endPoint: .bottom)
            HStack {
                if isLeft { Spacer() }
                Rectangle().fill(LinearGradient(colors: [RMStyle.gold, RMStyle.amber, RMStyle.amber.opacity(0.05)], startPoint: .top, endPoint: .bottom))
                    .frame(width: 4)
                    .shadow(color: RMStyle.amber, radius: 12)
                if !isLeft { Spacer() }
            }
        }
        .frame(width: width)
        .overlay(alignment: isLeft ? .trailing : .leading) {
            Rectangle().fill(RMStyle.amber.opacity(0.65)).frame(width: 1)
        }
    }
}
