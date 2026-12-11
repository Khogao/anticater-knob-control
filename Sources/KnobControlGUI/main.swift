import AppKit
import SwiftUI
import IOKit.hid
import AudioToolbox
import CoreBluetooth
import ServiceManagement

private let vendorID = 0x05ac
private let productID = 0x022c

private enum KnobInput: String, CaseIterable, Identifiable, Codable {
    case rotateLeft = "rotate_left"
    case rotateRight = "rotate_right"
    case press = "press"
    case pressRotateLeft = "press_rotate_left"
    case pressRotateRight = "press_rotate_right"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .rotateLeft: return "Rotate left"
        case .rotateRight: return "Rotate right"
        case .press: return "Press"
        case .pressRotateLeft: return "Hold + rotate left"
        case .pressRotateRight: return "Hold + rotate right"
        }
    }
}

private enum ModifierMode: String, CaseIterable, Identifiable, Codable {
    case none
    case command
    case shift
    case option
    case control
    case commandShift = "command_shift"
    case commandOption = "command_option"
    case commandControl = "command_control"
    case shiftOption = "shift_option"
    case shiftControl = "shift_control"
    case optionControl = "option_control"
    case commandShiftOption = "command_shift_option"
    case commandShiftControl = "command_shift_control"
    case commandOptionControl = "command_option_control"
    case shiftOptionControl = "shift_option_control"
    case commandShiftOptionControl = "command_shift_option_control"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: return "No modifier"
        case .command: return "⌘ Command"
        case .shift: return "⇧ Shift"
        case .option: return "⌥ Option"
        case .control: return "⌃ Control"
        case .commandShift: return "⌘⇧ Command + Shift"
        case .commandOption: return "⌘⌥ Command + Option"
        case .commandControl: return "⌘⌃ Command + Control"
        case .shiftOption: return "⇧⌥ Shift + Option"
        case .shiftControl: return "⇧⌃ Shift + Control"
        case .optionControl: return "⌥⌃ Option + Control"
        case .commandShiftOption: return "⌘⇧⌥ Command + Shift + Option"
        case .commandShiftControl: return "⌘⇧⌃ Command + Shift + Control"
        case .commandOptionControl: return "⌘⌥⌃ Command + Option + Control"
        case .shiftOptionControl: return "⇧⌥⌃ Shift + Option + Control"
        case .commandShiftOptionControl: return "⌘⇧⌥⌃ All modifiers"
        }
    }

    var compactTitle: String {
        switch self {
        case .none: return ""
        case .command: return "⌘"
        case .shift: return "⇧"
        case .option: return "⌥"
        case .control: return "⌃"
        case .commandShift: return "⌘⇧"
        case .commandOption: return "⌘⌥"
        case .commandControl: return "⌘⌃"
        case .shiftOption: return "⇧⌥"
        case .shiftControl: return "⇧⌃"
        case .optionControl: return "⌥⌃"
        case .commandShiftOption: return "⌘⇧⌥"
        case .commandShiftControl: return "⌘⇧⌃"
        case .commandOptionControl: return "⌘⌥⌃"
        case .shiftOptionControl: return "⇧⌥⌃"
        case .commandShiftOptionControl: return "⌘⇧⌥⌃"
        }
    }

    func mappingKey(for input: KnobInput) -> String {
        self == .none ? input.rawValue : "\(rawValue)+\(input.rawValue)"
    }

    func gestureTitle(for input: KnobInput) -> String {
        let base = "\(gestureSymbol(input)) \(input.title)"
        guard self != .none else { return base }
        return "\(compactTitle) + \(base)"
    }

    static func current(ignoringShift: Bool = false) -> ModifierMode {
        let flags = CGEventSource.flagsState(.combinedSessionState)
        var parts: [String] = []
        if flags.contains(.maskCommand) { parts.append("command") }
        if flags.contains(.maskShift), !ignoringShift { parts.append("shift") }
        if flags.contains(.maskAlternate) { parts.append("option") }
        if flags.contains(.maskControl) { parts.append("control") }
        guard !parts.isEmpty else { return .none }
        return allCases.first { $0.rawValue == parts.joined(separator: "_") } ?? .none
    }
}

private enum ActionType: String, CaseIterable, Identifiable, Codable {
    case shortcut
    case key
    case mouse
    case scroll
    case shell
    case noop

    var id: String { rawValue }

    var title: String {
        switch self {
        case .shortcut: return "Shortcut"
        case .key: return "Key"
        case .mouse: return "Mouse"
        case .scroll: return "Scroll"
        case .shell: return "Shell"
        case .noop: return "No action"
        }
    }
}

private enum ActionTemplate: String, CaseIterable, Identifiable {
    case global
    case browser
    case zoom
    case undo
    case desktops
    case reader
    case word
    case excel
    case powerpoint
    case coding
    case media
    case design
    case editing

    var id: String { rawValue }

    var title: String {
        switch self {
        case .global: return "Global"
        case .zoom: return "Zoom"
        case .undo: return "Undo"
        case .desktops: return "Desktops"
        case .reader: return "Reader"
        case .word: return "Word"
        case .excel: return "Excel"
        case .powerpoint: return "PowerPoint"
        case .browser: return "Browser"
        case .coding: return "Code"
        case .media: return "Media"
        case .design: return "Design"
        case .editing: return "Video"
        }
    }

    var subtitle: String {
        switch self {
        case .global: return "Volume, play/pause, screen brightness on press + rotate"
        case .zoom: return "Zoom out/in, press for actual size, volume on press + rotate"
        case .undo: return "Undo/redo like a time dial, press to save, volume on press + rotate"
        case .desktops: return "Desktop to desktop, press for Mission Control, the app's windows on press + rotate"
        case .reader: return "Scroll, press for next page, top/bottom on press + rotate"
        case .word: return "Scroll, press to save, font size on press + rotate"
        case .excel: return "Row up/down, press to save, previous/next sheet on press + rotate"
        case .powerpoint: return "Previous/next slide, press to play from this slide, volume on press + rotate"
        case .browser: return "Volume, play/pause, previous/next tab on press + rotate"
        case .coding: return "Editor switching, command palette, problem navigation"
        case .media: return "Volume, play/pause, previous/next track"
        case .design: return "Brush size, hardness, brush tool"
        case .editing: return "Frame step, play/pause, big step"
        }
    }
}

// A key of "apps" is a bundle ID, or "bundle ID|text" for a profile used only
// while the front window's title contains text (a browser tab: the window is
// titled after its tab). Same form as the Windows app's "exe|text".
private struct MappingConfig: Codable {
    var global: [String: ActionConfig]
    var apps: [String: [String: ActionConfig]]
    var light: LightConfig? = nil

    init(global: [String: ActionConfig], apps: [String: [String: ActionConfig]], light: LightConfig? = nil) {
        self.global = global
        self.apps = apps
        self.light = light
    }

    // A "light" section that cannot be read is dropped, not an error: a
    // config that fails to load is replaced by the defaults, mappings and all.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        global = try container.decode([String: ActionConfig].self, forKey: .global)
        apps = try container.decode([String: [String: ActionConfig]].self, forKey: .apps)
        light = try? container.decodeIfPresent(LightConfig.self, forKey: .light)
    }
}

// The knob's light following the app in front. Off unless "auto" is set.
private struct LightConfig: Codable, Equatable {
    var auto = false
    // Apps without a colour in "apps" get one made from their name; when off
    // they get the colour of the Global default profile.
    var guess = true
    // Seconds an app has to stay in front before its colour is sent. Each
    // send may be a write to the knob's flash memory, so quick app switches
    // are not followed. The default is a guess, not a measured value.
    var delay = 2.0
    // Two more brakes on automatic sends, for a colour that keeps changing by
    // itself (a tab whose title blinks): seconds between two sends, and sends
    // per hour. Both defaults are guesses too.
    var minInterval = 10.0
    var maxPerHour = 60
    // Profile key (see MappingConfig) to RRGGBB or "off".
    var apps: [String: String] = [:]

    init() {}

    // A missing or mistyped field keeps its default.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        auto = (try? container.decodeIfPresent(Bool.self, forKey: .auto)) ?? false
        guess = (try? container.decodeIfPresent(Bool.self, forKey: .guess)) ?? true
        delay = (try? container.decodeIfPresent(Double.self, forKey: .delay)) ?? 2.0
        minInterval = (try? container.decodeIfPresent(Double.self, forKey: .minInterval)) ?? 10.0
        maxPerHour = (try? container.decodeIfPresent(Int.self, forKey: .maxPerHour)) ?? 60
        apps = (try? container.decodeIfPresent([String: String].self, forKey: .apps)) ?? [:]
    }

    var clampedDelay: Double { min(30, max(1, delay)) }
    var clampedMinInterval: Double { min(600, max(5, minInterval)) }
    var clampedMaxPerHour: Int { min(600, max(1, maxPerHour)) }
}

private func profileKeyParts(_ key: String) -> (bundleID: String, text: String?) {
    guard let bar = key.firstIndex(of: "|") else { return (key, nil) }
    return (String(key[..<bar]), String(key[key.index(after: bar)...]).trimmingCharacters(in: .whitespaces))
}

// The key that applies to an app and its front window's title: the title rule
// with the longest matching text, otherwise the plain bundle ID if present.
// titleRulesOnly leaves the plain key out.
private func matchingProfileKey<Keys: Sequence>(in keys: Keys, bundleID: String, title: String?, titleRulesOnly: Bool = false) -> String? where Keys.Element == String {
    let lowerTitle = title?.lowercased() ?? ""
    var best: String?
    var bestScore = -1
    for key in keys {
        let parts = profileKeyParts(key)
        guard parts.bundleID == bundleID else { continue }
        var score = 0
        if let text = parts.text {
            let wanted = text.lowercased()
            guard !wanted.isEmpty, lowerTitle.contains(wanted) else { continue }
            score = 1 + wanted.count
        } else if titleRulesOnly {
            continue
        }
        if score > bestScore || (score == bestScore && key < (best ?? key)) {
            best = key
            bestScore = score
        }
    }
    return best
}

// Title of an app's focused window, through Accessibility (which the app
// already needs). nil when it cannot be read.
// The answer is reused for 0.3 s: turning the knob gives many events a second,
// and each read is two round trips to the other app. Main thread only.
private var frontWindowTitleCache: (pid: pid_t, at: Date, title: String?)?

private func frontWindowTitle(pid: pid_t) -> String? {
    if let cached = frontWindowTitleCache, cached.pid == pid, abs(cached.at.timeIntervalSinceNow) < 0.3 {
        return cached.title
    }
    let title = readFrontWindowTitle(pid: pid)
    frontWindowTitleCache = (pid, Date(), title)
    return title
}

private func readFrontWindowTitle(pid: pid_t) -> String? {
    // A hung app must not hang the knob: a quarter of a second per call, set
    // on each element since the timeout belongs to the element.
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.25)
    var focused: CFTypeRef?
    guard AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &focused) == .success,
          let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() else { return nil }
    let window = focused as! AXUIElement
    AXUIElementSetMessagingTimeout(window, 0.25)
    var title: CFTypeRef?
    guard AXUIElementCopyAttributeValue(window, kAXTitleAttribute as CFString, &title) == .success else { return nil }
    return title as? String
}

private struct ActionConfig: Codable, Equatable {
    var type: String
    var description: String?
    var keys: [String]?
    var button: String?
    var clicks: Int?
    var dx: Int?
    var dy: Int?
    var command: String?

    static func empty() -> ActionConfig {
        ActionConfig(type: "noop", description: "", keys: [], button: "left", clicks: 1, dx: 0, dy: 0, command: "")
    }

    var isConfiguredAction: Bool {
        switch type {
        case "shortcut", "key":
            return !(keys ?? []).isEmpty
        case "mouse":
            return (clicks ?? 0) > 0
        case "scroll":
            return (dx ?? 0) != 0 || (dy ?? 0) != 0
        case "shell":
            return command?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
        default:
            return false
        }
    }
}

private struct AppInfo: Identifiable, Hashable {
    let bundleID: String
    let name: String
    let path: String
    let isRunning: Bool

    var id: String { bundleID }
}

private enum ProfileID: Hashable {
    case global
    case app(String)
}

private struct AppContext {
    let name: String
    let bundleID: String
    var windowTitle: String? = nil // read only when the app has title rules
}

private struct ActionResolution {
    let action: ActionConfig?
    let source: String
}

private struct PendingPressAction {
    let date: Date
    let app: AppContext
    let resolution: ActionResolution
}

@MainActor
private final class AppCatalog: ObservableObject {
    @Published var apps: [AppInfo] = []
    @Published var query = ""
    @Published var status = "Not scanned"

    var filteredApps: [AppInfo] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else {
            return apps
        }

        return apps.filter {
            $0.name.lowercased().contains(trimmed)
                || $0.bundleID.lowercased().contains(trimmed)
                || $0.path.lowercased().contains(trimmed)
        }
    }

    func app(bundleID: String) -> AppInfo? {
        apps.first { $0.bundleID == bundleID }
            ?? appInfoFromBundleID(bundleID)
    }

    func refresh() {
        let running = runningApps()
        var byBundleID = running

        for url in installedAppURLs() {
            guard let bundle = Bundle(url: url),
                  let bundleID = bundle.bundleIdentifier,
                  isVisibleApplication(bundle: bundle) else {
                continue
            }

            if byBundleID[bundleID] == nil {
                byBundleID[bundleID] = AppInfo(
                    bundleID: bundleID,
                    name: appName(bundle: bundle, url: url),
                    path: url.path,
                    isRunning: false
                )
            }
        }

        apps = byBundleID.values.sorted {
            if $0.isRunning != $1.isRunning {
                return $0.isRunning && !$1.isRunning
            }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        status = "Found \(apps.count) apps"
    }

    private func runningApps() -> [String: AppInfo] {
        var result: [String: AppInfo] = [:]
        for app in NSWorkspace.shared.runningApplications {
            guard app.activationPolicy == .regular,
                  let bundleID = app.bundleIdentifier else {
                continue
            }

            result[bundleID] = AppInfo(
                bundleID: bundleID,
                name: app.localizedName ?? bundleID,
                path: app.bundleURL?.path ?? "",
                isRunning: true
            )
        }
        return result
    }

    private func installedAppURLs() -> [URL] {
        let fm = FileManager.default
        var roots = [
            URL(fileURLWithPath: "/Applications"),
            URL(fileURLWithPath: "/System/Applications"),
            URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Applications")
        ]

        roots.append(contentsOf: mountedApplicationRoots())

        let keys: [URLResourceKey] = [.isDirectoryKey, .isPackageKey]
        var urls: [URL] = []

        for root in roots where fm.fileExists(atPath: root.path) {
            guard let enumerator = fm.enumerator(
                at: root,
                includingPropertiesForKeys: keys,
                options: [.skipsHiddenFiles]
            ) else {
                continue
            }

            for case let url as URL in enumerator {
                if url.pathExtension == "app" {
                    urls.append(url)
                    enumerator.skipDescendants()
                }
            }
        }

        return urls
    }

    private func mountedApplicationRoots() -> [URL] {
        let volumes = URL(fileURLWithPath: "/Volumes")
        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: volumes,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        return entries.map { $0.appendingPathComponent("Applications") }
    }
}

@MainActor
private final class ConfigStore: ObservableObject {
    @Published var config: MappingConfig
    @Published var selectedProfile: ProfileID = .global
    @Published var status = ""

    let projectRoot: URL
    let configURL: URL
    private let legacyConfigURL: URL

    init() {
        projectRoot = findProjectRoot()
        configURL = userConfigURL()
        legacyConfigURL = projectRoot.appendingPathComponent("config/app-mapping.json")

        do {
            let url = Self.initialConfigURL(
                configURL: configURL,
                legacyConfigURL: legacyConfigURL,
                projectRoot: projectRoot
            )
            let data = try Data(contentsOf: url)
            config = try JSONDecoder().decode(MappingConfig.self, from: data)
            if url != configURL {
                save(silent: true)
                status = "Migrated config to \(configURL.path)"
            } else {
                status = "Loaded local config: \(configURL.path)"
            }
        } catch {
            config = MappingConfig(global: globalDefaultActions(), apps: [:])
            save(silent: true)
            status = "Config load failed; created a local config: \(configURL.path)"
        }
    }

    var sortedAppIDs: [String] {
        config.apps.keys.sorted()
    }

    // Plain app profiles only: a title rule is not something to lock to.
    var configuredAppIDsWithActions: [String] {
        config.apps.keys
            .filter { bundleID in
                profileKeyParts(bundleID).text == nil
                    && config.apps[bundleID]?.values.contains { $0.isConfiguredAction } == true
            }
            .sorted()
    }

    // Whether the app has anything of its own: a profile, or a title rule,
    // with at least one action.
    func hasConfiguredProfile(bundleID: String) -> Bool {
        config.apps.contains { key, actions in
            profileKeyParts(key).bundleID == bundleID && actions.values.contains { $0.isConfiguredAction }
        }
    }

    // Whether the front window's title is needed for this app at all.
    func hasTitleRules(bundleID: String) -> Bool {
        let prefix = bundleID + "|"
        return config.apps.keys.contains { $0.hasPrefix(prefix) }
            || config.light?.apps.keys.contains { $0.hasPrefix(prefix) } == true
    }

    func addTitleRule(bundleID: String, text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains("|") else {
            status = "A title rule needs some text, without |"
            return
        }
        addApp(bundleID: "\(bundleID)|\(trimmed)")
    }

    func title(for profile: ProfileID) -> String {
        switch profile {
        case .global:
            return "Global default"
        case .app(let bundleID):
            return bundleID
        }
    }

    func actionBinding(_ input: KnobInput, modifierMode: ModifierMode) -> Binding<ActionConfig> {
        let key = modifierMode.mappingKey(for: input)
        return Binding(
            get: {
                switch self.selectedProfile {
                case .global:
                    return self.config.global[key] ?? ActionConfig.empty()
                case .app(let bundleID):
                    // What is unset shows what would run instead; for a title
                    // rule that is the app's own profile first.
                    let parts = profileKeyParts(bundleID)
                    return self.config.apps[bundleID]?[key]
                        ?? (parts.text == nil ? nil : self.config.apps[parts.bundleID]?[key])
                        ?? self.config.global[key]
                        ?? ActionConfig.empty()
                }
            },
            set: { newValue in
                switch self.selectedProfile {
                case .global:
                    self.config.global[key] = newValue
                case .app(let bundleID):
                    var appActions = self.config.apps[bundleID] ?? [:]
                    appActions[key] = newValue
                    self.config.apps[bundleID] = appActions
                }
                self.save(silent: true)
            }
        )
    }

    func addApp(_ app: AppInfo) {
        addApp(bundleID: app.bundleID)
    }

    func addApp(bundleID: String) {
        let trimmed = bundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if config.apps[trimmed] == nil {
            // A new app starts as a copy of Global default, so the knob keeps
            // working in it until its own actions are set.
            config.apps[trimmed] = config.global
        }
        selectedProfile = .app(trimmed)
        status = "Added \(trimmed)"
        save(silent: true)
    }

    func addCurrentApp(template: ActionTemplate? = nil, modifierMode: ModifierMode = .none) {
        guard let app = NSWorkspace.shared.frontmostApplication,
              let bundleID = app.bundleIdentifier else {
            status = "No frontmost app found"
            return
        }

        addApp(bundleID: bundleID)
        if let template {
            applyTemplate(template, modifierMode: modifierMode)
        }
    }

