import SwiftUI
import VNPCore

struct PanelView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            notes
            if model.servers.isEmpty {
                Text("Click + to add your .conf file.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                servers
            }
            footer
        }
        .padding(14)
        .frame(width: 290)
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
                if let traffic { Text(traffic).font(.caption.monospacedDigit()).foregroundStyle(.secondary).lineLimit(1) }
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

    /// Traffic while connected. The server's name is already in the list, or there is only one.
    private var traffic: String? {
        guard let statistics = model.statistics, model.active != nil else { return nil }
        return "↓\u{2009}\(format(statistics.received))   ↑\u{2009}\(format(statistics.sent))"
    }

    @ViewBuilder private var notes: some View {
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
    }

    @ViewBuilder private var servers: some View {
        if model.servers.count > 6 { ScrollView { rows }.frame(height: 220) } else { rows }
    }

    private var rows: some View {
        VStack(spacing: 2) {
            ForEach(model.servers) { server in
                ServerRow(model: model, server: server)
            }
        }
        .padding(.horizontal, -8)
    }

    private var footer: some View {
        HStack(spacing: 14) {
            Menu {
                Button("From .conf File…") { model.importFiles() }
                Button("From Clipboard") { model.importClipboard() }
            } label: {
                Image(systemName: "plus")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Add a server")
            .accessibilityLabel("Add a server")
            Spacer()
            IconToggle(isOn: $model.autoLaunch, icon: "play.circle", name: "Auto-launch", help: "Open VNP when you log in")
            IconToggle(isOn: $model.autoUpdate, icon: "arrow.triangle.2.circlepath", name: "Auto-update",
                       help: "Install new versions of VNP by itself")
            Button { NSApp.terminate(nil) } label: { Image(systemName: "power") }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help("Quit VNP. The VPN stays as it is.")
                .accessibilityLabel("Quit VNP")
        }
        .font(.system(size: 13, weight: .medium))
    }
}

/// Short sizes for the subtitle: "48 MB", "6.1 MB", "820 KB".
private func format(_ bytes: UInt64) -> String {
    let value = Double(bytes)
    let units = ["B", "KB", "MB", "GB", "TB"]
    var size = value, unit = 0
    while size >= 1000, unit < units.count - 1 { size /= 1000; unit += 1 }
    let number = size < 10 && unit > 0 ? String(format: "%.1f", size) : String(Int(size.rounded()))
    return "\(number) \(units[unit])"
}

/// A small icon that is tinted when on. The tooltip says what it does and whether it is on.
private struct IconToggle: View {
    @Binding var isOn: Bool
    let icon: String
    let name: String
    let help: String

    var body: some View {
        Button { isOn.toggle() } label: { Image(systemName: icon) }
            .buttonStyle(.borderless)
            .foregroundStyle(isOn ? Color.accentColor : .secondary.opacity(0.6))
            .help("\(name): \(isOn ? "on" : "off"). \(help).")
            .accessibilityLabel(name)
            .accessibilityValue(isOn ? "On" : "Off")
    }
}

/// More actions for one server: for now, only Delete.
private struct ServerMenu: View {
    @ObservedObject var model: AppModel
    let server: Server

    var body: some View {
        Menu {
            Button("Delete…", role: .destructive) { model.remove(server) }
        } label: {
            Image(systemName: "ellipsis")
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(server.endpoint)
        .accessibilityLabel("Actions for \(server.name)")
    }
}

/// One server in the list. Its switch, or a click anywhere on the row, turns it on or off.
private struct ServerRow: View {
    @ObservedObject var model: AppModel
    let server: Server

    var body: some View {
        HStack(spacing: 8) {
            Button { toggle() } label: {
                VStack(alignment: .leading, spacing: 1) {
                    Text(server.name)
                    Text(server.endpoint).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            ServerMenu(model: model, server: server)
            Toggle(server.name, isOn: Binding(get: { server.isOn }, set: { _ in toggle() }))
                .toggleStyle(.switch)
                .controlSize(.small)
                .tint(.green)
                .labelsHidden()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(server.isOn ? Color.green.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 8))
        .disabled(model.isBusy)
    }

    private func toggle() {
        if server.isOn { model.toggle() } else { model.connect(server.name) }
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
