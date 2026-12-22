import Combine
import UserNotifications
import AppKit
import SwiftUI
import Foundation

struct UsageWindow: Identifiable {
    let id = UUID()
    let name: String
    let remaining: Double
    let reset: Date?
}

@MainActor final class UsageStore: ObservableObject {
    @Published var openAI: [UsageWindow] = []
    @Published var openAIStatus = "Not connected"
    private var process: Process?
    private var input: Pipe?
    private var output: Pipe?
    private var timer: Timer?
    private var buffer = Data()
    func connectOpenAI() {
        guard process == nil else { return }
        let p = Process()
        let i = Pipe()
        let o = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        p.arguments = ["codex", "app-server"]
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = NSHomeDirectory() + "/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
        p.environment = env
        p.standardInput = i
        p.standardOutput = o
        p.standardError = FileHandle.nullDevice
        o.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            DispatchQueue.main.async { self?.receive(data) }
        }
        p.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async { self?.ended() }
        }
        do { try p.run() } catch { openAIStatus = "Cannot start Codex: \(error.localizedDescription)"; return }
        process = p
        input = i
        output = o
        openAIStatus = "Connecting..."
        send(["id": 1, "method": "initialize", "params": ["clientInfo": ["name": "ai_usage_tracker", "title": "AI Usage Tracker", "version": "1.0"]]])
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in Task { @MainActor in self?.refreshOpenAI() } }
    }
    private func send(_ object: [String: Any]) {
        guard var data = try? JSONSerialization.data(withJSONObject: object) else { return }
        data.append(10)
        try? input?.fileHandleForWriting.write(contentsOf: data)
    }
    func refreshOpenAI() {
        guard process?.isRunning == true else { return }
        send(["id": 2, "method": "account/rateLimits/read"])
    }
    private func receive(_ data: Data) {
        buffer.append(data)
        while let end = buffer.firstIndex(of: 10) {
            let line = Data(buffer.prefix(upTo: end))
            buffer.removeSubrange(...end)
            guard let msg = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any] else { continue }
            if let error = msg["error"] as? [String: Any] {
                openAIStatus = (error["message"] as? String) ?? "Unable to read usage"
                continue
            }
            if (msg["id"] as? Int) == 1 {
                send(["method": "initialized"])
                refreshOpenAI()
                continue
            }
            let result = msg["result"] as? [String: Any]
            let params = msg["params"] as? [String: Any]
            if let limits = (result?["rateLimits"] as? [String: Any]) ?? (params?["rateLimits"] as? [String: Any]) {
                openAI = [window(limits["primary"], fallback: "Primary"), window(limits["secondary"], fallback: "Secondary")].compactMap { $0 }
                checkLowUsage("ChatGPT / Codex", windows: openAI)
                openAIStatus = openAI.isEmpty ? "No rate-limit data available" : "Updated " + Date().formatted(date: .omitted, time: .shortened)
            } else if (msg["id"] as? Int) == 2 {
                openAIStatus = "No usage data. Check Codex sign-in."
            }
        }
    }
    private func window(_ value: Any?, fallback: String) -> UsageWindow? {
        guard let item = value as? [String: Any], let used = (item["usedPercent"] as? NSNumber)?.doubleValue, used.isFinite else { return nil }
        let minutes = (item["windowDurationMins"] as? NSNumber)?.intValue
        let name = minutes == 300 ? "5-hour" : minutes == 10080 ? "Weekly" : minutes.map { "\($0)-minute" } ?? fallback
        let date = (item["resetsAt"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue) }
        return UsageWindow(name: name, remaining: min(100, max(0, 100 - used)), reset: date)
    }
    private func ended() {
        output?.fileHandleForReading.readabilityHandler = nil
        timer?.invalidate()
        timer = nil; process = nil; input = nil; output = nil; buffer.removeAll(); openAI = []
        openAIStatus = "Codex stopped. Check that it is installed and signed in."
    }
    func disconnectOpenAI() {
        process?.terminationHandler = nil
        if process?.isRunning == true { process?.terminate() }
        ended()
        openAIStatus = "Not connected"
    }
    @Published var claude: [UsageWindow] = []
    @Published var claudeStatus = "Waiting for Claude Code bridge"
    private var claudeTimer: Timer?
    var isOpenAIConnected: Bool { process != nil }
    func startClaudeMonitor() {
        guard claudeTimer == nil else { return }
        claudeEnabled = hasClaudeBridge()
        readClaude()
        claudeTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in Task { @MainActor in self?.readClaude() } }
    }
    private func readClaude() {
        guard claudeEnabled else { return }
        let url = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".ai-usage-tracker/claude.json")
        guard let data = try? Data(contentsOf: url), let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return }
        claude = [claudeWindow(root["five_hour"], name: "5-hour"), claudeWindow(root["seven_day"], name: "Weekly")].compactMap { $0 }
        if let stamp = (root["updated"] as? NSNumber)?.doubleValue, Date().timeIntervalSince1970 - stamp <= 150 { checkLowUsage("Claude Code", windows: claude) }
        if let stamp = (root["updated"] as? NSNumber)?.doubleValue {
            let date = Date(timeIntervalSince1970: stamp)
            let stale = Date().timeIntervalSince(date) > 150
            claudeStatus = "Updated " + date.formatted(date: .omitted, time: .shortened) + (stale ? " (stale)" : "")
        }
    }
    private func claudeWindow(_ value: Any?, name: String) -> UsageWindow? {
        guard let item = value as? [String: Any], let used = (item["used_percentage"] as? NSNumber)?.doubleValue, used.isFinite else { return nil }
        let date = (item["resets_at"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue) }
        return UsageWindow(name: name, remaining: min(100, max(0, 100 - used)), reset: date)
    }
    func installClaudeBridge() {
        let fm = FileManager.default
        let home = URL(fileURLWithPath: NSHomeDirectory())
        let dir = home.appendingPathComponent(".ai-usage-tracker", isDirectory: true)
        let scriptURL = dir.appendingPathComponent("claude-status.py")
        let configDir = home.appendingPathComponent(".claude", isDirectory: true)
        let configURL = configDir.appendingPathComponent("settings.json")
        do {
            var settings: [String: Any] = [:]
            if fm.fileExists(atPath: configURL.path) {
                guard let existing = try JSONSerialization.jsonObject(with: Data(contentsOf: configURL)) as? [String: Any] else { claudeStatus = "Invalid Claude settings"; return }
                settings = existing
            }
            guard settings["statusLine"] == nil else { claudeStatus = "Claude already has a status line; not replaced"; return }
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            try fm.createDirectory(at: configDir, withIntermediateDirectories: true)
            let script = "#!/usr/bin/python3\nimport json,sys,time,os,tempfile\nd=json.load(sys.stdin).get('rate_limits',{})\np=os.path.expanduser('~/.ai-usage-tracker/claude.json')\nfd,t=tempfile.mkstemp(dir=os.path.dirname(p))\nwith os.fdopen(fd,'w') as f: json.dump({'five_hour':d.get('five_hour'),'seven_day':d.get('seven_day'),'updated':time.time()},f)\nos.replace(t,p)\nprint('AI Usage Tracker')\n"
            try script.write(to: scriptURL, atomically: true, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: scriptURL.path)
            let command = "'" + scriptURL.path.replacingOccurrences(of: "'", with: "'\\''") + "'"
            settings["statusLine"] = ["type": "command", "command": command]
            let data = try JSONSerialization.data(withJSONObject: settings, options: [.prettyPrinted, .sortedKeys])
            try data.write(to: configURL, options: .atomic)
            claudeStatus = "Bridge installed; use Claude Code to update"
            claudeEnabled = true
        } catch {
            claudeStatus = "Could not install bridge: \(error.localizedDescription)"
        }
    }
    @Published var claudeEnabled = false
    private var bridgeCommand: String {
        let path = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".ai-usage-tracker/claude-status.py").path
        return "'" + path.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
    private func hasClaudeBridge() -> Bool {
        let url = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".claude/settings.json")
        guard let data = try? Data(contentsOf: url), let settings = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let status = settings["statusLine"] as? [String: Any] else { return false }
        return (status["command"] as? String) == bridgeCommand
    }
    func removeClaudeBridge() {
        let url = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".claude/settings.json")
        do {
            guard var settings = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any], let status = settings["statusLine"] as? [String: Any], (status["command"] as? String) == bridgeCommand else { claudeStatus = "Bridge not found; settings unchanged"; return }
            settings.removeValue(forKey: "statusLine")
            let data = try JSONSerialization.data(withJSONObject: settings, options: [.prettyPrinted, .sortedKeys])
            try data.write(to: url, options: .atomic)
            claudeEnabled = false; claude = []; claudeStatus = "Bridge removed"
        } catch { claudeStatus = "Could not remove bridge: \(error.localizedDescription)" }
    }
}