    func applyTemplate(_ template: ActionTemplate, modifierMode: ModifierMode = .none) {
        let actions = templateActions(template)
        let modeSuffix = modifierMode == .none ? "" : " (\(modifierMode.title))"
        switch selectedProfile {
        case .global:
            if modifierMode == .none {
                config.global = actions
            } else {
                config.global = merging(actions, into: config.global, modifierMode: modifierMode)
            }
            status = "Applied template '\(template.title)' to Global default\(modeSuffix)"
        case .app(let bundleID):
            if modifierMode == .none {
                config.apps[bundleID] = actions
            } else {
                var appActions = config.apps[bundleID] ?? config.global
                appActions = merging(actions, into: appActions, modifierMode: modifierMode)
                config.apps[bundleID] = appActions
            }
            status = "Applied template '\(template.title)'\(modeSuffix)"
        }
        save(silent: true)
    }

    func restoreGlobalMediaDefault() {
        config.global = globalDefaultActions()
        status = "Restored global volume default"
        save(silent: true)
    }

    func deleteSelectedApp() {
        guard case .app(let bundleID) = selectedProfile else { return }
        config.apps.removeValue(forKey: bundleID)
        config.light?.apps.removeValue(forKey: bundleID) // its colour has no row left to clear it from
        selectedProfile = .global
        status = "Deleted \(bundleID)"
        save(silent: true)
    }

    func reload() {
        do {
            let data = try Data(contentsOf: configURL)
            config = try JSONDecoder().decode(MappingConfig.self, from: data)
            status = "Reloaded local config: \(configURL.path)"
        } catch {
            status = "Reload failed: \(error.localizedDescription)"
        }
    }

    func save(silent: Bool = false) {
        do {
            try FileManager.default.createDirectory(
                at: configURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            let data = try encoder.encode(config)
            try data.write(to: configURL)
            if !silent {
                status = "Saved local config: \(configURL.path)"
            }
        } catch {
            if !silent {
                status = "Save failed: \(error.localizedDescription)"
            }
        }
    }

    private static func initialConfigURL(configURL: URL, legacyConfigURL: URL, projectRoot: URL) -> URL {
        let exampleURL = projectRoot.appendingPathComponent("config/app-mapping.example.json")
        let fm = FileManager.default
        if fm.fileExists(atPath: configURL.path) {
            return configURL
        }
        if fm.fileExists(atPath: legacyConfigURL.path) {
            return legacyConfigURL
        }
        return exampleURL
    }

    func action(for input: KnobInput, modifierMode: ModifierMode, activeBundleID: String, activeAppName: String, lockedBundleID: String?, windowTitle: String? = nil) -> ActionResolution {
        if let lockedBundleID, lockedBundleID == activeBundleID {
            // A title rule first, for the gestures it sets; its other
            // gestures go on to the app's own profile.
            if let key = matchingProfileKey(in: config.apps.keys, bundleID: activeBundleID, title: windowTitle, titleRulesOnly: true),
               let ruleActions = config.apps[key] {
                let text = profileKeyParts(key).text ?? ""
                if let action = ruleActions[modifierMode.mappingKey(for: input)], modifierMode != .none, action.isConfiguredAction {
                    return ActionResolution(action: action, source: "\(activeAppName) “\(text)” · \(modifierMode.compactTitle)")
                }
                if let action = ruleActions[input.rawValue], action.isConfiguredAction {
                    return ActionResolution(action: action, source: "\(activeAppName) “\(text)”")
                }
            }
            if let appActions = config.apps[activeBundleID] {
                if let action = appActions[modifierMode.mappingKey(for: input)], modifierMode != .none {
                    return ActionResolution(action: action, source: "\(activeAppName) mapping · \(modifierMode.compactTitle)")
                }
                if let action = appActions[input.rawValue] {
                    return ActionResolution(action: action, source: "\(activeAppName) mapping")
                }
            }
            if let action = config.global[modifierMode.mappingKey(for: input)], modifierMode != .none {
                return ActionResolution(action: action, source: "Global default · \(modifierMode.compactTitle)")
            }
            return ActionResolution(action: config.global[input.rawValue], source: "Global default")
        }

        if let action = config.global[modifierMode.mappingKey(for: input)], modifierMode != .none {
            return ActionResolution(action: action, source: "Global default · \(modifierMode.compactTitle)")
        }
        return ActionResolution(action: config.global[input.rawValue], source: "Global default")
    }

    private func merging(_ source: [String: ActionConfig], into target: [String: ActionConfig], modifierMode: ModifierMode) -> [String: ActionConfig] {
        var result = target
        for input in KnobInput.allCases {
            result[modifierMode.mappingKey(for: input)] = source[input.rawValue] ?? ActionConfig.empty()
        }
        return result
    }
}

@MainActor
private final class FrontmostAppModel: ObservableObject {
    @Published var name = "unknown"
    @Published var bundleID = "unknown"

    private var timer: Timer?

    func start() {
        update()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.update() }
        }
    }

    private func update() {
        let app = NSWorkspace.shared.frontmostApplication
        name = app?.localizedName ?? "unknown"
        bundleID = app?.bundleIdentifier ?? "unknown"
    }
}

@MainActor
private final class KnobService: ObservableObject {
    @Published var isRunning = false
    @Published var deviceStatus = "Not started"
    @Published var lastEvent = "No events yet"
    @Published private(set) var lockedBundleID: String?
    @Published private(set) var lockedAppName: String?
    @Published private(set) var inputCounts: [KnobInput: Int] = [:]
    @Published private(set) var lastInput: KnobInput?
    @Published private(set) var lastModifierMode: ModifierMode = .none
    @Published private(set) var pressSequenceCount = 0
    @Published private(set) var rawEventCount = 0
    @Published private(set) var decodedEventCount = 0
    @Published private(set) var ignoredEventCount = 0
    @Published private(set) var lastRawEvent = "No HID input yet"
    @Published private(set) var recentRawEvents: [String] = []
    @Published private(set) var inputAccessStatus = "Input Monitoring: not checked"
    @Published private(set) var accessibilityStatus = "Accessibility: not checked"

    // When on, each app's mapping applies as soon as that app is frontmost and a
    // press acts immediately; the triple-press lock is not used.
    @Published var autoSwitch: Bool = UserDefaults.standard.object(forKey: "autoSwitch") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(autoSwitch, forKey: "autoSwitch")
            flushPendingPressActions()
            lastEvent = autoSwitch ? "\(clock()) Auto-switch on" : "\(clock()) Auto-switch off"
        }
    }

    private let triplePressGap: TimeInterval = 0.55
    private var manager: IOHIDManager?
    private weak var store: ConfigStore?
    private var pendingPressActions: [PendingPressAction] = []
    private var pendingPressWorkItem: DispatchWorkItem?
    private var pendingPressTargetApp: AppContext?
    private var lastExternalApp: AppContext?
    private var listenMode = "Not listening"
    private var connectedDeviceName: String?
    private var hidOpenStatus = "HID manager not opened yet"

    var lockModeTitle: String {
        if autoSwitch {
            return "Auto (frontmost app)"
        }
        if let lockedAppName {
            return "Locked to \(lockedAppName)"
        }
        return "Global default"
    }

    func effectiveMappingTitle(frontmostBundleID: String, frontmostName: String) -> String {
        if isSelfApp(bundleID: frontmostBundleID) {
            return "Global default"
        }
        if autoSwitch {
            let hasMapping = store?.hasConfiguredProfile(bundleID: frontmostBundleID) == true
            return hasMapping ? "\(frontmostName) mapping" : "Global default"
        }
        guard let lockedBundleID else {
            return "Global default"
        }
        if lockedBundleID == frontmostBundleID {
            return "\(frontmostName) mapping"
        }
        return "Global default"
    }

    func toggle(store: ConfigStore) {
        isRunning ? stop() : start(store: store)
    }

    private var didStartAtLaunch = false

    // Called when the main window first appears. Once only, so reopening the
    // window after Stop listening does not start again; and only with Input
    // Monitoring already allowed: start() would otherwise ask for it before
    // the user has done anything.
    func startAtLaunch(store: ConfigStore) {
        guard !didStartAtLaunch else { return }
        didStartAtLaunch = true
        guard !isRunning, hasInputMonitoringAccess() else { return }
        start(store: store)
    }

    // Builds a manager matched to the knob with all callbacks registered and
    // scheduled on the main run loop. Not opened yet.
    private func makeManager() -> IOHIDManager {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))

        IOHIDManagerSetDeviceMatching(manager, [
            kIOHIDVendorIDKey: vendorID,
            kIOHIDProductIDKey: productID
        ] as CFDictionary)

        IOHIDManagerRegisterDeviceMatchingCallback(manager, { context, _, _, device in
            guard let context else { return }
            let service = Unmanaged<KnobService>.fromOpaque(context).takeUnretainedValue()
            Task { @MainActor in
                service.updateConnectedDevice(deviceName(device))
                // A reconnected knob comes back without the remap.
                if service.isRunning { KnobKeyRemap.apply() }
            }
        }, Unmanaged.passUnretained(self).toOpaque())

        IOHIDManagerRegisterDeviceRemovalCallback(manager, { context, _, _, _ in
            guard let context else { return }
            let service = Unmanaged<KnobService>.fromOpaque(context).takeUnretainedValue()
            Task { @MainActor in service.deviceStatus = "Device disconnected" }
        }, Unmanaged.passUnretained(self).toOpaque())

        IOHIDManagerRegisterInputValueCallback(manager, { context, _, _, value in
            guard let context else { return }
            let service = Unmanaged<KnobService>.fromOpaque(context).takeUnretainedValue()
            let element = IOHIDValueGetElement(value)
            let page = IOHIDElementGetUsagePage(element)
            let usage = IOHIDElementGetUsage(element)
            let intValue = IOHIDValueGetIntegerValue(value)
            let stamp = IOHIDValueGetTimeStamp(value)
            let input = knobInput(page: page, usage: usage, intValue: intValue, timestamp: stamp)
            // Set for an F13 press only; see knobPendingF13.
            let f13 = page == 0x0007 && usage == 0x0068 && intValue != 0 ? knobPendingF13?.direction : nil

            // The task runs after the rest of this report's values have been
            // delivered, so a Shift that follows F13 in the report is known.
            Task { @MainActor in
                var resolved = input
                if let f13 {
                    resolved = f13.left ? .pressRotateLeft : .pressRotateRight
                }
                service.recordHIDEvent(page: page, usage: usage, intValue: intValue, input: resolved)
                if let resolved {
                    service.handle(resolved, knobShift: f13?.left == true)
                }
            }
        }, Unmanaged.passUnretained(self).toOpaque())

        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        return manager
    }

    private func discard(_ manager: IOHIDManager) {
        IOHIDManagerUnscheduleFromRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
    }

    func start(store: ConfigStore) {
        guard !isRunning else { return }

        refreshInputAccessStatus()
        refreshAccessibilityStatus()
        guard hasInputMonitoringAccess() else {
            let granted = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
            refreshInputAccessStatus()
            deviceStatus = "Waiting for Input Monitoring permission"
            hidOpenStatus = "Not opened: Input Monitoring permission missing"
            lastEvent = granted
                ? "\(clock()) Input Monitoring allowed; start listening again"
                : "\(clock()) Allow Input Monitoring, then start listening"
            return
        }

        self.store = store
        knobShiftDown = false // a release missed while not listening must not stick
        knobPendingF13 = nil
        var manager = makeManager()
        self.manager = manager

        let seizedResult = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeSeizeDevice))
        if seizedResult == kIOReturnSuccess {
            listenMode = "Exclusive listening"
            deviceStatus = "Exclusive listening started"
        } else {
            // macOS only lets root seize keyboard-class devices, which is how
            // this knob enumerates over USB, the 2.4G dongle and Bluetooth.
            // Start over with a fresh manager: reopening the one whose seize
            // failed delivered no input at all.
            discard(manager)
            manager = makeManager()
            self.manager = manager
            let openResult = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
            guard openResult == kIOReturnSuccess else {
                discard(manager)
                deviceStatus = "Start failed: exclusive 0x\(hex(UInt32(bitPattern: seizedResult), width: 8)) / normal 0x\(hex(UInt32(bitPattern: openResult), width: 8))"
                hidOpenStatus = "Open failed: seize=0x\(hex(UInt32(bitPattern: seizedResult), width: 8)) normal=0x\(hex(UInt32(bitPattern: openResult), width: 8))"
                lastEvent = "Re-add Knob Console to Input Monitoring in System Settings"
                self.manager = nil
                return
            }
            listenMode = "Normal listening"
            KnobKeyRemap.apply()
            if NativeKeyBlocker.start() {
                deviceStatus = "Normal listening started; the knob's own volume keys are blocked"
            } else {
                deviceStatus = "Normal listening started; system volume may still respond (allow Accessibility)"
            }
        }
        hidOpenStatus = "\(listenMode): seize=0x\(hex(UInt32(bitPattern: seizedResult), width: 8))"

        if let devices = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice>, let first = devices.first {
            updateConnectedDevice(deviceName(first))
        }

        isRunning = true
        lastEvent = "\(clock()) Listening started"
    }

    func stop() {
        guard let manager else { return }
        flushPendingPressActions()
        NativeKeyBlocker.stop()
        KnobKeyRemap.clear()
        discard(manager)
        self.manager = nil
        isRunning = false
        listenMode = "Not listening"
        hidOpenStatus = "Stopped"
        deviceStatus = "Stopped"
        lastEvent = "\(clock()) Listening stopped"
    }

    func clearMappingLock(showOverlay: Bool = false) {
        lockedBundleID = nil
        lockedAppName = nil
        lastEvent = "\(clock()) Global default restored"
        if showOverlay {
            showMappingStateOverlay(
                title: "Global default restored",
                subtitle: "Using global volume default",
                systemImage: "lock.open.fill"
            )
        }
    }

    func selectMappingLock(bundleID: String, appName: String) {
        lockedBundleID = bundleID
        lockedAppName = appName
        lastEvent = "\(clock()) Mapping switched: \(appName)"
        showMappingStateOverlay(
            title: "Switched to \(appName)",
            subtitle: "App mapping ready",
            systemImage: "lock.fill"
        )
    }

    func inputCount(for input: KnobInput) -> Int {
        inputCounts[input, default: 0]
    }

    func resetInputCounters() {
        inputCounts = [:]
        lastInput = nil
        lastModifierMode = .none
        pressSequenceCount = 0
        rawEventCount = 0
        decodedEventCount = 0
        ignoredEventCount = 0
        lastRawEvent = "No HID input yet"
        recentRawEvents = []
        lastEvent = "\(clock()) Input counters cleared"
    }

    func copyDebugReport(store: ConfigStore, frontmost: FrontmostAppModel) {
        refreshInputAccessStatus()
        refreshAccessibilityStatus()
        let report = debugReport(store: store, frontmost: frontmost)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(report, forType: .string)
        lastEvent = "\(clock()) Diagnostic report copied"
    }

    func testSystemVolume() {
        let action = ActionConfig(
            type: "key",
            description: "Volume self-test",
            keys: ["volume_up"],
            button: nil,
            clicks: nil,
            dx: nil,
            dy: nil,
            command: nil
        )
        let result = ActionExecutor.run(action)
        let detail = result.detail ?? action.description ?? "Volume self-test"
        lastEvent = "\(clock()) Volume self-test / \(detail) / \(result.ok ? "ok" : "failed")"
        OverlayPresenter.shared.show(result.overlay ?? ActionOverlayPayload(
            title: result.ok ? "Volume self-test passed" : "Volume self-test failed",
            subtitle: detail,
            systemImage: result.ok ? "speaker.wave.2.fill" : "exclamationmark.triangle.fill",
            tint: result.ok ? .accentColor : .red,
            progress: nil,
            ok: result.ok
        ))
    }

    func requestInputMonitoringAccess() {
        let granted = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
        refreshInputAccessStatus()
        lastEvent = granted ? "\(clock()) Input Monitoring allowed" : "\(clock()) Input Monitoring requested; confirm in System Settings"
    }

    func openInputMonitoringSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
            lastEvent = "\(clock()) Input Monitoring settings opened"
        }
    }

    func requestAccessibilityAccess() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        let granted = AXIsProcessTrustedWithOptions(options)
        refreshAccessibilityStatus()
        lastEvent = granted ? "\(clock()) Accessibility allowed" : "\(clock()) Accessibility requested; confirm in System Settings"
    }

    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
            lastEvent = "\(clock()) Accessibility settings opened"
        }
    }

    // knobShift: the input was the knob's Shift + F13. That Shift is the knob's,
    // not the keyboard's, and must not select the Shift layer of the mappings.
    private func handle(_ input: KnobInput, knobShift: Bool = false) {
        guard let store else { return }
        let app = currentAppContext()
        let modifierMode = ModifierMode.current(ignoringShift: knobShift)
        rememberExternalApp(app)
        recordInput(input, modifierMode: modifierMode)

        if input == .press, modifierMode == .none, !autoSwitch {
            handlePress(app: app, store: store)
            return
        }

        let resolution = store.action(
            for: input,
            modifierMode: modifierMode,
            activeBundleID: app.bundleID,
            activeAppName: app.name,
            lockedBundleID: effectiveLockedBundleID(for: app),
            windowTitle: app.windowTitle
        )
        perform(input: input, modifierMode: modifierMode, app: app, resolution: resolution)
    }

    private func handlePress(app: AppContext, store: ConfigStore) {
        let now = Date()
        if let last = pendingPressActions.last,
           now.timeIntervalSince(last.date) > triplePressGap {
            flushPendingPressActions()
        }

        let targetApp = pendingPressTargetApp ?? lockTargetApp(for: app)
        pendingPressTargetApp = targetApp

        let resolution = store.action(
            for: .press,
            modifierMode: .none,
            activeBundleID: app.bundleID,
            activeAppName: app.name,
            lockedBundleID: effectiveLockedBundleID(for: app),
            windowTitle: app.windowTitle
        )
        pendingPressActions.append(PendingPressAction(date: now, app: app, resolution: resolution))
        pressSequenceCount = pendingPressActions.count

        if pendingPressActions.count >= 3 {
            cancelPendingPressWorkItem()
            pendingPressActions.removeAll()
            pressSequenceCount = 0
            pendingPressTargetApp = nil
            toggleMappingLock(for: targetApp)
            return
        }

        lastEvent = "\(clock()) press / \(targetApp.name) / waiting for triple press (\(pendingPressActions.count)/3)"
        OverlayPresenter.shared.show(ActionOverlayPayload(
            title: "Triple press \(pendingPressActions.count)/3",
            subtitle: "Target: \(targetApp.name)",
            systemImage: "hand.tap.fill",
            tint: .accentColor,
            progress: Double(pendingPressActions.count) / 3.0,
            ok: true
        ))
        schedulePendingPressFlush()
    }

    private func toggleMappingLock(for app: AppContext) {
        guard app.bundleID != "unknown" else {
            lastEvent = "\(clock()) triple press / no frontmost app found"
            OverlayPresenter.shared.show(ActionOverlayPayload(
                title: "Triple press failed",
                subtitle: "No frontmost app found",
                systemImage: "exclamationmark.triangle.fill",
                tint: .orange,
                progress: nil,
                ok: false
            ))
            return
        }
        guard !isSelfApp(bundleID: app.bundleID) else {
            lockedBundleID = nil
            lockedAppName = nil
            lastEvent = "\(clock()) triple press / console uses Global default"
            showMappingStateOverlay(
                title: "Global default restored",
                subtitle: "App lock is not used for the console",
                systemImage: "lock.open.fill"
            )
            return
        }

        if lockedBundleID == app.bundleID {
            lockedBundleID = nil
            lockedAppName = nil
            lastEvent = "\(clock()) triple press / Global default restored"
            showMappingStateOverlay(
                title: "Global default restored",
                subtitle: app.name,
                systemImage: "lock.open.fill"
            )
        } else {
            lockedBundleID = app.bundleID
            lockedAppName = app.name
            lastEvent = "\(clock()) triple press / locked to \(app.name)"
            showMappingStateOverlay(
                title: "Locked to \(app.name)",
                subtitle: "App mapping active",
                systemImage: "lock.fill"
            )
        }
    }

    private func showMappingStateOverlay(title: String, subtitle: String, systemImage: String) {
        OverlayPresenter.shared.show(ActionOverlayPayload(
            title: title,
            subtitle: subtitle,
            systemImage: systemImage,
            tint: .accentColor,
            progress: nil,
            ok: true
        ))
    }

    private func schedulePendingPressFlush() {
        cancelPendingPressWorkItem()
        let workItem = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                self?.flushPendingPressActions()
            }
        }
        pendingPressWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + triplePressGap, execute: workItem)
    }

    private func cancelPendingPressWorkItem() {
        pendingPressWorkItem?.cancel()
        pendingPressWorkItem = nil
    }

    private func flushPendingPressActions() {
        cancelPendingPressWorkItem()
        let actions = pendingPressActions
        pendingPressActions.removeAll()
        pendingPressTargetApp = nil
        pressSequenceCount = 0

        for pending in actions {
            perform(input: .press, modifierMode: .none, app: pending.app, resolution: pending.resolution)
        }
    }

    private func rememberExternalApp(_ app: AppContext) {
        guard app.bundleID != "unknown", !isSelfApp(bundleID: app.bundleID) else { return }
        lastExternalApp = app
    }

    private func lockTargetApp(for app: AppContext) -> AppContext {
        if app.bundleID != "unknown", !isSelfApp(bundleID: app.bundleID) {
            return app
        }
        return lastExternalApp ?? app
    }

    private func recordInput(_ input: KnobInput, modifierMode: ModifierMode) {
        inputCounts[input, default: 0] += 1
        lastInput = input
        lastModifierMode = modifierMode
    }

    private func recordHIDEvent(page: UInt32, usage: UInt32, intValue: Int, input: KnobInput?) {
        rawEventCount += 1
        if input != nil {
            decodedEventCount += 1
        } else {
            ignoredEventCount += 1
        }

        let decoded = input.map { " -> \($0.title)" } ?? ""
        lastRawEvent = "page=0x\(hex(page, width: 4)) usage=0x\(hex(usage, width: 4)) int=\(intValue)\(decoded)"
        recentRawEvents.append("\(clock()) \(lastRawEvent)")
        if recentRawEvents.count > 80 {
            recentRawEvents.removeFirst(recentRawEvents.count - 80)
        }
    }

    private func refreshInputAccessStatus() {
        let access = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)
        if access == kIOHIDAccessTypeGranted {
            inputAccessStatus = "Input Monitoring: allowed"
        } else if access == kIOHIDAccessTypeDenied {
            inputAccessStatus = "Input Monitoring: not allowed"
        } else {
            inputAccessStatus = "Input Monitoring: undetermined"
        }
    }

    private func hasInputMonitoringAccess() -> Bool {
        IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
    }

    private func debugReport(store: ConfigStore, frontmost: FrontmostAppModel) -> String {
        var lines: [String] = []
        let bundle = Bundle.main
        let officialApps = NSWorkspace.shared.runningApplications.filter {
            ($0.bundleIdentifier ?? "").lowercased() == "com.lqkj.keyboard.anticater"
                || ($0.localizedName ?? "").lowercased().contains("anticater")
        }

        lines.append("ANTICATER Knob Console diagnostic report")
        lines.append("Generated: \(Date())")
        lines.append("")
        lines.append("App")
        lines.append("- Name: \(bundle.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "unknown")")
        lines.append("- Bundle ID: \(bundle.bundleIdentifier ?? "unknown")")
        lines.append("- Version: \(bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown") (\(bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown"))")
        lines.append("- Path: \(bundle.bundlePath)")
        lines.append("")
        lines.append("Permissions / status")
        lines.append("- Input Monitoring: \(inputAccessStatus)")
        lines.append("- Accessibility: \(accessibilityStatus)")
        lines.append("- Listening: \(isRunning ? "yes" : "no")")
        lines.append("- Device status: \(deviceStatus)")
        lines.append("- HID open status: \(hidOpenStatus)")
        lines.append("- Connected device: \(connectedDeviceName ?? "none")")
        lines.append("- Last action: \(lastEvent)")
        lines.append("- Frontmost app: \(frontmost.name) / \(frontmost.bundleID)")
        lines.append("- Mapping mode: \(lockModeTitle)")
        lines.append("- Config file: \(store.configURL.path)")
        lines.append("- Open at login: \(LoginItem.shared.statusText)\(LoginItem.shared.note.isEmpty ? "" : " (\(LoginItem.shared.note))")")
        lines.append("")
        lines.append("Official ANTICATER")
        if officialApps.isEmpty {
            lines.append("- Official ANTICATER app is not running")
        } else {
            for app in officialApps {
                lines.append("- Running: pid=\(app.processIdentifier) name=\(app.localizedName ?? "unknown") bundle=\(app.bundleIdentifier ?? "unknown") path=\(app.bundleURL?.path ?? "unknown")")
            }
        }
        lines.append("")
        lines.append("Target device")
        lines.append("- Target VendorID: 0x\(hex(vendorID, width: 4))")
        lines.append("- Target ProductID: 0x\(hex(productID, width: 4))")
        lines.append("- System HID enumeration:")
        let devices = diagnosticHIDDevices()
        if devices.isEmpty {
            lines.append("  - No target or likely ANTICATER/CXKJ device enumerated")
        } else {
            lines.append(contentsOf: devices.map { "  - \($0)" })
        }
        lines.append("")
        lines.append("Knob light")
        lines.append("- \(KnobLight.shared.status)")
        lines.append("- Follow the app in front: \(store.config.light?.auto == true ? "on, after \(store.config.light?.clampedDelay ?? 0) s" : "off")")
        lines.append("- Sent automatically since the app started: \(KnobLightFollower.shared.sendCount), held back by the limits: \(KnobLightFollower.shared.heldBack)")
        lines.append("")
        lines.append("Input statistics")
        lines.append("- Raw events: \(rawEventCount)")
        lines.append("- Recognized: \(decodedEventCount)")
        lines.append("- Ignored: \(ignoredEventCount)")
        lines.append("- Last input: \(lastInput.map { lastModifierMode.gestureTitle(for: $0) } ?? "none")")
        lines.append("- Last HID: \(lastRawEvent)")
        for input in KnobInput.allCases {
            lines.append("- \(input.title): \(inputCounts[input, default: 0])")
        }
        lines.append("")
        lines.append("Recent raw HID events")
        if recentRawEvents.isEmpty {
            lines.append("- None")
        } else {
            lines.append(contentsOf: recentRawEvents.suffix(40).map { "- \($0)" })
        }
        lines.append("")
        lines.append("Troubleshooting")
        lines.append("- If the system HID enumeration has no 0x\(hex(vendorID, width: 4))/0x\(hex(productID, width: 4)), the paired device or its firmware/driver may use a different VID/PID.")
        lines.append("- If Input Monitoring is not allowed, the app sees the device but receives no input.")
        lines.append("- If raw events are counted but recognized is 0, send the recent raw HID events so the mapping can be added.")
        lines.append("- If the official ANTICATER app is running, quit it and try again.")
        return lines.joined(separator: "\n")
    }

    private func perform(input: KnobInput, modifierMode: ModifierMode, app: AppContext, resolution: ActionResolution) {
        let gestureTitle = modifierMode.gestureTitle(for: input)
        guard let action = resolution.action else {
            lastEvent = "\(clock()) \(gestureTitle) / \(app.name) / \(resolution.source) / no action"
            return
        }

        refreshAccessibilityStatus()
        if ActionExecutor.needsAccessibility(action), !AXIsProcessTrusted() {
            lastEvent = "\(clock()) \(gestureTitle) / \(app.name) / \(resolution.source) / Accessibility permission needed / failed"
            return
        }

        let result = ActionExecutor.run(action)
        let detail = result.detail ?? (action.description?.isEmpty == false ? action.description! : action.type)
        lastEvent = "\(clock()) \(gestureTitle) / \(app.name) / \(resolution.source) / \(detail) / \(result.ok ? "ok" : "failed")"
        let overlay = result.overlay ?? ActionOverlayPayload(
            title: result.ok ? detail : "Action failed",
            subtitle: "\(gestureTitle) · \(resolution.source)",
            systemImage: result.ok ? overlaySystemImage(for: input) : "exclamationmark.triangle.fill",
            tint: result.ok ? .accentColor : .red,
            progress: nil,
            ok: result.ok
        )
        if overlay.style == .macVolume {
            OverlayPresenter.shared.show(overlay)
        }
        if result.ok, let keys = action.keys, keys.count == 1,
           ["brightness_up", "brightness_down"].contains(keys[0].lowercased()) {
            BrightnessBezel.show(up: keys[0].lowercased() == "brightness_up")
        }
    }

    private func currentAppContext() -> AppContext {
        let app = NSWorkspace.shared.frontmostApplication
        var context = AppContext(
            name: app?.localizedName ?? "unknown",
            bundleID: app?.bundleIdentifier ?? "unknown"
        )
        if let app, store?.hasTitleRules(bundleID: context.bundleID) == true {
            context.windowTitle = frontWindowTitle(pid: app.processIdentifier)
        }
        return context
    }

    private func effectiveLockedBundleID(for app: AppContext) -> String? {
        if isSelfApp(bundleID: app.bundleID) {
            return nil
        }
        return autoSwitch ? app.bundleID : lockedBundleID
    }

    private func isSelfApp(bundleID: String) -> Bool {
        bundleID == Bundle.main.bundleIdentifier
    }

    private func updateConnectedDevice(_ name: String) {
        connectedDeviceName = name
        deviceStatus = "\(listenMode): \(name)"
    }

    private func refreshAccessibilityStatus() {
        accessibilityStatus = AXIsProcessTrusted() ? "Accessibility: allowed" : "Accessibility: not allowed"
    }
}

