import SwiftUI
import VNPCore

struct PanelView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if let traffic = model.traffic { TrafficRow(traffic: traffic) }
            if model.otherVPN != nil {
                Note(icon: "exclamationmark.triangle.fill", tint: .orange,
                     text: "Internet traffic is going through another VPN. Disconnect it before connecting here.")
            }
            if !model.isSetUp {
                HStack(alignment: .center) {
                    Note(icon: "lock.fill", tint: .secondary,
                         text: "Enter your password once, and VNP will connect without asking.")
                    Spacer(minLength: 4)
                    Button("Set Up…") { model.setUp() }.disabled(model.busy != nil)
                }
            }
            if let message = model.message {
                Note(icon: "info.circle.fill", tint: .secondary, text: message)
            }
            Divider()
            servers
            Divider()
            footer
        }
        .padding(14)
        .frame(width: 300)
        // Opaque, so the desktop does not show through (also in screenshots).
        .background(Color(nsColor: .windowBackgroundColor).ignoresSafeArea())
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(nsImage: Logo.menuBarImage(connected: model.active != nil))
                .renderingMode(.template)
                .resizable()
                .frame(width: 33, height: 22)
                .foregroundStyle(model.active == nil ? Color.secondary : .green)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.headline)
                Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
            Spacer(minLength: 4)
            if model.busy != nil {
                ProgressView().controlSize(.small)
            } else {
                Button(model.active == nil ? "Connect" : "Disconnect") { model.toggle() }
                    .disabled(model.selected == nil)
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    private var title: String {
        if let busy = model.busy { return busy }
        guard model.active != nil else { return "Disconnected" }
        return model.traffic?.received == 0 ? "Waiting for server" : "Connected"
    }

    private var subtitle: String {
        guard let tunnel = model.active ?? model.selected else { return "Add a config to start" }
        return tunnel.name
    }

    @ViewBuilder private var servers: some View {
        if model.tunnels.isEmpty {
            Text("No servers yet. Add a .conf file or paste a config from the clipboard.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } else if model.tunnels.count > 6 {
            ScrollView { rows }.frame(height: 250)
        } else {
            rows
        }
    }

    private var rows: some View {
        VStack(spacing: 2) {
            ForEach(model.tunnels) { tunnel in
                ServerRow(tunnel: tunnel,
                          isActive: tunnel == model.active,
                          isSelected: tunnel == model.selected,
                          autoConnect: Binding(get: { model.autoConnectName == tunnel.name },
                                               set: { model.setAutoConnect($0, for: tunnel) }),
                          select: { model.selectedName = tunnel.name },
                          connect: { model.connect(tunnel) },
                          remove: { model.remove(tunnel) })
            }
        }
        .disabled(model.busy != nil)
    }

    private var footer: some View {
        HStack {
            Menu("Add") {
                Button("From .conf File…") { model.importFiles() }
                Button("From Clipboard") { model.importClipboard() }
            }
            .fixedSize()
            Spacer()
            Toggle("Auto-launch", isOn: $model.autoLaunch)
                .toggleStyle(.checkbox)
                .controlSize(.small)
                .foregroundStyle(.secondary)
                .help("Open VNP when you log in")
            Spacer()
            Button("Quit") { model.quit() }
        }
    }
}

private struct ServerRow: View {
    let tunnel: Tunnel
    let isActive: Bool
    let isSelected: Bool
    @Binding var autoConnect: Bool
    let select: () -> Void
    let connect: () -> Void
    let remove: () -> Void

    var body: some View {
        HStack {
            Button(action: select) {
                HStack(spacing: 8) {
                    Circle().fill(isActive ? Color.green : .secondary.opacity(0.35)).frame(width: 8, height: 8)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(tunnel.name)
                        Text(tunnel.config.endpoint ?? "").font(.caption).foregroundStyle(.secondary)
                            .lineLimit(1).truncationMode(.middle)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            Menu {
                if !isActive { Button("Connect", action: connect) }
                Toggle("Auto-connect", isOn: $autoConnect)
                Divider()
                Button("Delete…", role: .destructive, action: remove)
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("Actions for \(tunnel.name)")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(isSelected ? Color.accentColor.opacity(0.15) : .clear, in: RoundedRectangle(cornerRadius: 6))
    }
}

private struct TrafficRow: View {
    let traffic: Traffic

    var body: some View {
        HStack(spacing: 16) {
            Label(format(traffic.received), systemImage: "arrow.down").accessibilityLabel("Received \(format(traffic.received))")
            Label(format(traffic.sent), systemImage: "arrow.up").accessibilityLabel("Sent \(format(traffic.sent))")
        }
        .font(.callout.monospacedDigit())
        .foregroundStyle(.secondary)
    }

    private func format(_ bytes: UInt64) -> String {
        Int64(clamping: bytes).formatted(.byteCount(style: .file).locale(Locale(identifier: "en_US")))
    }
}

private struct Note: View {
    let icon: String
    let tint: Color
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: icon).foregroundStyle(tint).accessibilityHidden(true)
            Text(text).font(.caption).fixedSize(horizontal: false, vertical: true)
        }
    }
}
