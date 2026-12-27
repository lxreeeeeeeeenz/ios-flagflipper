import SwiftUI
import Foundation

struct SolariumKey: Identifiable {
    let id: String
    let label: String
    let value: NSObject
    let springboard: Bool
    init(_ key: String, _ label: String, bool val: Bool, sb: Bool = false) {
        self.id = key; self.label = label; self.value = NSNumber(value: val); self.springboard = sb
    }
    init(_ key: String, _ label: String, double val: Double, sb: Bool = false) {
        self.id = key; self.label = label; self.value = NSNumber(value: val); self.springboard = sb
    }
}

enum SolariumManager {
    static let globalPrefsPath = "/private/var/mobile/Library/Preferences/.GlobalPreferences.plist"
    static let sbPrefsPath = "/private/var/mobile/Library/Preferences/com.apple.springboard.plist"
    static let prefsDir = "/private/var/mobile/Library/Preferences"

    static let primary: [SolariumKey] = [
        SolariumKey("com.apple.SwiftUI.DisableSolarium", "Disable Liquid Glass (SwiftUI)", bool: true),
        SolariumKey("SolariumForceFallback", "Solarium Force Fallback", bool: true),
        SolariumKey("UISolariumForceFallback", "UIKit Solarium Fallback", bool: true),
        SolariumKey("com.apple.SwiftUI.IgnoreSolariumLinkedOnCheck", "Ignore Linked-On Check", bool: true),
    ]
    static let border: [SolariumKey] = [
        SolariumKey("UISolariumFloatingContentViewUnfocusedBorderOpacity", "Border Opacity to 0", double: 0.0),
        SolariumKey("UISolariumFloatingContentViewUnfocusedBorderWidth", "Border Width to 0", double: 0.0),
        SolariumKey("UISolariumFloatingContentViewSpecularHighlightOpacity", "Specular Highlight to 0", double: 0.0),
        SolariumKey("SolariumDisableOuterRefraction", "Disable Outer Refraction", bool: true),
        SolariumKey("SolariumAllowHDR", "Disallow HDR", bool: false),
    ]
    static let springboard: [SolariumKey] = [
        SolariumKey("SBDisableFolderSpecular", "Disable Folder Specular", bool: true, sb: true),
        SolariumKey("SBUseFlatIconsEverywhere", "Flat Icons Everywhere", bool: true, sb: true),
        SolariumKey("SBDisableSpecularEverywhere", "Disable All Specular", bool: true, sb: true),
        SolariumKey("SBDisableSpecularEverywhereUsingLSSAssertion", "Disable Specular (LSS)", bool: true, sb: true),
        SolariumKey("SBDisableDockSpecular", "Disable Dock Specular", bool: true, sb: true),
        SolariumKey("SBDisableWidgetSpecular", "Disable Widget Specular", bool: true, sb: true),
        SolariumKey("SBExcludeAllClearGlassShadows", "Remove Glass Shadows", bool: true, sb: true),
        SolariumKey("SBDisallowGlassButtons", "Disallow Glass Buttons", bool: true, sb: true),
        SolariumKey("SBDisableGlassDock", "Classic Dock (no glass)", bool: true, sb: true),
        SolariumKey("SBDisallowGlassTime", "Classic Lock Screen Clock", bool: true, sb: true),
        SolariumKey("SBDisallowGlassLockScreen", "Classic Lock Screen", bool: true, sb: true),
        SolariumKey("SBExcludeDockShadow", "Remove Dock Shadow", bool: true, sb: true),
        SolariumKey("SBExcludeSearchShadow", "Remove Search Shadow", bool: true, sb: true),
    ]
    static var allKeys: [SolariumKey] { primary + border + springboard }

    static func applyAll() -> String {
        _ = FFTerminusWriteSessionBegin()
        defer { _ = FFTerminusWriteSessionEnd() }
        var log = [String]()
        var dirStat = Darwin.stat()
        lstat(prefsDir, &dirStat)
        let origUid = dirStat.st_uid
        let origGid = dirStat.st_gid
        let myUid = getuid()
        let myGid = getgid()
        _ = FFFileSetOwner(prefsDir, myUid, myGid)
        let gOk = writePlist(path: globalPrefsPath, keys: allKeys)
        log.append("GlobalPreferences: \(gOk ? "OK" : "FAIL")")
        let sbKeys = allKeys.filter { $0.springboard }
        let sOk = writePlist(path: sbPrefsPath, keys: sbKeys)
        log.append("SpringBoard prefs: \(sOk ? "OK" : "FAIL")")
        let managedDir = "/private/var/Managed Preferences/mobile"
        var mStat = Darwin.stat()
        if lstat(managedDir, &mStat) == 0 {
            _ = FFFileSetOwner(managedDir, myUid, myGid)
            let mPath = managedDir + "/com.apple.springboard.plist"
            let mOk = writePlist(path: mPath, keys: sbKeys)
            log.append("Managed SB: \(mOk ? "OK" : "FAIL")")
            _ = FFFileSetOwner(managedDir, mStat.st_uid, mStat.st_gid)
        }
        _ = FFFileSetOwner(prefsDir, origUid, origGid)
        return log.joined(separator: "\n")
    }