// On macOS 27 the knob's media keys no longer pass through a session event
// tap: macOS changes the volume itself, so NativeKeyBlocker cannot drop them
// and each detent moved the volume twice (the app's step and macOS's 1/16
// step). A UserKeyMapping on the knob alone turns them into F20 inside the HID
// event system, before macOS acts on them. The app still reads the raw
// consumer usages through IOHIDManager. Measured on macOS 27.2.1 over
// Bluetooth: one even 6% step per detent with the remap, two without.
// The mapping lasts until the knob reconnects, so it is applied again then,
// and removed when listening stops or the app quits so the knob keeps its own
// keys without the app.
enum KnobKeyRemap {
    private static let f20: UInt64 = 0x7_0000_006F
    // Consumer page usages: volume up / down, mute, play / pause,
    // brightness up / down.
    private static let usages: [UInt64] = [0xE9, 0xEA, 0xE2, 0xCD, 0x6F, 0x70]
    private static var quitObserver: NSObjectProtocol?

    static func apply() {
        let pairs = usages.map {
            "{\"HIDKeyboardModifierMappingSrc\":\(0xC_0000_0000 | $0),\"HIDKeyboardModifierMappingDst\":\(f20)}"
        }
        run(set: "{\"UserKeyMapping\":[\(pairs.joined(separator: ","))]}")
        if quitObserver == nil {
            quitObserver = NotificationCenter.default.addObserver(
                forName: NSApplication.willTerminateNotification, object: nil, queue: nil
            ) { _ in clear() }
        }
    }

    static func clear() {
        run(set: "{\"UserKeyMapping\":[]}")
    }

    private static func run(set json: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/hidutil")
        process.arguments = [
            "property", "--matching", "{\"VendorID\":\(vendorID),\"ProductID\":\(productID)}", "--set", json
        ]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
        } catch {}
    }
}

// Without a seize, macOS still acts on the knob's volume / mute / brightness
// keys. This drops those system-defined key events when one of the knob's own
// HID reports carries about the same timestamp, so only the mapped action
// runs. Keys from a real keyboard are held briefly and re-posted when no knob
// report claims them.
//
// The tap and a second, listen-only HID manager live on their own thread and
// compare the events' own timestamps: the main thread can lag by hundreds of
// milliseconds while actions run, which made arrival times useless.
private enum NativeKeyBlocker {
    static let ownEventTag: Int64 = 0x4B4E4F42 // "KNOB": events this app posts
    private static let matchWindow: UInt64 = 60_000_000 // ns between report and key
    private static let holdTime: TimeInterval = 0.05
    // NX_KEYTYPE_ sound up, sound down, brightness up, brightness down, mute, play
    private static let blockedKeyTypes: Set<Int> = [0, 1, 2, 3, 7, 16]

    private static var thread: Thread?
    private static var runLoop: CFRunLoop?
    private static var tap: CFMachPort?
    // The rest is only touched on the blocker thread.
    private static var reportTimes: [UInt64] = []
    private static var held: [(event: CGEvent, time: UInt64, heldAt: UInt64)] = []
    private static let timebase: mach_timebase_info_data_t = {
        var info = mach_timebase_info_data_t()
        mach_timebase_info(&info)
        return info
    }()

    static func start() -> Bool {
        guard thread == nil else { return true }
        // NX_SYSDEFINED for the media keys; key down / up for the knob's F13.
        let mask = (CGEventMask(1) << 14) | (CGEventMask(1) << CGEventType.keyDown.rawValue) | (CGEventMask(1) << CGEventType.keyUp.rawValue)
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, _ in NativeKeyBlocker.handle(type: type, event: event) },
            userInfo: nil
        ) else { return false }

        let ready = DispatchSemaphore(value: 0)
        let worker = Thread {
            guard let loop = CFRunLoopGetCurrent() else {
                ready.signal()
                return
            }
            runLoop = loop
            reportTimes.removeAll()
            held.removeAll()
            let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
            CFRunLoopAddSource(loop, source, .commonModes)

            let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
            IOHIDManagerSetDeviceMatching(manager, [
                kIOHIDVendorIDKey: vendorID,
                kIOHIDProductIDKey: productID
            ] as CFDictionary)
            IOHIDManagerRegisterInputValueCallback(manager, { _, _, _, value in
                NativeKeyBlocker.noteReport(machTime: IOHIDValueGetTimeStamp(value))
            }, nil)
            IOHIDManagerScheduleWithRunLoop(manager, loop, CFRunLoopMode.defaultMode.rawValue)
            IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))

            CGEvent.tapEnable(tap: port, enable: true)
            ready.signal()
            CFRunLoopRun()

            CGEvent.tapEnable(tap: port, enable: false)
            IOHIDManagerUnscheduleFromRunLoop(manager, loop, CFRunLoopMode.defaultMode.rawValue)
            IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone))
            CFRunLoopRemoveSource(loop, source, .commonModes)
            CFMachPortInvalidate(port)
        }
        worker.name = "NativeKeyBlocker"
        worker.qualityOfService = .userInteractive
        tap = port
        thread = worker
        worker.start()
        ready.wait()
        return true
    }

    static func stop() {
        guard thread != nil else { return }
        if let runLoop {
            CFRunLoopStop(runLoop)
        }
        thread = nil
        runLoop = nil
        tap = nil
    }

    private static func nanoseconds(machTime: UInt64) -> UInt64 {
        machTime * UInt64(timebase.numer) / UInt64(timebase.denom)
    }

    private static func noteReport(machTime: UInt64) {
        reportTimes.append(nanoseconds(machTime: machTime))
        if reportTimes.count > 64 {
            reportTimes.removeFirst(reportTimes.count - 64)
        }
    }

    private static func knobReported(near time: UInt64) -> Bool {
        reportTimes.contains { $0 > time ? $0 - time < matchWindow : time - $0 < matchWindow }
    }

    private static func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }
        if type == .keyDown || type == .keyUp {
            // F13 is a key no Mac keyboard has; the knob sends it for hold + turn
            // (see knobInput). Drop it so it reaches no other app.
            // F20 is what KnobKeyRemap turns the knob's media keys into.
            let keycode = event.getIntegerValueField(.keyboardEventKeycode)
            let isKnobKey = keycode == 0x69 || keycode == 0x5A // kVK_F13, kVK_F20
            return isKnobKey && event.getIntegerValueField(.eventSourceUserData) != ownEventTag ? nil : Unmanaged.passUnretained(event)
        }
        guard type.rawValue == 14,
              event.getIntegerValueField(.eventSourceUserData) != ownEventTag,
              let nsEvent = NSEvent(cgEvent: event),
              nsEvent.subtype.rawValue == 8,
              blockedKeyTypes.contains((nsEvent.data1 & 0xFFFF0000) >> 16)
        else {
            return Unmanaged.passUnretained(event)
        }
        let time = event.timestamp
        if knobReported(near: time) {
            return nil // the knob's own key
        }
        // Its report may not have been delivered yet: hold the key, then decide.
        guard let copy = event.copy(), let runLoop else {
            return Unmanaged.passUnretained(event)
        }
        held.append((copy, time, DispatchTime.now().uptimeNanoseconds))
        let timer = CFRunLoopTimerCreateWithHandler(kCFAllocatorDefault, CFAbsoluteTimeGetCurrent() + holdTime, 0, 0, 0) { _ in
            releaseHeld()
        }
        CFRunLoopAddTimer(runLoop, timer, .commonModes)
        return nil
    }

    private static func releaseHeld() {
        let now = DispatchTime.now().uptimeNanoseconds
        let minimumHold = UInt64(holdTime * 1_000_000_000) - 5_000_000
        var keep: [(event: CGEvent, time: UInt64, heldAt: UInt64)] = []
        for item in held {
            if now - item.heldAt < minimumHold {
                keep.append(item)
            } else if !knobReported(near: item.time) {
                // No knob report around it: a real keyboard key, pass it on.
                item.event.setIntegerValueField(.eventSourceUserData, value: ownEventTag)
                item.event.post(tap: .cgSessionEventTap)
            }
        }
        held = keep
    }
}

private let mainWindowID = "main"

// Reopens the main window when it has been closed; activating the app alone
// does not bring a closed window back.
private struct ShowConsoleButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Show console") {
            NSApp.setActivationPolicy(.regular)
            openWindow(id: mainWindowID)
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}

// Opening the app when the user logs in, as a macOS login item (it is listed
// under System Settings > General > Login Items, where it can also be removed).
@MainActor
private final class LoginItem: ObservableObject {
    static let shared = LoginItem()

    @Published private(set) var enabled = SMAppService.mainApp.status == .enabled
    @Published private(set) var note = ""

    var binding: Binding<Bool> {
        Binding(get: { self.enabled }, set: { self.set($0) })
    }

    var statusText: String {
        switch SMAppService.mainApp.status {
        case .enabled: return "on"
        case .requiresApproval: return "waiting for approval in System Settings > General > Login Items"
        case .notRegistered: return "off"
        case .notFound: return "not available for this copy of the app"
        @unknown default: return "unknown"
        }
    }

    private func set(_ on: Bool) {
        do {
            if on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            note = ""
        } catch {
            note = error.localizedDescription
        }
        enabled = SMAppService.mainApp.status == .enabled
    }
}

