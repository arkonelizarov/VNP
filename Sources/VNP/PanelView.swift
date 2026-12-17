import SwiftUI
import VNPCore

struct PanelView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if let statistics = model.statistics { TrafficRow(traffic: statistics) }
            switch model.extensionState {
            case .needsApproval:
                HStack(alignment: .center) {
                    Note(icon: "lock.fill", tint: .orange,
                         text: "Allow VNP once in System Settings, under Login Items & Extensions → Network Extensions.")
                    Spacer(minLength: 4)
                    Button("Open") { model.openExtensionSettings() }
                }
            case .failed(let reason):
                Note(icon: "exclamationmark.triangle.fill", tint: .orange, text: reason)
            case .starting, .ready:
                EmptyView()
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
            Image(nsImage: Logo.menuBarImage(connected: isConnected))
                .renderingMode(.template)
                .resizable()
                .frame(width: 33, height: 22)
                .foregroundStyle(isConnected ? Color.green : .secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.headline)
                Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
            Spacer(minLength: 4)
            if model.isBusy {
                ProgressView().controlSize(.small)
            } else {
                Button(model.active == nil ? "Connect" : "Disconnect") { model.toggle() }
                    .disabled(model.selected == nil)
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    private var isConnected: Bool { model.active?.status == .connected }

    private var title: String {
        switch model.current?.status {
        case .connecting: "Connecting…"
        case .reasserting: "Reconnecting…"
        case .disconnecting: "Disconnecting…"
        case .connected: model.statistics?.lastHandshake == nil ? "Waiting for server" : "Connected"
        default: "Disconnected"
        }
    }

    private var subtitle: String { model.current?.name ?? "Add a config to start" }

    @ViewBuilder private var servers: some View {
        if model.servers.isEmpty {
            Text("No servers yet. Add a .conf file or paste a config from the clipboard.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } else if model.servers.count > 6 {
            ScrollView { rows }.frame(height: 250)
        } else {
            rows
        }
    }

    private var rows: some View {
        VStack(spacing: 2) {
            ForEach(model.servers) { server in
                ServerRow(server: server,
                          isSelected: server.name == model.selected?.name,
                          autoConnect: Binding(get: { server.isAutoConnect }, set: { model.setAutoConnect($0, for: server.name) }),
                          select: { model.selectedName = server.name },
                          connect: { model.connect(server.name) },
                          remove: { model.remove(server) })
            }
        }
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
            Button("Quit") { NSApp.terminate(nil) }
        }
    }
}

private struct ServerRow: View {
    let server: Server
    let isSelected: Bool
    @Binding var autoConnect: Bool
    let select: () -> Void
    let connect: () -> Void
    let remove: () -> Void

    var body: some View {
        HStack {
            Button(action: select) {
                HStack(spacing: 8) {
                    Circle().fill(server.isOn ? Color.green : .secondary.opacity(0.35)).frame(width: 8, height: 8)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(server.name)
                        Text(server.endpoint).font(.caption).foregroundStyle(.secondary)
                            .lineLimit(1).truncationMode(.middle)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            Menu {
                if !server.isOn { Button("Connect", action: connect) }
                Toggle("Auto-connect", isOn: $autoConnect)
                Divider()
                Button("Delete…", role: .destructive, action: remove)
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("Actions for \(server.name)")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(isSelected ? Color.accentColor.opacity(0.15) : .clear, in: RoundedRectangle(cornerRadius: 6))
    }
}

private struct TrafficRow: View {
    let traffic: TunnelStatistics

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