    static func removeAll() -> String {
        _ = FFTerminusWriteSessionBegin()
        defer { _ = FFTerminusWriteSessionEnd() }
        var log = [String]()
        var dirStat = Darwin.stat()
        lstat(prefsDir, &dirStat)
        let origUid = dirStat.st_uid
        let origGid = dirStat.st_gid
        _ = FFFileSetOwner(prefsDir, getuid(), getgid())
        let gOk = removePlistKeys(path: globalPrefsPath, keys: allKeys)
        log.append("GlobalPreferences: \(gOk ? "OK" : "FAIL")")
        let sbKeys = allKeys.filter { $0.springboard }
        let sOk = removePlistKeys(path: sbPrefsPath, keys: sbKeys)
        log.append("SpringBoard prefs: \(sOk ? "OK" : "FAIL")")
        let managedDir = "/private/var/Managed Preferences/mobile"
        var mStat = Darwin.stat()
        if lstat(managedDir, &mStat) == 0 {
            _ = FFFileSetOwner(managedDir, getuid(), getgid())
            let mPath = managedDir + "/com.apple.springboard.plist"
            let mOk = removePlistKeys(path: mPath, keys: sbKeys)
            log.append("Managed SB: \(mOk ? "OK" : "FAIL")")
            _ = FFFileSetOwner(managedDir, mStat.st_uid, mStat.st_gid)
        }
        _ = FFFileSetOwner(prefsDir, origUid, origGid)
        return log.joined(separator: "\n")
    }

    private static func writePlist(path: String, keys: [SolariumKey]) -> Bool {
        let dict: NSMutableDictionary
        if let existing = NSMutableDictionary(contentsOfFile: path) { dict = existing }
        else { dict = NSMutableDictionary() }
        for k in keys { dict[k.id] = k.value }
        return dict.write(toFile: path, atomically: false)
    }
    private static func removePlistKeys(path: String, keys: [SolariumKey]) -> Bool {
        guard let dict = NSMutableDictionary(contentsOfFile: path) else { return false }
        for k in keys { dict.removeObject(forKey: k.id) }
        return dict.write(toFile: path, atomically: false)
    }
}

struct SolariumView: View {
    @State private var log = ""
    @State private var showAlert = false
    @State private var alertMsg = ""
    var body: some View {
        List {
            Section { Text("Granular preference keys to disable Liquid Glass without breaking functionality.").font(.caption).foregroundColor(.secondary) }
            Section("Primary") { ForEach(SolariumManager.primary) { k in Label(k.label, systemImage: "checkmark.circle.fill") } }
            Section("Border & Specular") { ForEach(SolariumManager.border) { k in Label(k.label, systemImage: "checkmark.circle.fill") } }
            Section("SpringBoard") { ForEach(SolariumManager.springboard) { k in Label(k.label, systemImage: "checkmark.circle.fill") } }
            Section {
                Button { log = SolariumManager.applyAll(); alertMsg = "Applied \(SolariumManager.allKeys.count) keys. Reboot to take effect."; showAlert = true } label: {
                    HStack { Spacer(); Label("Apply All (\(SolariumManager.allKeys.count) keys)", systemImage: "paintbrush.fill").font(.headline); Spacer() }
                }.buttonStyle(.borderedProminent).tint(.blue).listRowBackground(Color.clear)
                Button(role: .destructive) { log = SolariumManager.removeAll(); alertMsg = "Removed all keys. Reboot to restore Liquid Glass."; showAlert = true } label: {
                    HStack { Spacer(); Label("Remove All (Restore Glass)", systemImage: "arrow.uturn.backward"); Spacer() }
                }.listRowBackground(Color.clear)
            }
            if !log.isEmpty { Section("Result") { Text(log).font(.system(.caption, design: .monospaced)) } }
        }
        .navigationTitle("Solarivm")
        .alert("Solarivm", isPresented: $showAlert) { Button("OK", role: .cancel) {} } message: { Text(alertMsg) }
    }
}

@main
struct FlagFlipperApp: App {
    var body: some Scene {
        WindowGroup {
            TabView {
                NavigationStack { FlagFlipperView() }.tabItem { Label("Flags", systemImage: "flag.fill") }
                NavigationStack { SolariumView() }.tabItem { Label("Solarivm", systemImage: "sun.max.fill") }
            }
        }
    }
}