@main
private struct KnobControlApp: App {
    @ObservedObject private var loginItem = LoginItem.shared
    @StateObject private var store = ConfigStore()
    @StateObject private var frontmost = FrontmostAppModel()
    @StateObject private var knobService = KnobService()
    @StateObject private var appCatalog = AppCatalog()

    var body: some Scene {
        Window("Knob Console", id: mainWindowID) {
            ContentView()
                .environmentObject(store)
                .environmentObject(frontmost)
                .environmentObject(knobService)
                .environmentObject(appCatalog)
                .frame(minWidth: 980, minHeight: 640)
                .onAppear {
                    // In the Dock only while the console is open; closed, the
                    // app lives on in the menu bar alone.
                    NSApp.setActivationPolicy(.regular)
                    frontmost.start()
                    appCatalog.refresh()
                    KnobLightFollower.shared.start(store: store)
                    knobService.startAtLaunch(store: store)
                }
                .onDisappear {
                    NSApp.setActivationPolicy(.accessory)
                }
        }
        .windowStyle(.titleBar)

        MenuBarExtra {
            ShowConsoleButton()
            Button(knobService.isRunning ? "Stop listening" : "Start listening") {
                knobService.toggle(store: store)
            }

            Toggle("Auto-switch by frontmost app", isOn: $knobService.autoSwitch)
            Toggle("Open at login", isOn: loginItem.binding)

            Menu("Switch mapping") {
                Button {
                    knobService.clearMappingLock(showOverlay: true)
                } label: {
                    Label("Global default", systemImage: knobService.lockedBundleID == nil ? "checkmark.circle.fill" : "circle")
                }

                if store.configuredAppIDsWithActions.isEmpty {
                    Text("No configured apps")
                } else {
                    Divider()
                    ForEach(store.configuredAppIDsWithActions, id: \.self) { bundleID in
                        let info = appCatalog.app(bundleID: bundleID)
                        Button {
                            knobService.selectMappingLock(
                                bundleID: bundleID,
                                appName: info?.name ?? bundleID
                            )
                        } label: {
                            Label(
                                info?.name ?? bundleID,
                                systemImage: knobService.lockedBundleID == bundleID ? "checkmark.circle.fill" : "app"
                            )
                        }
                    }
                }
            }

            Divider()
            Text(knobService.deviceStatus)
            Text(knobService.inputAccessStatus)
            Text(knobService.accessibilityStatus)
            Text("Mapping mode: \(knobService.lockModeTitle)")
            Text(knobService.lastEvent)
            Divider()
            Button("Quit") {
                knobService.stop()
                NSApp.terminate(nil)
            }
        } label: {
            Image(nsImage: menuBarIcon)
                .accessibilityLabel("Knob Console")
        }
    }
}

// The menu bar icon: the knob mark of the app icon (assets/logo.svg), in its
// orange, without the dark tile. Drawn here so the app needs no image file.
private let menuBarIcon: NSImage = {
    let side: CGFloat = 18
    let image = NSImage(size: NSSize(width: side, height: side), flipped: true) { _ in
        // logo.svg coordinates: knob centre (512, 512), radius 290, slot from
        // (614, 453) to (716, 394), 76 wide.
        let scale = side / 620
        let point = { (x: CGFloat, y: CGFloat) in NSPoint(x: (x - 202) * scale, y: (y - 202) * scale) }
        let origin = point(222, 222)
        NSColor(srgbRed: 1, green: 0x91 / 255, blue: 0x24 / 255, alpha: 1).setFill()
        NSBezierPath(ovalIn: NSRect(x: origin.x, y: origin.y, width: 580 * scale, height: 580 * scale)).fill()

        // The slot is cut out, so the bar shows through it on any background.
        NSGraphicsContext.current?.compositingOperation = .destinationOut
        let slot = NSBezierPath()
        slot.move(to: point(614, 453))
        slot.line(to: point(716, 394))
        slot.lineWidth = 76 * scale
        slot.lineCapStyle = .round
        NSColor.black.setStroke()
        slot.stroke()
        return true
    }
    image.isTemplate = false
    return image
}()

private struct ContentView: View {
    @EnvironmentObject private var store: ConfigStore
    @EnvironmentObject private var frontmost: FrontmostAppModel
    @EnvironmentObject private var knobService: KnobService
    @EnvironmentObject private var appCatalog: AppCatalog
    @State private var newBundleID = ""
    @State private var selectedTemplate: ActionTemplate = .global
    @State private var selectedModifierMode: ModifierMode = .none
    @State private var newTitleText = ""
    @ObservedObject private var loginItem = LoginItem.shared
    // The sidebar width the user last dragged to, so a relaunch opens at it
    // instead of the default.
    @AppStorage("sidebarWidth") private var sidebarWidth: Double = 280

    var body: some View {
        NavigationSplitView {
            sidebar
                .background(GeometryReader { geometry in
                    Color.clear.onChange(of: geometry.size.width) { _, width in
                        // Below the minimum means collapsed or mid-layout.
                        if width >= 230 { sidebarWidth = width.rounded() }
                    }
                })
                .navigationSplitViewColumnWidth(min: 230, ideal: max(230, sidebarWidth), max: 600)
        } detail: {
            VStack(spacing: 0) {
                header
                Divider()
                editor
                Divider()
                footer
            }
        }
    }

    private var sidebar: some View {
        VStack(spacing: 12) {
            List(selection: $store.selectedProfile) {
                Section("Default") {
                    Text("Global default").tag(ProfileID.global)
                }

                Section("Apps") {
                    ForEach(store.sortedAppIDs, id: \.self) { bundleID in
                        ConfiguredAppRow(
                            info: appCatalog.app(bundleID: profileKeyParts(bundleID).bundleID),
                            fallbackBundleID: profileKeyParts(bundleID).bundleID,
                            titleText: profileKeyParts(bundleID).text
                        )
                        .tag(ProfileID.app(bundleID))
                    }
                }

                Section("Discovered apps") {
                    ForEach(appCatalog.filteredApps) { app in
                        Button {
                            store.addApp(app)
                        } label: {
                            DiscoveredAppRow(app: app, configured: store.config.apps[app.bundleID] != nil)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            VStack(spacing: 8) {
                TextField("Search apps", text: $appCatalog.query)
                    .textFieldStyle(.roundedBorder)
                HStack {
                    Button("Refresh") {
                        appCatalog.refresh()
                    }
                    Text(appCatalog.status)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                TextField("Enter a bundle ID manually", text: $newBundleID)
                    .textFieldStyle(.roundedBorder)
                HStack {
                    Button("Add") {
                        store.addApp(bundleID: newBundleID)
                        newBundleID = ""
                    }
                    Button("Add current app") {
                        store.addCurrentApp()
                    }
                }
                // A profile for one browser tab or document: used only while
                // the selected app's window title contains this text.
                TextField("Window title contains (e.g. YouTube)", text: $newTitleText)
                    .textFieldStyle(.roundedBorder)
                Button("Add title rule for selected app") {
                    if case .app(let key) = store.selectedProfile {
                        store.addTitleRule(bundleID: profileKeyParts(key).bundleID, text: newTitleText)
                        newTitleText = ""
                    }
                }
                .disabled(!isAppSelected || newTitleText.trimmingCharacters(in: .whitespaces).isEmpty)
                Button("Delete selected app", role: .destructive) {
                    store.deleteSelectedApp()
                }
                .disabled(!isAppSelected)
            }
            .padding([.horizontal, .bottom], 12)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(selectedProfileTitle)
                        .font(.title2.weight(.semibold))
                    Text("Frontmost app: \(frontmost.name)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button(knobService.isRunning ? "Stop listening" : "Start listening") {
                    knobService.toggle(store: store)
                }

                Button("Reload") {
                    store.reload()
                }

                Button("Save config") {
                    store.save()
                }
            }

            StatusDashboard(
                running: knobService.isRunning,
                deviceStatus: knobService.deviceStatus,
                frontmostName: frontmost.name,
                lockMode: knobService.lockModeTitle,
                effectiveMapping: knobService.effectiveMappingTitle(
                    frontmostBundleID: frontmost.bundleID,
                    frontmostName: frontmost.name
                ),
                inputAccessStatus: knobService.inputAccessStatus,
                accessibilityStatus: knobService.accessibilityStatus,
                inputCounts: knobService.inputCounts,
                lastInput: knobService.lastInput,
                lastModifierMode: knobService.lastModifierMode,
                pressSequenceCount: knobService.pressSequenceCount,
                rawEventCount: knobService.rawEventCount,
                decodedEventCount: knobService.decodedEventCount,
                ignoredEventCount: knobService.ignoredEventCount,
                lastRawEvent: knobService.lastRawEvent,
                lastEvent: knobService.lastEvent
            )

            templateBar
        }
        .padding(18)
    }

    private var templateBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text("Edit mode")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize()

                Picker("Modifier", selection: $selectedModifierMode) {
                    ForEach(ModifierMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .frame(width: 230)

                Text(selectedModifierMode == .none ? "Editing plain knob gestures" : "Editing \(selectedModifierMode.title) + knob gestures")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Spacer(minLength: 0)

                toolMenus
            }

            // One row when it fits, otherwise the buttons wrap onto a second row.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    templatePicker
                    templateButtons
                    Spacer(minLength: 0)
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        templatePicker
                        Spacer(minLength: 0)
                    }
                    HStack(spacing: 10) {
                        templateButtons
                        Spacer(minLength: 0)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var templatePicker: some View {
        Text("Quick templates")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .fixedSize()

        // Clicking a template applies it to the profile on screen; the filled
        // button is the template that profile's actions match (none once they
        // have been changed by hand). Before, the highlight was only a choice
        // waiting for "Apply" and read as if it were in force. Plain buttons,
        // not a segmented Picker: a Picker's selection binding is also set by
        // SwiftUI itself, and here a set writes the profile.
        HStack(spacing: 4) {
            ForEach(ActionTemplate.allCases) { template in
                let button = Button(template.title) {
                    selectedTemplate = template
                    store.applyTemplate(template, modifierMode: selectedModifierMode)
                }
                .help(template.subtitle)
                if appliedTemplate == template {
                    button.buttonStyle(.borderedProminent)
                } else {
                    button.buttonStyle(.bordered)
                }
            }
        }
        .fixedSize()

        Text(appliedTemplate?.subtitle ?? "Custom actions, no template")
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
    }

    private var appliedTemplate: ActionTemplate? {
        ActionTemplate.allCases.first { template in
            let actions = templateActions(template)
            return KnobInput.allCases.allSatisfy { input in
                let current = store.actionBinding(input, modifierMode: selectedModifierMode).wrappedValue
                let wanted = actions[input.rawValue]
                return (current.keys ?? []).map { $0.lowercased() } == (wanted?.keys ?? []).map { $0.lowercased() }
                    && (current.type == "scroll") == (wanted?.type == "scroll")
                    && (current.type != "scroll" || (current.dy ?? 0) == (wanted?.dy ?? 0))
            }
        }
    }

    @ViewBuilder
    private var templateButtons: some View {
        Button("Add frontmost app as \(selectedTemplate.title)") {
            store.addCurrentApp(template: selectedTemplate, modifierMode: selectedModifierMode)
        }
        .fixedSize()
    }

    // Sized to their titles; a Menu otherwise stretches across the whole row.
    @ViewBuilder
    private var toolMenus: some View {
        Menu("Listening tools") {
            Button("Restore global volume default") {
                store.restoreGlobalMediaDefault()
            }

            Divider()

            Toggle("Auto-switch by frontmost app", isOn: $knobService.autoSwitch)

            Toggle("Open at login", isOn: loginItem.binding)

            Button("Release triple-press lock") {
                knobService.clearMappingLock(showOverlay: true)
            }
            .disabled(knobService.autoSwitch || knobService.lockedBundleID == nil)

            Button("Clear counters") {
                knobService.resetInputCounters()
            }

            Button("Volume self-test") {
                knobService.testSystemVolume()
            }

            Divider()

            Button("Copy diagnostic report") {
                knobService.copyDebugReport(store: store, frontmost: frontmost)
            }
        }
        .fixedSize()

        Menu("Permissions") {
            Button("Request permission") {
                knobService.requestInputMonitoringAccess()
            }

            Button("Open Input Monitoring") {
                knobService.openInputMonitoringSettings()
            }

            Button("Request Accessibility") {
                knobService.requestAccessibilityAccess()
            }

            Button("Open Accessibility") {
                knobService.openAccessibilitySettings()
            }
        }
        .fixedSize()
    }

    private var editor: some View {
        ScrollView {
            VStack(spacing: 14) {
                // A new card for each profile, so a colour panel left open
                // cannot go on to edit the profile selected next.
                KnobLightCard(profile: store.selectedProfile)
                    .id(store.selectedProfile)
                ForEach(KnobInput.allCases) { input in
                    ActionEditorRow(
                        input: input,
                        modifierMode: selectedModifierMode,
                        action: store.actionBinding(input, modifierMode: selectedModifierMode)
                    )
                }
            }
            .padding(18)
        }
    }

    private var footer: some View {
        HStack {
            Text(store.status)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text("Config: \(store.configURL.lastPathComponent)")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .help(store.configURL.path)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
    }

    private var isAppSelected: Bool {
        if case .app = store.selectedProfile { return true }
        return false
    }

    private var selectedProfileTitle: String {
        switch store.selectedProfile {
        case .global:
            return "Global default"
        case .app(let bundleID):
            return profileDisplayName(bundleID, catalog: appCatalog)
        }
    }
}

@MainActor
private func profileDisplayName(_ key: String, catalog: AppCatalog) -> String {
    let parts = profileKeyParts(key)
    let name = catalog.app(bundleID: parts.bundleID)?.name ?? parts.bundleID
    guard let text = parts.text else { return name }
    return "\(name) · title contains “\(text)”"
}

private struct ConfiguredAppRow: View {
    let info: AppInfo?
    let fallbackBundleID: String
    var titleText: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            AppIconView(path: info?.path, size: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(info?.name ?? fallbackBundleID)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                Text(titleText.map { "Title contains “\($0)”" }
                    ?? (info?.isRunning == true ? "Custom mapping · running" : "Custom mapping"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

private struct DiscoveredAppRow: View {
    let app: AppInfo
    let configured: Bool

    var body: some View {
        HStack(spacing: 8) {
            AppIconView(path: app.path, size: 22)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(app.name)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                    if app.isRunning {
                        Text("Running")
                            .font(.caption2)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(.green.opacity(0.18), in: Capsule())
                    }
                    if configured {
                        Text("Added")
                            .font(.caption2)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(.blue.opacity(0.16), in: Capsule())
                    }
                }
                Text(configured ? "Already in the app list on the left" : "Click to add to the app list")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

private struct AppIconView: View {
    let path: String?
    let size: CGFloat

    var body: some View {
        Image(nsImage: icon)
            .resizable()
            .frame(width: size, height: size)
            .cornerRadius(5)
    }

    private var icon: NSImage {
        if let path, !path.isEmpty {
            return NSWorkspace.shared.icon(forFile: path)
        }
        return NSWorkspace.shared.icon(forFileType: "app")
    }
}

// Ready-made actions offered by the "Quick pick" menu on every gesture row.
private struct QuickPick {
    let title: String
    let action: ActionConfig

    static func keys(_ title: String, _ keys: String...) -> QuickPick {
        QuickPick(title: title, action: ActionConfig(
            type: keys.count == 1 ? "key" : "shortcut", description: title, keys: keys,
            button: nil, clicks: nil, dx: nil, dy: nil, command: nil
        ))
    }

    static func scroll(_ title: String, dx: Int = 0, dy: Int = 0) -> QuickPick {
        QuickPick(title: title, action: ActionConfig(
            type: "scroll", description: title, keys: nil,
            button: nil, clicks: nil, dx: dx, dy: dy, command: nil
        ))
    }
}

private let quickPickGroups: [(title: String, items: [QuickPick])] = [
    ("Media", [
        .keys("Volume Up", "volume_up"),
        .keys("Volume Down", "volume_down"),
        .keys("Mute", "mute"),
        .keys("Play / Pause", "play_pause"),
        .keys("Next Track", "next_track"),
        .keys("Previous Track", "previous_track"),
        .keys("Brightness Up", "brightness_up"),
        .keys("Brightness Down", "brightness_down")
    ]),
    ("View", [
        .keys("Zoom In (⌘=)", "command", "="),
        .keys("Zoom Out (⌘−)", "command", "-"),
        .scroll("Scroll Up", dy: 3),
        .scroll("Scroll Down", dy: -3),
        .scroll("Scroll Left", dx: -3),
        .scroll("Scroll Right", dx: 3)
    ]),
    ("Navigation", [
        .keys("Next Tab (⌃⇥)", "control", "tab"),
        .keys("Previous Tab (⌃⇧⇥)", "control", "shift", "tab"),
        .keys("Back (⌘[)", "command", "["),
        .keys("Forward (⌘])", "command", "]"),
        .keys("Reload (⌘R)", "command", "r")
    ]),
    ("Edit", [
        .keys("Undo (⌘Z)", "command", "z"),
        .keys("Redo (⇧⌘Z)", "command", "shift", "z"),
        .keys("Copy (⌘C)", "command", "c"),
        .keys("Paste (⌘V)", "command", "v"),
        .keys("Save (⌘S)", "command", "s"),
        .keys("Find (⌘F)", "command", "f")
    ]),
    ("Keys", [
        .keys("Left Arrow", "left"),
        .keys("Right Arrow", "right"),
        .keys("Up Arrow", "up"),
        .keys("Down Arrow", "down"),
        .keys("Return", "return"),
        .keys("Esc", "escape"),
        .keys("Space", "space")
    ]),
    ("Other", [
        QuickPick(title: "Left Click", action: ActionConfig(
            type: "mouse", description: "Left Click", keys: nil,
            button: "left", clicks: 1, dx: nil, dy: nil, command: nil
        )),
        QuickPick(title: "No Action", action: .empty())
    ])
]

private struct ActionEditorRow: View {
    let input: KnobInput
    let modifierMode: ModifierMode
    @Binding var action: ActionConfig
    @State private var showShortcutRecorder = false

    private var keysText: Binding<String> {
        Binding(
            get: { displayKeyList(action.keys ?? []) },
            set: { text in
                action.keys = parseKeyList(text)
            }
        )
    }

    private var actionType: Binding<String> {
        Binding(
            get: { action.type },
            set: { action.type = $0 }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(gestureSymbol(input))
                            .font(.title3.weight(.semibold))
                            .frame(width: 24)
                        Text(modifierMode == .none ? input.title : "\(modifierMode.compactTitle) + \(input.title)")
                            .font(.headline)
                    }
                    Text(actionSummary(action))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(width: 150, alignment: .leading)

                Picker("Type", selection: actionType) {
                    ForEach(ActionType.allCases) { type in
                        Text(type.title).tag(type.rawValue)
                    }
                }
                .pickerStyle(.segmented)

                TextField("Description", text: optionalString($action.description))
                    .textFieldStyle(.roundedBorder)
                    .frame(minWidth: 140)

                Menu("Quick pick") {
                    ForEach(Array(quickPickGroups.enumerated()), id: \.offset) { _, group in
                        Section(group.title) {
                            ForEach(Array(group.items.enumerated()), id: \.offset) { _, item in
                                Button(item.title) {
                                    action = item.action
                                }
                            }
                        }
                    }
                }
                .frame(width: 110)
            }

            fields
        }
        .padding(14)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
        .sheet(isPresented: $showShortcutRecorder) {
            ShortcutRecorderSheet(input: input, modifierMode: modifierMode) { keys in
                action.keys = keys
                showShortcutRecorder = false
            } onCancel: {
                showShortcutRecorder = false
            }
        }
    }

    @ViewBuilder
    private var fields: some View {
        switch action.type {
        case "shortcut", "key":
            HStack {
                Text("Key")
                    .frame(width: 96, alignment: .leading)
                    .foregroundStyle(.secondary)
                TextField("Type manually, comma-separated", text: keysText)
                    .textFieldStyle(.roundedBorder)
                Button("Record shortcut") {
                    showShortcutRecorder = true
                }
                Button("Clear") {
                    action.keys = []
                }
            }
        case "mouse":
            HStack {
                Text("Mouse")
                    .frame(width: 96, alignment: .leading)
                    .foregroundStyle(.secondary)
                Picker("Button", selection: optionalString($action.button)) {
                    Text("Left").tag("left")
                    Text("Right").tag("right")
                    Text("Middle").tag("middle")
                }
                .frame(width: 160)
                Stepper("Clicks: \(action.clicks ?? 1)", value: optionalInt($action.clicks, defaultValue: 1), in: 1...5)
            }
        case "scroll":
            HStack {
                Text("Scroll")
                    .frame(width: 96, alignment: .leading)
                    .foregroundStyle(.secondary)
                Stepper("Horizontal \(action.dx ?? 0)", value: optionalInt($action.dx, defaultValue: 0), in: -20...20)
                Stepper("Vertical \(action.dy ?? 0)", value: optionalInt($action.dy, defaultValue: 0), in: -20...20)
            }
        case "shell":
            HStack {
                Text("Shell")
                    .frame(width: 96, alignment: .leading)
                    .foregroundStyle(.secondary)
                TextField("Enter the command to run", text: optionalString($action.command))
                    .textFieldStyle(.roundedBorder)
            }
        default:
            HStack {
                Text("No action")
                    .frame(width: 96, alignment: .leading)
                    .foregroundStyle(.secondary)
                Text("This gesture is ignored.")
                    .foregroundStyle(.secondary)
            }
        }
    }

}

private struct ShortcutRecorderSheet: View {
    let input: KnobInput
    let modifierMode: ModifierMode
    let onCapture: ([String]) -> Void
    let onCancel: () -> Void
    @State private var preview = "Waiting for input"
    @State private var monitor: Any?

    var body: some View {
        VStack(spacing: 18) {
            Text("Record shortcut")
                .font(.title2.weight(.semibold))
            Text("Press the shortcut to bind to '\(modifierMode.gestureTitle(for: input))'")
                .foregroundStyle(.secondary)
            Text(preview)
                .font(.system(size: 28, weight: .semibold, design: .rounded))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
            HStack {
                Button("Cancel") {
                    stop()
                    onCancel()
                }
                Button("Clear") {
                    stop()
                    onCapture([])
                }
            }
        }
        .padding(28)
        .frame(width: 420)
        .onAppear { start() }
        .onDisappear { stop() }
    }

    private func start() {
        stop()
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { event in
            guard let key = keyName(for: event) else { return nil }
            var keys: [String] = []
            let flags = event.modifierFlags
            if flags.contains(.command) { keys.append("command") }
            if flags.contains(.control) { keys.append("control") }
            if flags.contains(.option) { keys.append("option") }
            if flags.contains(.shift) { keys.append("shift") }
            // macOS often sets .function for hardware/layout reasons even when Fn was not intentionally held.
            // Keep Fn available for manual input, but do not add it during shortcut recording.
            keys.append(key)
            preview = displayKeyList(keys)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                stop()
                onCapture(keys)
            }
            return nil
        }
    }

    private func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
    }
}

private struct StatusPill: View {
    let text: String
    let active: Bool

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(active ? Color.green : Color.gray)
                .frame(width: 8, height: 8)
            Text(text)
                .font(.caption)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(.quaternary, in: Capsule())
    }
}

private struct StatusDashboard: View {
    let running: Bool
    let deviceStatus: String
    let frontmostName: String
    let lockMode: String
    let effectiveMapping: String
    let inputAccessStatus: String
    let accessibilityStatus: String
    let inputCounts: [KnobInput: Int]
    let lastInput: KnobInput?
    let lastModifierMode: ModifierMode
    let pressSequenceCount: Int
    let rawEventCount: Int
    let decodedEventCount: Int
    let ignoredEventCount: Int
    let lastRawEvent: String
    let lastEvent: String

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                DashboardTile(
                    title: "Device status",
                    value: running ? "Listening" : "Not listening",
                    detail: "\(deviceStatus) · \(inputAccessStatus) · \(accessibilityStatus)",
                    color: running ? .green : .gray
                )
                DashboardTile(
                    title: "Current app",
                    value: frontmostName,
                    detail: "In use: \(effectiveMapping)",
                    color: .blue
                )
                DashboardTile(
                    title: "Mapping mode",
                    value: lockMode,
                    detail: lockMode.hasPrefix("Auto") ? "Mappings follow the frontmost app"
                        : pressSequenceCount > 0 ? "Press count: \(pressSequenceCount)/3" : "Press three times quickly to switch for the current app",
                    color: .purple
                )
                DashboardTile(
                    title: "Last action",
                    value: lastEvent == "No events yet" ? "Waiting for knob input" : lastEvent,
                    detail: "Live action feedback",
                    color: .orange
                )
            }

            InputMonitorStrip(
                inputCounts: inputCounts,
                lastInput: lastInput,
                lastModifierMode: lastModifierMode,
                rawEventCount: rawEventCount,
                decodedEventCount: decodedEventCount,
                ignoredEventCount: ignoredEventCount,
                lastRawEvent: lastRawEvent
            )
        }
    }
}

private struct InputMonitorStrip: View {
    let inputCounts: [KnobInput: Int]
    let lastInput: KnobInput?
    let lastModifierMode: ModifierMode
    let rawEventCount: Int
    let decodedEventCount: Int
    let ignoredEventCount: Int
    let lastRawEvent: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("Input monitor")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text("Raw \(rawEventCount)")
                Text("Recognized \(decodedEventCount)")
                Text("Ignored \(ignoredEventCount)")
                Text("Last \(lastInput.map { lastModifierMode.gestureTitle(for: $0) } ?? "none")")
                    .foregroundStyle(.secondary)
                Text(lastRawEvent)
                    .lineLimit(1)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
            .font(.caption)

            HStack(spacing: 8) {
                ForEach(KnobInput.allCases) { input in
                    InputCounterPill(
                        input: input,
                        count: inputCounts[input, default: 0],
                        active: lastInput == input
                    )
                }
            }
        }
        .padding(10)
        .background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct InputCounterPill: View {
    let input: KnobInput
    let count: Int
    let active: Bool

    var body: some View {
        HStack(spacing: 5) {
            Text(gestureSymbol(input))
            Text(input.title)
            Text("\(count)")
                .fontWeight(.semibold)
        }
        .font(.caption)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(active ? Color.accentColor.opacity(0.28) : Color.gray.opacity(0.14), in: Capsule())
    }
}

private struct DashboardTile: View {
    let title: String
    let value: String
    let detail: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Circle()
                    .fill(color)
                    .frame(width: 8, height: 8)
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)
            Text(detail)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 8))
    }
}