@main struct MyApp: App {
    @StateObject private var store = UsageStore()
    var body: some Scene {
        MenuBarExtra {
            TrackerMenu(store: store)
        } label: { UsageIndicator(store: store) }
        .menuBarExtraStyle(.window)
    }
}
struct UsageIndicator: View {
    @ObservedObject var store: UsageStore
    private var color: NSColor {
        guard let codex = store.openAI.map({ $0.remaining }).min(), let claude = store.claude.map({ $0.remaining }).min(), !store.claudeStatus.contains("(stale)") else { return .systemGray }
        if codex <= 20 && claude <= 20 { return .systemRed }
        return (codex + claude) / 2 <= 60 ? .systemYellow : .systemGreen
    }
    var body: some View {
        Image(nsImage: icon).renderingMode(.original).accessibilityLabel("AI Usage").onAppear { store.startClaudeMonitor() }
    }
    private var icon: NSImage {
        let tint = color
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            tint.setFill()
            NSBezierPath(roundedRect: NSRect(x: 2, y: 1.5, width: 3.5, height: 7), xRadius: 1.75, yRadius: 1.75).fill()
            NSBezierPath(roundedRect: NSRect(x: 7, y: 1.5, width: 3.5, height: 12), xRadius: 1.75, yRadius: 1.75).fill()
            NSBezierPath(roundedRect: NSRect(x: 12, y: 1.5, width: 3.5, height: 15), xRadius: 1.75, yRadius: 1.75).fill()
            return true
        }
        image.isTemplate = false
        return image
    }
}

    