private enum ActionOverlayStyle {
    case action
    case macVolume
}

private struct ActionOverlayPayload {
    let title: String
    let subtitle: String
    let systemImage: String
    let tint: Color
    let progress: Double?
    let ok: Bool
    var style: ActionOverlayStyle = .action
}

private struct ActionOverlayView: View {
    let payload: ActionOverlayPayload

    var body: some View {
        switch payload.style {
        case .action:
            actionOverlay
        case .macVolume:
            MacVolumeOverlayView(payload: payload)
        }
    }

    private var actionOverlay: some View {
        HStack(spacing: 14) {
            Image(systemName: payload.systemImage)
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(payload.tint)
                .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 7) {
                Text(payload.title)
                    .font(.system(size: 17, weight: .semibold))
                    .lineLimit(1)
                Text(payload.subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                if let progress = payload.progress {
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(.secondary.opacity(0.18))
                            Capsule()
                                .fill(payload.tint)
                                .frame(width: max(8, proxy.size.width * min(max(progress, 0), 1)))
                        }
                    }
                    .frame(height: 7)
                    .padding(.top, 1)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(width: 310, height: payload.progress == nil ? 88 : 108)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.white.opacity(0.16), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.22), radius: 22, x: 0, y: 10)
    }
}

// Drawn after the Mac's own brightness / volume bezel (what MonitorControl
// shows for brightness): a 200 pt square at the bottom centre, a large symbol
// and 16 segments. The speaker's arcs fill with the volume, using the
// symbol's variable value.
private struct BezelBlur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .fullScreenUI
        view.blendingMode = .behindWindow
        view.state = .active
        view.appearance = NSAppearance(named: .darkAqua)
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

private struct MacVolumeOverlayView: View {
    let payload: ActionOverlayPayload

    private let segmentCount = 16

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            symbol
                .font(.system(size: 78, weight: .regular)) // arcs about 6 pt, as the sun's rays
                .foregroundStyle(bezelContentColor)
                .frame(height: 96)
                // The Mac's bezel centres its symbol 87 pt from the top.
                .offset(y: -9)
            Spacer(minLength: 0)
            HStack(spacing: 1) {
                ForEach(0..<segmentCount, id: \.self) { index in
                    Rectangle()
                        .fill(index < filledSegments ? bezelContentColor : Color.clear)
                }
            }
            .padding(1)
            // The Mac's track: 8 pt tall, bottom edge 20 pt above the box's.
            .frame(height: 8)
            .background(Color.black.opacity(0.28))
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
            .accessibilityLabel(payload.title)
        }
        .padding(.top, 26)
        .frame(width: 200, height: 200)
        // Measured against the Mac's own bezel over white, grey, black, red
        // and blue: full-screen-UI blur under 45% of near-black lets the
        // desktop through by the same amount (white -> 0.36, black -> 0.11).
        .background(Color(white: 0.08).opacity(0.15), in: RoundedRectangle(cornerRadius: 20, style: .continuous)) // Phi chose 15%, clearer than the Mac's (0.45)
        .background(BezelBlur().clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous)))
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder
    private var symbol: some View {
        if isBrightness {
            SunSymbol(level: progress)
        } else if muted {
            Image(systemName: "speaker.slash.fill")
        } else {
            Image(systemName: "speaker.wave.3.fill", variableValue: progress)
        }
    }

    private var progress: Double { min(max(payload.progress ?? 0, 0), 1) }

    private var isBrightness: Bool { payload.systemImage.hasPrefix("sun") }

    private var muted: Bool { !isBrightness && (payload.systemImage.contains("slash") || progress == 0) }

    private var filledSegments: Int {
        guard !muted, progress > 0 else { return 0 }
        return max(1, Int((progress * Double(segmentCount)).rounded()))
    }
}

// MonitorControl draws the Mac's brightness bezel, whose sun never changes.
// This shows the app's bezel over it instead, with the sun's rays following
// the level MonitorControl saves as value16(<display>) in its preferences
// (0...1, in 1/16 steps; read live on macOS 27.2 with MonitorControl 4.4).
// Without MonitorControl nothing is shown here and its own bezel stays.
@MainActor
private enum BrightnessBezel {
    private static let domain = "app.monitorcontrol.MonitorControl" as CFString
    private static var lastLevel: Double?

    static func show(up: Bool) {
        guard let before = level() else { return }
        // Shown at once with the expected level, so the Mac's bezel never
        // shows first, then with the level MonitorControl saved.
        let guess = min(max((lastLevel ?? before) + (up ? 1 : -1) / 16, 0), 1)
        lastLevel = guess
        present(guess)
        for delay in [0.15, 0.45] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                MainActor.assumeIsolated {
                    guard let read = level() else { return }
                    lastLevel = read
                    present(read)
                }
            }
        }
    }

    private static func present(_ level: Double) {
        OverlayPresenter.shared.show(ActionOverlayPayload(
            title: "Brightness \(Int((level * 100).rounded()))%",
            subtitle: "Brightness",
            systemImage: "sun.max",
            tint: .accentColor,
            progress: level,
            ok: true,
            style: .macVolume
        ))
    }

    // The level of the display that changed last, or of the only one.
    private static var previous: [String: Double] = [:]
    private static func level() -> Double? {
        CFPreferencesAppSynchronize(domain)
        guard let keys = CFPreferencesCopyKeyList(domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? [String] else {
            return nil
        }
        var values: [String: Double] = [:]
        for key in keys where key.hasPrefix("value16(") {
            let raw = CFPreferencesCopyAppValue(key as CFString, domain)
            if let number = raw as? NSNumber {
                values[key] = number.doubleValue
            } else if let text = raw as? String, let value = Double(text) {
                values[key] = value
            }
        }
        guard !values.isEmpty else { return nil }
        let changed = values.first { previous[$0.key] != nil && previous[$0.key] != $0.value }
        previous = values
        return changed?.value ?? values.sorted { $0.key < $1.key }.first?.value
    }
}

// The sun of the brightness bezel. SF Symbols' sun.max ignores a variable
// value, so it is drawn here: all eight rays grow longer with the level.
private struct SunSymbol: View {
    let level: Double
    private let rays = 8

    // Sizes in points, measured on the Mac's own brightness bezel (macOS
    // 27.2, the one the keyboard's brightness keys show): ring 23.75 pt in
    // outer radius, rays from 32.25 to 55.75 pt from the centre, 6 pt lines,
    // centre 3 pt above the speaker symbol's.
    // The rays are that long at 100% and shrink to a dot at 0.
    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let line: CGFloat = 6
            let style = StrokeStyle(lineWidth: line, lineCap: .round)
            let ring: CGFloat = 23.75 - line / 2
            context.stroke(
                Path(ellipseIn: CGRect(x: center.x - ring, y: center.y - ring, width: ring * 2, height: ring * 2)),
                with: .color(bezelContentColor),
                style: style
            )
            let inner: CGFloat = 32.25 + line / 2
            let outer = inner + (55.75 - line / 2 - inner) * CGFloat(min(max(level, 0), 1))
            for index in 0..<rays {
                let angle = -Double.pi / 2 + Double(index) * 2 * .pi / Double(rays)
                var ray = Path()
                ray.move(to: CGPoint(x: center.x + cos(angle) * inner, y: center.y + sin(angle) * inner))
                ray.addLine(to: CGPoint(x: center.x + cos(angle) * outer, y: center.y + sin(angle) * outer))
                context.stroke(ray, with: .color(bezelContentColor), style: style)
            }
        }
        .frame(width: 116, height: 116)
        .offset(y: -3)
    }
}

// The grey of the symbols and segments on the Mac's own bezel (measured).
private let bezelContentColor = Color(white: 0.6)

private final class OverlayPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
private final class OverlayPresenter {
    static let shared = OverlayPresenter()

    private var panel: OverlayPanel?
    private var hostingView: NSHostingView<ActionOverlayView>?
    private var hideWorkItem: DispatchWorkItem?

    func show(_ payload: ActionOverlayPayload) {
        hideWorkItem?.cancel()
        let panel = panel(for: payload)
        hostingView?.rootView = ActionOverlayView(payload: payload)
        position(panel, for: payload)

        panel.alphaValue = max(panel.alphaValue, 0.02)
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            panel.animator().alphaValue = 1
        }

        let workItem = DispatchWorkItem { [weak self] in
            Task { @MainActor in self?.hide() }
        }
        hideWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + displayDuration(for: payload), execute: workItem)
    }

    private func hide() {
        guard let panel else { return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.18
            panel.animator().alphaValue = 0
        } completionHandler: {
            panel.orderOut(nil)
        }
    }

    private func panel(for payload: ActionOverlayPayload) -> OverlayPanel {
        if let panel { return panel }

        let size = overlaySize(for: payload)
        let panel = OverlayPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        // Above the Mac's own bezel, which it covers (a level of 1000 did not).
        panel.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()) + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]

        let hostingView = NSHostingView(rootView: ActionOverlayView(payload: payload))
        hostingView.frame = NSRect(origin: .zero, size: size)
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = hostingView

        self.panel = panel
        self.hostingView = hostingView
        return panel
    }

    private func position(_ panel: NSPanel, for payload: ActionOverlayPayload) {
        let size = overlaySize(for: payload)
        let screenFrame = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let origin: NSPoint
        switch payload.style {
        case .action:
            origin = NSPoint(
                x: screenFrame.maxX - size.width - 28,
                y: screenFrame.maxY - size.height - 34
            )
        case .macVolume:
            // Where the Mac's own bezel sits: centred, 140 pt above the bottom
            // of the screen (measured on macOS 27.2).
            let frame = (NSScreen.main ?? NSScreen.screens.first)?.frame ?? screenFrame
            origin = NSPoint(
                x: frame.midX - size.width / 2,
                y: frame.minY + 140
            )
        }
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        hostingView?.frame = NSRect(origin: .zero, size: size)
    }

    private func overlaySize(for payload: ActionOverlayPayload) -> NSSize {
        switch payload.style {
        case .action:
            return NSSize(width: 310, height: payload.progress == nil ? 88 : 108)
        case .macVolume:
            return NSSize(width: 200, height: 200)
        }
    }

    private func displayDuration(for payload: ActionOverlayPayload) -> TimeInterval {
        switch payload.style {
        case .action:
            return 1.6
        case .macVolume:
            // Outlasts the Mac's own brightness bezel underneath.
            return 1.8
        }
    }
}

private struct ActionRunResult {
    let ok: Bool
    let detail: String?
    let overlay: ActionOverlayPayload?

    static func success(_ detail: String? = nil, overlay: ActionOverlayPayload? = nil) -> ActionRunResult {
        ActionRunResult(ok: true, detail: detail, overlay: overlay)
    }

    static func failure(_ detail: String? = nil, overlay: ActionOverlayPayload? = nil) -> ActionRunResult {
        ActionRunResult(ok: false, detail: detail, overlay: overlay)
    }
}

private enum ActionExecutor {
    static func run(_ action: ActionConfig) -> ActionRunResult {
        switch action.type {
        case "shortcut", "key":
            return sendKeys(action.keys ?? [])
        case "mouse":
            return click(button: action.button ?? "left", clicks: action.clicks ?? 1) ? .success() : .failure()
        case "scroll":
            return scroll(dx: action.dx ?? 0, dy: action.dy ?? 0) ? .success() : .failure()
        case "shell":
            return runShell(action.command) ? .success() : .failure()
        case "noop":
            return .success()
        default:
            return .failure("Unknown action type: \(action.type)")
        }
    }

    static func needsAccessibility(_ action: ActionConfig) -> Bool {
        switch action.type {
        case "shortcut", "key", "mouse", "scroll":
            if let keys = action.keys?.map({ $0.lowercased() }), keys.count == 1, SystemAudioController.canHandle(keys[0]) {
                return false
            }
            return true
        default:
            return false
        }
    }

    private static func sendKeys(_ keys: [String]) -> ActionRunResult {
        let normalized = keys.map { $0.lowercased() }
        if normalized.count == 1, SystemAudioController.canHandle(normalized[0]) {
            let result = SystemAudioController.handle(normalized[0])
            // Outputs such as DisplayPort / HDMI monitors have no software volume.
            // Fall back to the real media key so macOS, or a tool like
            // MonitorControl that drives the monitor over DDC, handles it.
            if !result.ok, let media = mediaKeyTypes[normalized[0]] {
                sendMediaKey(media)
                return .success("System \(displayKeyName(normalized[0])) key (output device has no software volume)")
            }
            return result
        }

        if normalized.count == 1, let media = mediaKeyTypes[normalized[0]] {
            sendMediaKey(media)
            return .success()
        }

        var flags = CGEventFlags()
        var keyCodes: [CGKeyCode] = []

        for key in normalized {
            if let flag = modifierFlags[key] {
                flags.insert(flag)
            } else if let code = keyCodesByName[key] {
                keyCodes.append(code)
            } else if let media = mediaKeyTypes[key] {
                sendMediaKey(media)
            } else {
                return .failure("Unrecognized key: \(key)")
            }
        }

        for keyCode in keyCodes {
            // A real arrow key carries the Fn and keypad flags; without them
            // macOS's own shortcuts (Control+arrow between desktops) ignore it.
            var keyFlags = flags
            if (123...126).contains(keyCode) || [115, 116, 119, 121].contains(keyCode) {
                keyFlags.insert(.maskSecondaryFn)
                keyFlags.insert(.maskNumericPad)
            }
            sendKey(keyCode, down: true, flags: keyFlags)
            sendKey(keyCode, down: false, flags: keyFlags)
        }
        return .success()
    }

    private static func sendKey(_ keyCode: CGKeyCode, down: Bool, flags: CGEventFlags) {
        guard let event = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: down) else { return }
        event.flags = flags
        event.post(tap: .cghidEventTap)
    }

    private static func sendMediaKey(_ keyType: Int) {
        postMediaKey(keyType, down: true)
        postMediaKey(keyType, down: false)
    }

    private static func postMediaKey(_ keyType: Int, down: Bool) {
        let flags = NSEvent.ModifierFlags(rawValue: UInt(down ? 0xA00 : 0xB00))
        let data1 = (keyType << 16) | ((down ? 0xA : 0xB) << 8)
        guard let event = NSEvent.otherEvent(
            with: .systemDefined,
            location: .zero,
            modifierFlags: flags,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            subtype: 8,
            data1: data1,
            data2: -1
        )?.cgEvent else { return }
        event.setIntegerValueField(.eventSourceUserData, value: NativeKeyBlocker.ownEventTag)
        event.post(tap: .cghidEventTap)
    }

    private static func click(button: String, clicks: Int) -> Bool {
        let mouseButton: CGMouseButton
        let downType: CGEventType
        let upType: CGEventType

        switch button.lowercased() {
        case "left":
            mouseButton = .left; downType = .leftMouseDown; upType = .leftMouseUp
        case "right":
            mouseButton = .right; downType = .rightMouseDown; upType = .rightMouseUp
        case "middle", "center":
            mouseButton = .center; downType = .otherMouseDown; upType = .otherMouseUp
        default:
            return false
        }

        let point = CGEvent(source: nil)?.location ?? .zero
        for _ in 0..<max(clicks, 1) {
            CGEvent(mouseEventSource: nil, mouseType: downType, mouseCursorPosition: point, mouseButton: mouseButton)?.post(tap: .cghidEventTap)
            CGEvent(mouseEventSource: nil, mouseType: upType, mouseCursorPosition: point, mouseButton: mouseButton)?.post(tap: .cghidEventTap)
        }
        return true
    }

    private static func scroll(dx: Int, dy: Int) -> Bool {
        guard let event = CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 2, wheel1: Int32(dy), wheel2: Int32(dx), wheel3: 0) else {
            return false
        }
        event.post(tap: .cghidEventTap)
        return true
    }

    private static func runShell(_ command: String?) -> Bool {
        guard let command, !command.isEmpty else { return false }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-lc", command]
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            return false
        }
    }
}

private let modifierFlags: [String: CGEventFlags] = [
    "command": .maskCommand, "cmd": .maskCommand,
    "control": .maskControl, "ctrl": .maskControl,
    "option": .maskAlternate, "opt": .maskAlternate, "alt": .maskAlternate,
    "shift": .maskShift, "fn": .maskSecondaryFn
]

private let mediaKeyTypes: [String: Int] = [
    "volume_up": 0, "volume_down": 1, "mute": 7,
    "brightness_up": 2, "brightness_down": 3,
    "play_pause": 16, "next_track": 17, "previous_track": 18
]

private enum SystemAudioController {
    private struct VolumeSnapshot {
        let value: Float32
        let source: String
    }

    private struct VolumeWrite {
        let ok: Bool
        let source: String
        let status: OSStatus
    }

    static func canHandle(_ key: String) -> Bool {
        ["volume_down", "volume_up", "mute"].contains(key)
    }

    static func handle(_ key: String) -> ActionRunResult {
        switch key {
        case "volume_down":
            return adjustVolume(by: -0.06)
        case "volume_up":
            return adjustVolume(by: 0.06)
        case "mute":
            return toggleMute()
        default:
            return .failure("Cannot handle system volume key: \(key)")
        }
    }

    private static func adjustVolume(by delta: Float32) -> ActionRunResult {
        guard let deviceID = defaultOutputDevice() else {
            return .failure("Default output device not found")
        }

        guard let before = currentVolume(deviceID: deviceID) else {
            return .failure("Cannot read default output device volume (device \(deviceID))")
        }

        let target = min(max(before.value + delta, 0), 1)
        let write = setVolume(deviceID: deviceID, target)
        // As the Mac's own keys do: mute at zero, unmute on the way up. Some
        // outputs (a Bluetooth speaker) still play quietly at volume 0.
        if target <= 0.001 {
            setMuted(deviceID: deviceID, true)
        } else if delta > 0 {
            setMuted(deviceID: deviceID, false)
        }
        let after = currentVolume(deviceID: deviceID)
        let beforeText = percent(before.value)
        let targetText = percent(target)
        let afterText = after.map { percent($0.value) } ?? "Unknown"
        let source = after?.source ?? write.source
        let detail = "Volume \(beforeText) -> \(afterText) (target \(targetText), \(source), status \(write.status))"
        let overlayValue = Double(after?.value ?? target)
        let overlay = ActionOverlayPayload(
            title: "Volume \(afterText)",
            subtitle: delta > 0 ? "Volume up · \(source)" : "Volume down · \(source)",
            systemImage: speakerImage(for: Float32(overlayValue)),
            tint: write.ok ? .accentColor : .red,
            progress: overlayValue,
            ok: write.ok,
            style: .macVolume
        )
        return write.ok ? .success(detail, overlay: overlay) : .failure(detail, overlay: overlay)
    }

    private static func currentVolume(deviceID: AudioDeviceID) -> VolumeSnapshot? {
        var address = volumeAddress()
        var volume = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &volume)
        if status == noErr {
            return VolumeSnapshot(value: volume, source: "VirtualMain")
        }

        var channelValues: [Float32] = []
        for element in [AudioObjectPropertyElement(1), AudioObjectPropertyElement(2)] {
            var channelAddress = scalarVolumeAddress(element: element)
            guard AudioObjectHasProperty(deviceID, &channelAddress) else { continue }
            var channelVolume = Float32(0)
            var channelSize = UInt32(MemoryLayout<Float32>.size)
            let channelStatus = AudioObjectGetPropertyData(deviceID, &channelAddress, 0, nil, &channelSize, &channelVolume)
            if channelStatus == noErr {
                channelValues.append(channelVolume)
            }
        }

        guard !channelValues.isEmpty else { return nil }
        let average = channelValues.reduce(Float32(0), +) / Float32(channelValues.count)
        return VolumeSnapshot(value: average, source: "Channel volume")
    }

    private static func setVolume(deviceID: AudioDeviceID, _ volume: Float32) -> VolumeWrite {
        var address = volumeAddress()
        var newVolume = volume
        let size = UInt32(MemoryLayout<Float32>.size)
        if AudioObjectHasProperty(deviceID, &address) {
            var settable = DarwinBoolean(false)
            var settableAddress = address
            let settableStatus = AudioObjectIsPropertySettable(deviceID, &settableAddress, &settable)
            if settableStatus == noErr, settable.boolValue {
                let status = AudioObjectSetPropertyData(deviceID, &address, 0, nil, size, &newVolume)
                if status == noErr {
                    return VolumeWrite(ok: true, source: "VirtualMain", status: status)
                }
            }
        }

        var statuses: [OSStatus] = []
        var successes = 0
        for element in [AudioObjectPropertyElement(1), AudioObjectPropertyElement(2)] {
            var channelAddress = scalarVolumeAddress(element: element)
            guard AudioObjectHasProperty(deviceID, &channelAddress) else { continue }
            var channelSettable = DarwinBoolean(false)
            var settableAddress = channelAddress
            let settableStatus = AudioObjectIsPropertySettable(deviceID, &settableAddress, &channelSettable)
            guard settableStatus == noErr, channelSettable.boolValue else {
                statuses.append(settableStatus)
                continue
            }
            var channelVolume = volume
            let status = AudioObjectSetPropertyData(deviceID, &channelAddress, 0, nil, size, &channelVolume)
            statuses.append(status)
            if status == noErr {
                successes += 1
            }
        }

        return VolumeWrite(
            ok: successes > 0,
            source: successes > 0 ? "Channel volume" : "No writable volume property",
            status: statuses.first ?? -1
        )
    }

    private static func setMuted(deviceID: AudioDeviceID, _ muted: Bool) {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectHasProperty(deviceID, &address) else { return }
        var current = UInt32(0)
        var size = UInt32(MemoryLayout<UInt32>.size)
        let wanted = UInt32(muted ? 1 : 0)
        if AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &current) == noErr, current == wanted { return }
        var value = wanted
        AudioObjectSetPropertyData(deviceID, &address, 0, nil, size, &value)
    }

    private static func toggleMute() -> ActionRunResult {
        guard let deviceID = defaultOutputDevice() else {
            return .failure("Default output device not found")
        }
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        var muted = UInt32(0)
        var size = UInt32(MemoryLayout<UInt32>.size)
        let readStatus = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &muted)
        guard readStatus == noErr else {
            let before = currentVolume(deviceID: deviceID)
            let write = setVolume(deviceID: deviceID, 0)
            let after = currentVolume(deviceID: deviceID)
            let detail = "Mute fallback: volume \(before.map { percent($0.value) } ?? "Unknown") -> \(after.map { percent($0.value) } ?? "Unknown") (status \(write.status))"
            let overlay = ActionOverlayPayload(
                title: "Mute",
                subtitle: "Volume \(after.map { percent($0.value) } ?? "Unknown")",
                systemImage: "speaker.slash.fill",
                tint: write.ok ? .accentColor : .red,
                progress: after.map { Double($0.value) },
                ok: write.ok,
                style: .macVolume
            )
            return write.ok ? .success(detail, overlay: overlay) : .failure(detail, overlay: overlay)
        }

        var newMuted = muted == 0 ? UInt32(1) : UInt32(0)
        let status = AudioObjectSetPropertyData(deviceID, &address, 0, nil, size, &newMuted)
        let detail = muted == 0 ? "Mute on (status \(status))" : "Mute off (status \(status))"
        let ok = status == noErr
        let overlay = ActionOverlayPayload(
            title: muted == 0 ? "Mute" : "Unmute",
            subtitle: "Default output device",
            systemImage: muted == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill",
            tint: ok ? .accentColor : .red,
            progress: muted == 0 ? 0 : currentVolume(deviceID: deviceID).map { Double($0.value) },
            ok: ok,
            style: .macVolume
        )
        return ok ? .success(detail, overlay: overlay) : .failure(detail, overlay: overlay)
    }

    private static func defaultOutputDevice() -> AudioDeviceID? {
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &deviceID
        )
        return status == noErr ? deviceID : nil
    }

    private static func volumeAddress() -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    private static func scalarVolumeAddress(element: AudioObjectPropertyElement) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: element
        )
    }

    private static func percent(_ value: Float32) -> String {
        "\(Int(round(value * 100)))%"
    }

    private static func speakerImage(for value: Float32) -> String {
        if value <= 0.01 {
            return "speaker.slash.fill"
        }
        if value < 0.36 {
            return "speaker.wave.1.fill"
        }
        return "speaker.wave.3.fill"
    }
}

private let keyCodesByName: [String: CGKeyCode] = [
    "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7,
    "c": 8, "v": 9, "b": 11, "q": 12, "w": 13, "e": 14, "r": 15,
    "y": 16, "t": 17, "1": 18, "2": 19, "3": 20, "4": 21, "6": 22,
    "5": 23, "=": 24, "9": 25, "7": 26, "-": 27, "8": 28, "0": 29,
    "]": 30, "o": 31, "u": 32, "[": 33, "i": 34, "p": 35, "return": 36,
    "enter": 36, "l": 37, "j": 38, "'": 39, "k": 40, ";": 41, "\\": 42,
    ",": 43, "/": 44, "n": 45, "m": 46, ".": 47, "tab": 48, "space": 49,
    "`": 50, "delete": 51, "backspace": 51, "escape": 53, "esc": 53,
    "left": 123, "right": 124, "down": 125, "up": 126,
    "home": 115, "pageup": 116, "end": 119, "pagedown": 121,
    "f1": 122, "f2": 120, "f3": 99, "f4": 118, "f5": 96, "f6": 97,
    "f7": 98, "f8": 100, "f9": 101, "f10": 109, "f11": 103, "f12": 111
]

private let keyNameByCode: [CGKeyCode: String] = {
    var result: [CGKeyCode: String] = [:]
    for (name, code) in keyCodesByName {
        if result[code] == nil || name.count > result[code]!.count {
            result[code] = name
        }
    }
    result[36] = "return"
    result[49] = "space"
    result[53] = "escape"
    return result
}()

// MARK: - Knob light
//
// One colour for the whole knob, sent only when the user clicks a button in
// the "Knob light" card of the editor. The command is the vendor's, the same one the
// Windows and Linux apps send (see windows/knob-led.ps1):
//   03 FD 00 06 R G B BRIGHTNESS ON, padded with zeros to 64 bytes,
// written without response to characteristic AE41 of the knob's service AE40
// over Bluetooth LE. A knob on USB or the 2.4G dongle is not handled here.
//
// Nothing is sent while a colour is being picked or a slider dragged: the knob
// keeps the colour after losing power, so each command may be a write to its
// flash memory.

private func knobLightPacket(red: Int, green: Int, blue: Int, brightness: Int, on: Bool) -> Data {
    var bytes = [UInt8](repeating: 0, count: 64)
    bytes[0] = 0x03
    bytes[1] = 0xFD
    bytes[2] = 0x00
    bytes[3] = 0x06
    if on {
        bytes[4] = UInt8(clamping: red)
        bytes[5] = UInt8(clamping: green)
        bytes[6] = UInt8(clamping: blue)
        bytes[7] = UInt8(clamping: min(100, max(0, brightness)))
        bytes[8] = 1
    }
    return Data(bytes)
}

// The knob's board is green and tints the light. Same correction as the
// Windows app (LEDConfig.lineAt, green 0.45): the full green cut for strong
// colours, a smaller one for white and pale colours, which also lose some blue.
private func knobLightCorrected(red: Int, green: Int, blue: Int) -> (red: Int, green: Int, blue: Int) {
    let cut = 0.45
    let highest = max(red, green, blue)
    let saturation = highest > 0 ? Double(highest - min(red, green, blue)) / Double(highest) : 0
    let greenFactor = cut + (1 - cut) * (1 - saturation) * 0.65
    let blueFactor = 1 - 0.3 * (1 - saturation)
    return (red, Int(Double(green) * greenFactor + 0.5), Int(Double(blue) * blueFactor + 0.5))
}