struct TrackerMenu: View {
    @ObservedObject var store: UsageStore
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("AI Usage").font(.headline)
                    Text("Remaining allowance").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Quit") { NSApplication.shared.terminate(nil) }.buttonStyle(.plain)
            }
            Button(store.alertsEnabled ? "Disable 20% alerts" : "Enable 20% alerts") { if store.alertsEnabled { store.disableAlerts() } else { store.enableAlerts() } }
            Divider()
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) { Image(nsImage: NSWorkspace.shared.icon(forFile: "/Applications/ChatGPT.app")).resizable().frame(width: 18, height: 18); Text("Codex").font(.subheadline.weight(.semibold)) }
                if store.openAI.isEmpty { Text("No data yet").foregroundStyle(.secondary) }
                ForEach(store.openAI) { UsageRow(window: $0) }
                Text(store.openAIStatus).font(.caption).foregroundStyle(.secondary)
                HStack {
                    if store.isOpenAIConnected {
                        Button("Refresh") { store.refreshOpenAI() }
                        Button("Disconnect") { store.disconnectOpenAI() }
                    } else {
                        Button("Connect") { store.connectOpenAI() }
                    }
                }
                
            }
            Divider()
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) { Image(nsImage: NSWorkspace.shared.icon(forFile: "/Applications/Claude.app")).resizable().frame(width: 18, height: 18); Text("Claude Code").font(.subheadline.weight(.semibold)) }
                if store.claude.isEmpty { Text("No data yet").foregroundStyle(.secondary) }
                ForEach(store.claude) { UsageRow(window: $0) }
                Text(store.claudeStatus).font(.caption).foregroundStyle(.secondary)
                if store.claudeEnabled {
                    Button("Remove Claude Code bridge") { store.removeClaudeBridge() }
                } else {
                    Button("Install Claude Code bridge") { store.installClaudeBridge() }
                }
                Text("Updates when Claude Code sends status data. Existing status lines are not replaced.").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(width: 340)
        .onAppear { store.startClaudeMonitor() }
    }
}

struct UsageRow: View {
    let window: UsageWindow
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(window.name)
                Spacer()
                Text("\(Int(window.remaining.rounded()))% left").monospacedDigit().fontWeight(.semibold)
            }
            ProgressView(value: window.remaining, total: 100)
            if let reset = window.reset { Text("Resets " + reset.formatted(date: .abbreviated, time: .shortened)).font(.caption2).foregroundStyle(.secondary) }
        }
    }
}

@MainActor extension UsageStore {
    var alertsEnabled: Bool { UserDefaults.standard.bool(forKey: "alertsEnabled") }
    func enableAlerts() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                UserDefaults.standard.set(granted, forKey: "alertsEnabled")
                self.objectWillChange.send()
                if granted { self.checkLowUsage("ChatGPT / Codex", windows: self.openAI) }
            }
        }
    }
    func disableAlerts() {
        UserDefaults.standard.set(false, forKey: "alertsEnabled")
        objectWillChange.send()
    }
    func checkLowUsage(_ service: String, windows: [UsageWindow]) {
        guard alertsEnabled else { return }
        let defaults = UserDefaults.standard
        for window in windows {
            let key = "low." + service + "." + window.name
            if window.remaining > 20 { defaults.removeObject(forKey: key); continue }
            let token = String(window.reset?.timeIntervalSince1970 ?? 0)
            guard defaults.string(forKey: key) != token else { continue }
            defaults.set(token, forKey: key)
            let content = UNMutableNotificationContent()
            content.title = "Usage is running low"
            content.body = "\(service) \(window.name): \(Int(window.remaining.rounded()))% remaining"
            content.sound = .default
            let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            UNUserNotificationCenter.current().add(request)
        }
    }
}

            