private func knobLightRGB(hex: String) -> (red: Int, green: Int, blue: Int)? {
    let text = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
    guard text.count == 6, text.allSatisfy(\.isHexDigit), let value = Int(text, radix: 16) else { return nil }
    return ((value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF)
}

private func knobLightHex(_ color: Color) -> String {
    guard let rgb = NSColor(color).usingColorSpace(.sRGB) else { return "FFFFFF" }
    let part = { (value: CGFloat) in Int((min(1, max(0, value)) * 255).rounded()) }
    return String(format: "%02X%02X%02X", part(rgb.redComponent), part(rgb.greenComponent), part(rgb.blueComponent))
}

private final class KnobLight: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    static let shared = KnobLight()

    @Published private(set) var status = "Nothing sent yet"
    // True from a click until that command is written or has failed; the
    // card's buttons are off meanwhile.
    @Published private(set) var isSending = false

    private let serviceID = CBUUID(string: "AE40")
    private let characteristicID = CBUUID(string: "AE41")
    private let hidServiceID = CBUUID(string: "1812")

    // Created on the first send, so macOS asks for Bluetooth access only when
    // the light is used.
    private var central: CBCentralManager?
    private var peripheral: CBPeripheral?
    private var characteristic: CBCharacteristic?
    private var pending: (data: Data, label: String)?
    private var awaitingWriteResponse = false
    private var timeout: DispatchWorkItem?

    // Both return false when nothing was queued (bad colour, or a command is
    // still on its way).
    @discardableResult
    func send(hex: String, brightness: Int, correctGreen: Bool) -> Bool {
        guard var rgb = knobLightRGB(hex: hex) else {
            status = "\(clock()) Bad colour: \(hex)"
            return false
        }
        if correctGreen {
            rgb = knobLightCorrected(red: rgb.red, green: rgb.green, blue: rgb.blue)
        }
        let level = min(100, max(5, brightness))
        let sent = String(format: "%02X%02X%02X", rgb.red, rgb.green, rgb.blue)
        return queue(
            knobLightPacket(red: rgb.red, green: rgb.green, blue: rgb.blue, brightness: level, on: true),
            label: "\(sent) at \(level)%"
        )
    }

    @discardableResult
    func turnOff() -> Bool {
        queue(knobLightPacket(red: 0, green: 0, blue: 0, brightness: 0, on: false), label: "off")
    }

    private func queue(_ data: Data, label: String) -> Bool {
        guard !isSending else { return false }
        isSending = true
        pending = (data, label)
        status = "\(clock()) Sending \(label)…"

        if central == nil {
            // The delegate is told the state right away; proceed() runs from there.
            central = CBCentralManager(delegate: self, queue: .main)
        } else {
            proceed()
        }
        return true
    }

    private func proceed() {
        guard pending != nil, let central else { return }
        switch central.state {
        case .poweredOn:
            break
        case .unknown, .resetting:
            // centralManagerDidUpdateState calls again. No timeout yet: the
            // state stays unknown while macOS asks for Bluetooth access.
            return
        case .unauthorized:
            fail("Bluetooth access is off for this app (System Settings > Privacy & Security > Bluetooth)")
            return
        case .poweredOff:
            fail("Bluetooth is turned off")
            return
        default:
            fail("Bluetooth is not available on this Mac")
            return
        }

        if timeout == nil {
            let item = DispatchWorkItem { [weak self] in
                guard let self else { return }
                // A connect request never times out by itself, and a discovery
                // that got no answer would leave the next send waiting too.
                if let peripheral = self.peripheral, peripheral.state != .disconnected {
                    self.central?.cancelPeripheralConnection(peripheral)
                }
                self.characteristic = nil
                self.fail("no answer from the knob after 10 s (is it connected over Bluetooth?)")
            }
            timeout = item
            DispatchQueue.main.asyncAfter(deadline: .now() + 10, execute: item)
        }

        if let peripheral, peripheral.state == .connected {
            if characteristic != nil {
                write()
            } else {
                peripheral.discoverServices([serviceID])
            }
            return
        }

        // The knob is already connected to macOS as a keyboard; this asks for
        // that same connection instead of scanning. Only a device named
        // ANTICATER is written to, as on Windows and Linux.
        let named = { (p: CBPeripheral) in (p.name ?? "").uppercased().contains("ANTICATER") }
        let knob = central.retrieveConnectedPeripherals(withServices: [serviceID]).first(where: named)
            ?? central.retrieveConnectedPeripherals(withServices: [hidServiceID]).first(where: named)
        guard let knob else {
            fail("knob not found (no connected Bluetooth device named ANTICATER)")
            return
        }
        characteristic = nil
        peripheral = knob
        knob.delegate = self
        central.connect(knob)
    }

    private func write() {
        guard let pending, !awaitingWriteResponse, let peripheral, let characteristic else { return }
        let type: CBCharacteristicWriteType
        if characteristic.properties.contains(.writeWithoutResponse) {
            type = .withoutResponse
        } else if characteristic.properties.contains(.write) {
            type = .withResponse
        } else {
            fail("characteristic AE41 cannot be written")
            return
        }
        let limit = peripheral.maximumWriteValueLength(for: type)
        guard limit >= pending.data.count else {
            fail("the Bluetooth link takes \(limit) bytes per write, the command needs \(pending.data.count)")
            return
        }
        peripheral.writeValue(pending.data, for: characteristic, type: type)
        if type == .withoutResponse {
            finish()
        } else {
            awaitingWriteResponse = true // didWriteValueFor finishes
        }
    }

    private func finish() {
        guard let pending else { return }
        // "written", not "shown": the knob does not answer this command.
        status = "\(clock()) Written to the knob over Bluetooth: \(pending.label)"
        clearPending()
    }

    private func clearPending() {
        timeout?.cancel()
        timeout = nil
        pending = nil
        awaitingWriteResponse = false
        isSending = false
    }

    private func fail(_ reason: String) {
        guard let pending else { return }
        status = "\(clock()) Not sent (\(pending.label)): \(reason)"
        clearPending()
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        proceed()
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([serviceID])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        fail("connect: \(error?.localizedDescription ?? "failed")")
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        characteristic = nil
        fail("the knob disconnected")
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let service = peripheral.services?.first(where: { $0.uuid == serviceID }) else {
            fail("service AE40 not found on \(peripheral.name ?? "the device")\(error.map { ": \($0.localizedDescription)" } ?? "")")
            return
        }
        peripheral.discoverCharacteristics([characteristicID], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard let found = service.characteristics?.first(where: { $0.uuid == characteristicID }) else {
            fail("characteristic AE41 not found\(error.map { ": \($0.localizedDescription)" } ?? "")")
            return
        }
        characteristic = found
        write()
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        if let error {
            fail("write: \(error.localizedDescription)")
        } else {
            finish()
        }
    }
}

// MARK: - Knob light following the app in front
//
// Colours the knob's eyes know these apps by, by bundle ID. Same idea as
// brandColours in windows/led_windows.go.
private let knobLightBrandColours: [String: String] = [
    "com.google.Chrome": "FF0000", "com.microsoft.edgemac": "00A7E1", "com.apple.Safari": "0A84FF",
    "org.mozilla.firefox": "FF7139", "com.brave.Browser": "FB542B",
    "com.microsoft.Word": "2B579A", "com.microsoft.Excel": "217346", "com.microsoft.Powerpoint": "D24726",
    "com.microsoft.Outlook": "0078D4", "com.microsoft.onenote.mac": "7719AA", "com.microsoft.teams2": "6264A7",
    "com.microsoft.VSCode": "007ACC", "com.apple.dt.Xcode": "1575F9", "com.apple.Terminal": "FFFFFF",
    "com.tinyspeck.slackmacgap": "4A154B", "com.hnc.Discord": "5865F2", "us.zoom.xos": "2D8CFF",
    "ru.keepcoder.Telegram": "26A5E4", "net.whatsapp.WhatsApp": "25D366",
    "com.spotify.client": "1DB954", "com.apple.Music": "FA243C", "org.videolan.vlc": "FF8800",
    "com.figma.Desktop": "A259FF", "com.adobe.Photoshop": "31A8FF", "com.adobe.illustrator": "FF9A00",
    "md.obsidian": "7C3AED", "notion.id": "FFFFFF",
    "com.anthropic.claudefordesktop": "D97757", "com.openai.chat": "10A37F"
]

private func knobLightHSV(hue: Double, saturation: Double, value: Double) -> (Int, Int, Int) {
    let c = value * saturation
    let x = c * (1 - abs((hue / 60).truncatingRemainder(dividingBy: 2) - 1))
    let m = value - c
    var r = 0.0, g = 0.0, b = 0.0
    switch hue {
    case ..<60: (r, g) = (c, x)
    case ..<120: (r, g) = (x, c)
    case ..<180: (g, b) = (c, x)
    case ..<240: (g, b) = (x, c)
    case ..<300: (r, b) = (x, c)
    default: (r, b) = (c, x)
    }
    return (Int((r + m) * 255), Int((g + m) * 255), Int((b + m) * 255))
}

// A colour the knob can show for a brand colour, and a brightness factor:
// vivid() of the Windows app. Muted colours wash out on the knob, so the hue
// is kept, the depth held between 65 % and full, and how dark the brand
// colour is goes into the brightness instead. Greens with blue in them show
// as turquoise, so they become pure green. Grey and white stay as they are.
private func knobLightVivid(hex: String) -> (hex: String, factor: Double) {
    guard let rgb = knobLightRGB(hex: hex) else { return (hex, 1) }
    let highest = max(rgb.red, rgb.green, rgb.blue)
    let lowest = min(rgb.red, rgb.green, rgb.blue)
    guard highest - lowest >= 24 else { return (hex.uppercased(), 1) }
    let d = Double(highest - lowest)
    var hue: Double
    if highest == rgb.red {
        hue = (Double(rgb.green - rgb.blue) / d + 6).truncatingRemainder(dividingBy: 6) * 60
    } else if highest == rgb.green {
        hue = (Double(rgb.blue - rgb.red) / d + 2) * 60
    } else {
        hue = (Double(rgb.red - rgb.green) / d + 4) * 60
    }
    if hue >= 90, hue <= 165 {
        hue = 120
    }
    let out = knobLightHSV(hue: hue, saturation: 0.65 + 0.35 * d / Double(highest), value: 1)
    return (String(format: "%02X%02X%02X", out.0, out.1, out.2), 0.35 + 0.65 * Double(highest) / 255)
}

// The colour an app gets when none is set for it: its brand colour if it is a
// well-known app, otherwise a hue, depth and brightness made from a hash of
// its bundle ID, the same every time. autoColour() of the Windows app.
private func knobLightAutoColour(bundleID: String) -> (hex: String, factor: Double) {
    if let brand = knobLightBrandColours[bundleID] {
        return knobLightVivid(hex: brand)
    }
    var hash: UInt32 = 2166136261
    for byte in bundleID.lowercased().utf8 {
        hash = (hash ^ UInt32(byte)) &* 16777619
    }
    let saturation = 0.7 + 0.3 * Double((hash >> 9) % 7) / 6
    let out = knobLightHSV(hue: Double(hash % 360), saturation: saturation, value: 1)
    return (String(format: "%02X%02X%02X", out.0, out.1, out.2), 0.4 + 0.6 * Double((hash >> 17) % 7) / 6)
}

// What the Knob light card stores outside the config file.
private enum KnobLightDefaults {
    static var colourHex: String { UserDefaults.standard.string(forKey: "knobLightColour") ?? "FF9124" }
    static var brightness: Double { UserDefaults.standard.object(forKey: "knobLightBrightness") as? Double ?? 45 }
    static var correctGreen: Bool { UserDefaults.standard.object(forKey: "knobLightCorrectGreen") as? Bool ?? true }
}

extension ConfigStore {
    // The colour for an app and its window title: (RRGGBB or "off", brightness
    // factor). Set colours come first, title rules before the app's own.
    func lightColour(bundleID: String, title: String?) -> (hex: String, factor: Double) {
        let light = config.light ?? LightConfig()
        if let key = matchingProfileKey(in: light.apps.keys, bundleID: bundleID, title: title),
           let colour = light.apps[key]?.uppercased() {
            if colour == "OFF" {
                return ("off", 1)
            }
            if knobLightRGB(hex: colour) != nil { // anything else typed into the file counts as not set
                return (colour.hasPrefix("#") ? String(colour.dropFirst()) : colour, 1)
            }
        }
        return light.guess ? knobLightAutoColour(bundleID: bundleID) : (KnobLightDefaults.colourHex, 1)
    }
}

// Sends the colour of the app in front once that app has stayed in front for
// the configured delay, and only when the colour differs from the last one
// sent. Nothing is sent while this app itself is in front, so choosing colours
// on the card sends nothing. Every automatic send is one more possible write
// to the knob's flash, so there are two more brakes (LightConfig.minInterval,
// maxPerHour), and the last colour sent is remembered across launches.
@MainActor
private final class KnobLightFollower {
    static let shared = KnobLightFollower()

    private(set) var sendCount = 0
    private(set) var heldBack = 0 // sends the two brakes refused
    private weak var store: ConfigStore?
    private var timer: Timer?
    private var candidate: String?
    private var candidateSince = ProcessInfo.processInfo.systemUptime
    private var sendTimes: [TimeInterval] = [] // uptime of the automatic sends of the last hour
    private var lastSent: String? = UserDefaults.standard.string(forKey: "knobLightLastSent") {
        didSet { UserDefaults.standard.set(lastSent, forKey: "knobLightLastSent") }
    }

    // What is compared to decide whether the knob already shows a colour.
    static func signature(hex: String, level: Int, correctGreen: Bool) -> String {
        hex == "off" ? "off" : "\(hex.uppercased()) \(level) \(correctGreen)"
    }

    func start(store: ConfigStore) {
        self.store = store
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    // A colour sent by hand: it stays until the app in front calls for a
    // different one.
    func noteManualSend(_ signature: String) {
        lastSent = signature
    }

    private func tick() {
        guard let store, let light = store.config.light, light.auto else {
            candidate = nil
            return
        }
        // This app, the lock screen and the screen saver keep the colour, and
        // time spent in them does not count towards the delay.
        guard let app = NSWorkspace.shared.frontmostApplication,
              let bundleID = app.bundleIdentifier,
              bundleID != Bundle.main.bundleIdentifier,
              bundleID != "com.apple.loginwindow",
              bundleID != "com.apple.ScreenSaver.Engine" else {
            candidate = nil
            return
        }

        let title = store.hasTitleRules(bundleID: bundleID) ? frontWindowTitle(pid: app.processIdentifier) : nil
        let colour = store.lightColour(bundleID: bundleID, title: title)
        let level = min(100, max(5, Int(KnobLightDefaults.brightness * colour.factor + 0.5)))
        let correctGreen = KnobLightDefaults.correctGreen
        let wanted = Self.signature(hex: colour.hex, level: level, correctGreen: correctGreen)
        let now = ProcessInfo.processInfo.systemUptime

        if wanted != candidate {
            candidate = wanted
            candidateSince = now
            return
        }
        guard wanted != lastSent,
              now - candidateSince >= light.clampedDelay,
              !KnobLight.shared.isSending else { return }

        sendTimes.removeAll { now - $0 > 3600 }
        if let last = sendTimes.last, now - last < light.clampedMinInterval {
            return // tried again on a later tick, if still wanted
        }
        guard sendTimes.count < light.clampedMaxPerHour else {
            heldBack += 1
            candidateSince = now // look again after another delay, not every tick
            return
        }

        let queued = colour.hex == "off"
            ? KnobLight.shared.turnOff()
            : KnobLight.shared.send(hex: colour.hex, brightness: level, correctGreen: correctGreen)
        // Marked as sent whatever happened: neither a knob that is away nor a
        // colour that cannot be sent may turn into a try every half second.
        lastSent = wanted
        if queued {
            sendTimes.append(now)
            sendCount += 1
        }
    }
}

// The knob's light for the selected profile, at the top of the editor: the
// "Knob lights" card of the Windows settings page (ledCard in ui/web/app.js).
// An app or title rule has its colour; the Global default profile has the
// colour for apps without one and the settings for all of them. Unlike the
// Windows page nothing is sent while a colour is being picked: each send may
// be a write to the knob's flash memory, so a colour goes out on a click of
// "Show on the knob", or by itself once its app is in front.
private struct KnobLightCard: View {
    let profile: ProfileID
    @EnvironmentObject private var store: ConfigStore
    @ObservedObject private var light = KnobLight.shared
    @AppStorage("knobLightColour") private var colourHex = "FF9124"
    @AppStorage("knobLightBrightness") private var brightness = 45.0
    @AppStorage("knobLightCorrectGreen") private var correctGreen = true
    @State private var saveTask: Task<Void, Never>?
    @State private var lastClick = -Double.infinity // uptime of the last click that sent

    // The profile's key in the config file; nil for the Global default.
    private var key: String? {
        if case .app(let key) = profile { return key }
        return nil
    }

    private var lightConfig: LightConfig {
        store.config.light ?? LightConfig()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Knob light")
                .font(.headline)

            HStack(spacing: 10) {
                Text(key == nil ? "Colour for apps without their own" : "Colour in this app")
                ColorPicker("", selection: colour, supportsOpacity: false)
                    .labelsHidden()
                Text(colourText)
                    .font(.callout)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }

            HStack(spacing: 10) {
                if let key {
                    Button("Use the automatic colour") {
                        change { $0.apps[key] = nil }
                    }
                    .disabled(lightConfig.apps[key] == nil)
                }
                // No keyboard shortcut, and clicks closer than two seconds
                // are dropped: a held key or a run of clicks must not turn
                // into a run of commands.
                Button("Show on the knob") {
                    click { show() }
                }
                .disabled(light.isSending)
                if key == nil {
                    Button("Turn light off") {
                        click {
                            if light.turnOff() {
                                KnobLightFollower.shared.noteManualSend("off")
                            }
                        }
                    }
                    .disabled(light.isSending)
                }
                Spacer(minLength: 0)
            }

            if key == nil {
                globalSettings
            }

            Text(light.status)
                .font(.callout)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)

            Text("Nothing is sent while you pick a colour: a colour goes out when you click Show on the knob, or with the switch on Global default on, once its app has stayed in front. The knob keeps its colour after losing power, so each send may be a write to its flash memory. Quit the vendor's ANTICATER app: it holds the light.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
        .onDisappear {
            flush()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            flush()
        }
    }

    // Writes a change still waiting for its save.
    private func flush() {
        guard saveTask != nil else { return }
        saveTask?.cancel()
        saveTask = nil
        store.save(silent: true)
    }

    private func click(_ action: () -> Void) {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastClick >= 2 else { return }
        lastClick = now
        action()
    }

    @ViewBuilder
    private var globalSettings: some View {
        Toggle("Change the light when you switch apps", isOn: Binding(
            get: { lightConfig.auto },
            set: { value in change { $0.auto = value } }
        ))

        Toggle("Apps without a colour: their brand colour, or a fixed colour from their name", isOn: Binding(
            get: { lightConfig.guess },
            set: { value in change { $0.guess = value } }
        ))

        HStack {
            Text("Light brightness")
            Slider(value: $brightness, in: 5...100, step: 5)
                .frame(maxWidth: 260)
            Text("\(Int(brightness))%")
                .monospacedDigit()
                .frame(width: 44, alignment: .trailing)
        }

        Toggle("Less green, to offset the green board inside the knob", isOn: $correctGreen)

        if lightConfig.auto {
            Stepper(
                "Wait \(Int(lightConfig.clampedDelay.rounded())) s in an app before changing the light",
                value: Binding(
                    get: { lightConfig.clampedDelay.rounded() },
                    set: { value in change { $0.delay = value } }
                ),
                in: 1...30,
                step: 1
            )
            .fixedSize()

            Text("Each change of colour is one more send. Besides the wait, a colour goes out at most once every \(Int(lightConfig.clampedMinInterval)) s and \(lightConfig.clampedMaxPerHour) times an hour, and not at all while this window is in front.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // The colour in force for the profile: (RRGGBB or "off", brightness factor).
    private var inForce: (hex: String, factor: Double) {
        guard let key else { return (colourHex, 1) }
        let parts = profileKeyParts(key)
        return store.lightColour(bundleID: parts.bundleID, title: parts.text)
    }

    private var colour: Binding<Color> {
        Binding(
            get: { knobLightColor(hex: inForce.hex) },
            set: { picked in
                let hex = knobLightHex(picked)
                if let key {
                    change { $0.apps[key] = hex }
                } else {
                    colourHex = hex
                }
            }
        )
    }

    private var colourText: String {
        let hex = inForce.hex
        let code = hex == "off" ? "light off" : "#\(hex.uppercased())"
        guard let key else {
            return lightConfig.guess ? "\(code) (used only with the brand-colour switch below off)" : code
        }
        guard lightConfig.apps[key] == nil else { return code }
        // Not set here: a title rule takes the colour set for its app or for
        // a shorter rule, before the automatic one.
        let parts = profileKeyParts(key)
        if let from = matchingProfileKey(in: lightConfig.apps.keys, bundleID: parts.bundleID, title: parts.text),
           let set = lightConfig.apps[from], set.uppercased() == "OFF" || knobLightRGB(hex: set) != nil {
            return "\(code) (set for \(from == parts.bundleID ? "the app" : "another title rule"))"
        }
        return lightConfig.guess ? "\(code) (automatic)" : "\(code) (colour of Global default)"
    }

    // Changes the light section of the config; the file is written once the
    // changes stop, since a colour being dragged sets many in a row.
    private func change(_ edit: (inout LightConfig) -> Void) {
        var config = lightConfig
        edit(&config)
        guard config != store.config.light else { return }
        store.config.light = config
        saveTask?.cancel()
        saveTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 600_000_000)
            if !Task.isCancelled {
                saveTask = nil
                store.save(silent: true)
            }
        }
    }

    // One send of the profile's colour, on a click.
    private func show() {
        let target = inForce
        if target.hex == "off" {
            if light.turnOff() {
                KnobLightFollower.shared.noteManualSend("off")
            }
            return
        }
        let level = min(100, max(5, Int(brightness * target.factor + 0.5)))
        if light.send(hex: target.hex, brightness: level, correctGreen: correctGreen) {
            KnobLightFollower.shared.noteManualSend(
                KnobLightFollower.signature(hex: target.hex, level: level, correctGreen: correctGreen)
            )
        }
    }
}

private func knobLightColor(hex: String) -> Color {
    guard let rgb = knobLightRGB(hex: hex) else { return .black } // "off"
    return Color(.sRGB, red: Double(rgb.red) / 255, green: Double(rgb.green) / 255, blue: Double(rgb.blue) / 255)
}

// The knob's hold + turn can be reassigned in the vendor's configuration app to
// F13 (hold + turn right) and Shift + F13 (hold + turn left). Its default
// brightness codes make Windows show its own brightness flyout whatever the
// Windows app does, so the knob is set up that way; this side reads the same
// keys. Only ever touched on the main run loop, where the HID callback runs.
private var knobShiftDown = false

// On the knob tested on a Mac (Bluetooth, 04/12/2026) the Shift of Shift + F13
// is delivered after the F13 of the same report, so knobShiftDown is still
// false when F13 arrives. Values of one report carry the same timestamp, so
// each F13 press gets its own direction, which a Shift press with the same
// timestamp turns to left. The HID callback hands that object to the task that
// runs the action; several reports delivered in one go each keep their own.
private final class KnobF13Direction {
    var left: Bool
    init(left: Bool) { self.left = left }
}

private var knobPendingF13: (stamp: UInt64, direction: KnobF13Direction)?

private func knobInput(page: UInt32, usage: UInt32, intValue: Int, timestamp: UInt64 = 0) -> KnobInput? {
    if page == 0x0007, usage == 0x00e1 || usage == 0x00e5 { // left / right Shift of the knob
        knobShiftDown = intValue != 0
        if knobShiftDown, let pending = knobPendingF13, pending.stamp == timestamp {
            pending.direction.left = true
        }
        return nil
    }
    guard intValue != 0 else { return nil }

    switch page {
    case 0x0007:
        guard usage == 0x0068 else { return nil } // F13
        let direction = KnobF13Direction(left: knobShiftDown)
        knobPendingF13 = (timestamp, direction)
        return direction.left ? .pressRotateLeft : .pressRotateRight
    case 0x000c:
        switch usage {
        case 0x00e9: return .rotateRight
        case 0x00ea: return .rotateLeft
        case 0x00e2: return .press
        case 0x00cd: return .press // Play/Pause: what the knob tested on a Mac sends for a press
        case 0x006f: return .pressRotateRight
        case 0x0070: return .pressRotateLeft
        default: return nil
        }
    case 0x0001:
        switch usage {
        case 0x0037, 0x0038:
            return intValue > 0 ? .rotateRight : .rotateLeft
        default:
            return nil
        }
    case 0x0009:
        return .press
    default:
        return nil
    }
}

private func globalDefaultActions() -> [String: ActionConfig] {
    templateActions(.global)
}

private func templateActions(_ template: ActionTemplate) -> [String: ActionConfig] {
    switch template {
    case .global:
        // Volume on the knob, screen brightness on press + rotate.
        var actions = templateActions(.media)
        actions[KnobInput.pressRotateLeft.rawValue] = ActionConfig(type: "key", description: "Brightness Down", keys: ["brightness_down"], button: nil, clicks: nil, dx: nil, dy: nil, command: nil)
        actions[KnobInput.pressRotateRight.rawValue] = ActionConfig(type: "key", description: "Brightness Up", keys: ["brightness_up"], button: nil, clicks: nil, dx: nil, dy: nil, command: nil)
        return actions
    case .zoom:
        // Cmd -/=/0 zoom in most apps (browsers, Preview, Pages, Figma).
        return [
            KnobInput.rotateLeft.rawValue: shortcut("Zoom out", ["command", "-"]),
            KnobInput.rotateRight.rawValue: shortcut("Zoom in", ["command", "="]),
            KnobInput.press.rawValue: shortcut("Actual size", ["command", "0"]),
            KnobInput.pressRotateLeft.rawValue: volumeAction(up: false),
            KnobInput.pressRotateRight.rawValue: volumeAction(up: true)
        ]
    case .undo:
        return [
            KnobInput.rotateLeft.rawValue: shortcut("Undo", ["command", "z"]),
            KnobInput.rotateRight.rawValue: shortcut("Redo", ["command", "shift", "z"]),
            KnobInput.press.rawValue: shortcut("Save", ["command", "s"]),
            KnobInput.pressRotateLeft.rawValue: volumeAction(up: false),
            KnobInput.pressRotateRight.rawValue: volumeAction(up: true)
        ]
    case .desktops:
        // macOS's own shortcuts: Control+arrow between desktops (Spaces),
        // Control+Up for Mission Control, Command+` through the app's windows.
        return [
            KnobInput.rotateLeft.rawValue: shortcut("Desktop to the left", ["control", "left"]),
            KnobInput.rotateRight.rawValue: shortcut("Desktop to the right", ["control", "right"]),
            KnobInput.press.rawValue: shortcut("Mission Control", ["control", "up"]),
            KnobInput.pressRotateLeft.rawValue: shortcut("Previous window of the app", ["command", "shift", "`"]),
            KnobInput.pressRotateRight.rawValue: shortcut("Next window of the app", ["command", "`"])
        ]
    case .reader:
        return [
            KnobInput.rotateLeft.rawValue: ActionConfig(type: "scroll", description: "Scroll up", keys: nil, button: nil, clicks: nil, dx: 0, dy: 3, command: nil),
            KnobInput.rotateRight.rawValue: ActionConfig(type: "scroll", description: "Scroll down", keys: nil, button: nil, clicks: nil, dx: 0, dy: -3, command: nil),
            KnobInput.press.rawValue: shortcut("Next page", ["space"]),
            KnobInput.pressRotateLeft.rawValue: shortcut("Top", ["command", "up"]),
            KnobInput.pressRotateRight.rawValue: shortcut("Bottom", ["command", "down"])
        ]
    case .word:
        // Word for Mac: Cmd+[ / Cmd+] change the font size by one point.
        return [
            KnobInput.rotateLeft.rawValue: ActionConfig(type: "scroll", description: "Scroll up", keys: nil, button: nil, clicks: nil, dx: 0, dy: 3, command: nil),
            KnobInput.rotateRight.rawValue: ActionConfig(type: "scroll", description: "Scroll down", keys: nil, button: nil, clicks: nil, dx: 0, dy: -3, command: nil),
            KnobInput.press.rawValue: shortcut("Save", ["command", "s"]),
            KnobInput.pressRotateLeft.rawValue: shortcut("Font size down", ["command", "["]),
            KnobInput.pressRotateRight.rawValue: shortcut("Font size up", ["command", "]"])
        ]
    case .excel:
        // Excel for Mac: Control+Page Up / Page Down between sheets.
        return [
            KnobInput.rotateLeft.rawValue: shortcut("Row up", ["up"]),
            KnobInput.rotateRight.rawValue: shortcut("Row down", ["down"]),
            KnobInput.press.rawValue: shortcut("Save", ["command", "s"]),
            KnobInput.pressRotateLeft.rawValue: shortcut("Previous sheet", ["control", "pageup"]),
            KnobInput.pressRotateRight.rawValue: shortcut("Next sheet", ["control", "pagedown"])
        ]
    case .powerpoint:
        // PowerPoint for Mac: Page Up/Down change slide while editing and in
        // the show; Cmd+Return plays from the current slide.
        return [
            KnobInput.rotateLeft.rawValue: shortcut("Previous slide", ["pageup"]),
            KnobInput.rotateRight.rawValue: shortcut("Next slide", ["pagedown"]),
            KnobInput.press.rawValue: shortcut("Play from this slide", ["command", "return"]),
            KnobInput.pressRotateLeft.rawValue: volumeAction(up: false),
            KnobInput.pressRotateRight.rawValue: volumeAction(up: true)
        ]
    case .browser:
        // Volume stays on the knob; press + rotate walks the tabs.
        var actions = templateActions(.media)
        actions[KnobInput.pressRotateLeft.rawValue] = shortcut("Previous tab", ["control", "shift", "tab"])
        actions[KnobInput.pressRotateRight.rawValue] = shortcut("Next tab", ["control", "tab"])
        return actions
    case .coding:
        return [
            KnobInput.rotateLeft.rawValue: shortcut("Previous editor", ["command", "shift", "["]),
            KnobInput.rotateRight.rawValue: shortcut("Next editor", ["command", "shift", "]"]),
            KnobInput.press.rawValue: shortcut("Command palette", ["command", "shift", "p"]),
            // VS Code: F8 goes to the next problem, Shift+F8 to the previous.
            KnobInput.pressRotateLeft.rawValue: shortcut("Previous problem", ["shift", "f8"]),
            KnobInput.pressRotateRight.rawValue: shortcut("Next problem", ["f8"])
        ]
    case .media:
        return [
            KnobInput.rotateLeft.rawValue: ActionConfig(type: "key", description: "Volume Down", keys: ["volume_down"], button: nil, clicks: nil, dx: nil, dy: nil, command: nil),
            KnobInput.rotateRight.rawValue: ActionConfig(type: "key", description: "Volume Up", keys: ["volume_up"], button: nil, clicks: nil, dx: nil, dy: nil, command: nil),
            KnobInput.press.rawValue: ActionConfig(type: "key", description: "Play / Pause", keys: ["play_pause"], button: nil, clicks: nil, dx: nil, dy: nil, command: nil),
            KnobInput.pressRotateLeft.rawValue: shortcut("Previous Track", ["previous_track"]),
            KnobInput.pressRotateRight.rawValue: shortcut("Next Track", ["next_track"])
        ]
    case .design:
        return [
            KnobInput.rotateLeft.rawValue: shortcut("Smaller brush", ["["]),
            KnobInput.rotateRight.rawValue: shortcut("Larger brush", ["]"]),
            KnobInput.press.rawValue: shortcut("Brush tool", ["b"]),
            KnobInput.pressRotateLeft.rawValue: shortcut("Lower hardness", ["shift", "["]),
            KnobInput.pressRotateRight.rawValue: shortcut("Higher hardness", ["shift", "]"])
        ]
    case .editing:
        return [
            KnobInput.rotateLeft.rawValue: shortcut("Previous frame", ["left"]),
            KnobInput.rotateRight.rawValue: shortcut("Next frame", ["right"]),
            KnobInput.press.rawValue: shortcut("Play / Pause", ["space"]),
            KnobInput.pressRotateLeft.rawValue: shortcut("Big step back", ["shift", "left"]),
            KnobInput.pressRotateRight.rawValue: shortcut("Big step forward", ["shift", "right"])
        ]
    }
}

private func volumeAction(up: Bool) -> ActionConfig {
    ActionConfig(type: "key", description: up ? "Volume Up" : "Volume Down", keys: [up ? "volume_up" : "volume_down"], button: nil, clicks: nil, dx: nil, dy: nil, command: nil)
}

private func shortcut(_ description: String, _ keys: [String]) -> ActionConfig {
    ActionConfig(type: "shortcut", description: description, keys: keys, button: nil, clicks: nil, dx: nil, dy: nil, command: nil)
}

private func optionalString(_ binding: Binding<String?>) -> Binding<String> {
    Binding(
        get: { binding.wrappedValue ?? "" },
        set: { binding.wrappedValue = $0 }
    )
}

private func optionalInt(_ binding: Binding<Int?>, defaultValue: Int) -> Binding<Int> {
    Binding(
        get: { binding.wrappedValue ?? defaultValue },
        set: { binding.wrappedValue = $0 }
    )
}

private func deviceName(_ device: IOHIDDevice) -> String {
    let product = property(device, kIOHIDProductKey) ?? "unknown"
    let manufacturer = property(device, kIOHIDManufacturerKey) ?? "unknown"
    let serial = property(device, kIOHIDSerialNumberKey) ?? "unknown"
    return "\(product) / \(manufacturer) / \(serial)"
}

private func property(_ device: IOHIDDevice, _ key: String) -> String? {
    IOHIDDeviceGetProperty(device, key as CFString).map { "\($0)" }
}

private func intProperty(_ device: IOHIDDevice, _ key: String) -> Int? {
    IOHIDDeviceGetProperty(device, key as CFString).flatMap { $0 as? NSNumber }?.intValue
}

private func diagnosticHIDDevices() -> [String] {
    let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
    IOHIDManagerSetDeviceMatching(manager, [:] as CFDictionary)
    let openResult = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
    defer { IOHIDManagerClose(manager, IOOptionBits(kIOHIDOptionsTypeNone)) }

    guard openResult == kIOReturnSuccess,
          let devices = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice> else {
        return ["HID enumeration failed: 0x\(hex(UInt32(bitPattern: openResult), width: 8))"]
    }

    return devices.compactMap { device in
        let product = property(device, kIOHIDProductKey) ?? "unknown"
        let manufacturer = property(device, kIOHIDManufacturerKey) ?? "unknown"
        let serial = property(device, kIOHIDSerialNumberKey) ?? "unknown"
        let transport = property(device, kIOHIDTransportKey) ?? "unknown"
        let vendor = intProperty(device, kIOHIDVendorIDKey)
        let productNumber = intProperty(device, kIOHIDProductIDKey)
        let usagePage = intProperty(device, kIOHIDPrimaryUsagePageKey)
        let usage = intProperty(device, kIOHIDPrimaryUsageKey)
        let combined = "\(product) \(manufacturer) \(serial)".lowercased()
        let isTarget = vendor == vendorID && productNumber == productID
        let isSuspicious = combined.contains("anticater") || combined.contains("cxkj")

        guard isTarget || isSuspicious else { return nil }

        let vendorText = vendor.map { "0x\(hex($0, width: 4))" } ?? "unknown"
        let productText = productNumber.map { "0x\(hex($0, width: 4))" } ?? "unknown"
        let usagePageText = usagePage.map { "0x\(hex($0, width: 4))" } ?? "unknown"
        let usageText = usage.map { "0x\(hex($0, width: 4))" } ?? "unknown"
        return "product=\(product) manufacturer=\(manufacturer) serial=\(serial) transport=\(transport) vendor=\(vendorText) productID=\(productText) usagePage=\(usagePageText) usage=\(usageText)"
    }
    .sorted()
}

private func appName(bundle: Bundle, url: URL) -> String {
    let localizedName = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
    let bundleName = bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
    return localizedName ?? bundleName ?? url.deletingPathExtension().lastPathComponent
}

private func isVisibleApplication(bundle: Bundle) -> Bool {
    let backgroundOnly = bundle.object(forInfoDictionaryKey: "LSBackgroundOnly") as? Bool ?? false
    let uiElement = bundle.object(forInfoDictionaryKey: "LSUIElement") as? Bool ?? false
    return !backgroundOnly && !uiElement
}

private func appInfoFromBundleID(_ bundleID: String) -> AppInfo? {
    guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID),
          let bundle = Bundle(url: url) else {
        return nil
    }

    return AppInfo(
        bundleID: bundleID,
        name: appName(bundle: bundle, url: url),
        path: url.path,
        isRunning: NSWorkspace.shared.runningApplications.contains {
            $0.bundleIdentifier == bundleID && $0.activationPolicy == .regular
        }
    )
}

private func displayKeyList(_ keys: [String]) -> String {
    keys.map { displayKeyName($0) }.joined(separator: " + ")
}

private func actionSummary(_ action: ActionConfig) -> String {
    let desc = action.description?.trimmingCharacters(in: .whitespacesAndNewlines)
    if let desc, !desc.isEmpty {
        return desc
    }

    switch action.type {
    case "shortcut", "key":
        let keys = action.keys ?? []
        return keys.isEmpty ? "No key set" : displayKeyList(keys)
    case "mouse":
        return "Mouse \(displayMouseButton(action.button ?? "left")) · clicks: \(action.clicks ?? 1)"
    case "scroll":
        return "Horizontal \(action.dx ?? 0), vertical \(action.dy ?? 0)"
    case "shell":
        return action.command?.isEmpty == false ? "Run command" : "No command set"
    case "noop":
        return "Ignore this gesture"
    default:
        return "Unrecognized action"
    }
}

private func gestureSymbol(_ input: KnobInput) -> String {
    switch input {
    case .rotateLeft: return "↺"
    case .rotateRight: return "↻"
    case .press: return "●"
    case .pressRotateLeft: return "●↺"
    case .pressRotateRight: return "●↻"
    }
}

private func overlaySystemImage(for input: KnobInput) -> String {
    switch input {
    case .rotateLeft: return "arrow.counterclockwise"
    case .rotateRight: return "arrow.clockwise"
    case .press: return "circle.fill"
    case .pressRotateLeft: return "arrow.counterclockwise.circle.fill"
    case .pressRotateRight: return "arrow.clockwise.circle.fill"
    }
}

private func displayMouseButton(_ value: String) -> String {
    switch value.lowercased() {
    case "right": return "Right"
    case "middle", "center": return "Middle"
    default: return "Left"
    }
}

private func parseKeyList(_ text: String) -> [String] {
    text
        .replacingOccurrences(of: "+", with: ",")
        .split(separator: ",")
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        .compactMap { tokenFromDisplayName($0) }
}

private func displayKeyName(_ token: String) -> String {
    switch token.lowercased() {
    case "command", "cmd": return "⌘"
    case "control", "ctrl": return "⌃"
    case "option", "opt", "alt": return "⌥"
    case "shift": return "⇧"
    case "fn": return "fn"
    case "volume_down": return "Volume Down"
    case "volume_up": return "Volume Up"
    case "brightness_down": return "Brightness Down"
    case "brightness_up": return "Brightness Up"
    case "play_pause": return "Play/Pause"
    case "previous_track": return "Previous Track"
    case "next_track": return "Next Track"
    case "mute": return "Mute"
    case "return": return "Return"
    case "escape", "esc": return "Esc"
    case "left": return "Left"
    case "right": return "Right"
    case "up": return "Up"
    case "down": return "Down"
    case "space": return "Space"
    default:
        return token.count == 1 ? token.uppercased() : token
    }
}

private func tokenFromDisplayName(_ value: String) -> String? {
    let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }

    switch trimmed.lowercased() {
    case "⌘", "command", "cmd", "命令": return "command"
    case "⌃", "control", "ctrl", "控制": return "control"
    case "⌥", "option", "opt", "alt", "选项": return "option"
    case "⇧", "shift", "换挡", "上档": return "shift"
    case "fn", "功能": return "fn"
    case "降低音量": return "volume_down"
    case "提高音量": return "volume_up"
    case "播放/暂停", "播放", "暂停": return "play_pause"
    case "上一首", "上一个媒体项目": return "previous_track"
    case "下一首", "下一个媒体项目": return "next_track"
    case "静音": return "mute"
    case "回车", "return", "enter": return "return"
    case "退出", "escape", "esc": return "escape"
    case "左方向", "left": return "left"
    case "右方向", "right": return "right"
    case "上方向", "up": return "up"
    case "下方向", "down": return "down"
    case "空格", "space": return "space"
    case "volume down": return "volume_down"
    case "volume up": return "volume_up"
    case "brightness down": return "brightness_down"
    case "brightness up": return "brightness_up"
    case "play/pause": return "play_pause"
    case "previous track": return "previous_track"
    case "next track": return "next_track"
    default:
        return trimmed.lowercased()
    }
}

private func keyName(for event: NSEvent) -> String? {
    if let named = keyNameByCode[CGKeyCode(event.keyCode)] {
        return named
    }

    guard let characters = event.charactersIgnoringModifiers?.lowercased(),
          let first = characters.first else {
        return nil
    }

    return String(first)
}

private func clock() -> String {
    let formatter = DateFormatter()
    formatter.dateFormat = "HH:mm:ss"
    return formatter.string(from: Date())
}

private func hex<T: FixedWidthInteger>(_ value: T, width: Int) -> String {
    String(format: "%0\(width)x", UInt64(value))
}

private func userConfigURL() -> URL {
    let fm = FileManager.default
    let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
    return base
        .appendingPathComponent("ANTICATER Knob Control", isDirectory: true)
        .appendingPathComponent("app-mapping.json")
}

private func findProjectRoot() -> URL {
    let fm = FileManager.default
    var candidates: [URL] = []
    candidates.append(URL(fileURLWithPath: fm.currentDirectoryPath))

    if let env = ProcessInfo.processInfo.environment["ANTICATER_KNOB_HOME"] {
        candidates.append(URL(fileURLWithPath: env))
    }

    let executable = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
    var cursor = executable.deletingLastPathComponent()
    for _ in 0..<8 {
        candidates.append(cursor)
        cursor.deleteLastPathComponent()
    }

    for candidate in candidates {
        if fm.fileExists(atPath: candidate.appendingPathComponent("config/app-mapping.json").path)
            || fm.fileExists(atPath: candidate.appendingPathComponent("config/app-mapping.example.json").path) {
            return candidate
        }
    }

    return URL(fileURLWithPath: fm.currentDirectoryPath)
}
