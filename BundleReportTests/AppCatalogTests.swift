import Testing
import Foundation
import AppKit

// MARK: - MachOArchitectures

@Suite("MachOArchitectures")
struct MachOArchitecturesTests {

    // MARK: Thin binaries

    @Test func arm64LittleEndian() {
        // Thin Mach-O: magic 0xCEFAEDFE (little-endian), cputype = 0x0C000001 (arm64 LE)
        let magic: [UInt8] = [0xCE, 0xFA, 0xED, 0xFE]
        let cpuType: [UInt8] = [0x0C, 0x00, 0x00, 0x01] // arm64 in little-endian = 0x0100_000C
        let data = Data(magic + cpuType)
        #expect(MachOArchitectures.read(from: data) == "Apple silicon (arm64)")
    }

    @Test func x86_64LittleEndian() {
        // Thin Mach-O: magic 0xCEFAEDFE (little-endian), cputype = 0x07000001 (x86_64 LE)
        let magic: [UInt8] = [0xCE, 0xFA, 0xED, 0xFE]
        let cpuType: [UInt8] = [0x07, 0x00, 0x00, 0x01] // x86_64 in little-endian = 0x0100_0007
        let data = Data(magic + cpuType)
        #expect(MachOArchitectures.read(from: data) == "Intel (x86_64)")
    }

    @Test func tooShortReturnsNil() {
        #expect(MachOArchitectures.read(from: Data([0xCE, 0xFA])) == nil)
    }

    @Test func emptyDataReturnsNil() {
        #expect(MachOArchitectures.read(from: Data()) == nil)
    }

    @Test func unknownMagicReturnsNil() {
        let data = Data([0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00])
        #expect(MachOArchitectures.read(from: data) == nil)
    }

    // MARK: Fat binaries

    @Test func fatBinaryUniversal() throws {
        // Fat Mach-O header: magic=0xCAFEBABE, nfat_arch=2, then two arch entries (20 bytes each)
        // arch[0]: cputype=0x0100_000C (arm64), arch[1]: cputype=0x0100_0007 (x86_64)
        var bytes = [UInt8]()
        // magic (big-endian)
        bytes += [0xCA, 0xFE, 0xBA, 0xBE]
        // nfat_arch = 2
        bytes += [0x00, 0x00, 0x00, 0x02]
        // arch entry 0: cputype arm64 (0x0100_000C), cpusubtype (4 bytes), offset (4), size (4), align (4)
        bytes += [0x01, 0x00, 0x00, 0x0C]
        bytes += [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
                  0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]
        // arch entry 1: cputype x86_64 (0x0100_0007)
        bytes += [0x01, 0x00, 0x00, 0x07]
        bytes += [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
                  0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]
        let result = MachOArchitectures.read(from: Data(bytes))
        let parts = result?.components(separatedBy: ", ") ?? []
        #expect(parts.contains("Apple silicon (arm64)"))
        #expect(parts.contains("Intel (x86_64)"))
    }
}

// MARK: - InstalledApp helpers

@Suite("InstalledApp")
struct InstalledAppTests {

    private func makeApp(short: String?, build: String?) -> InstalledApp {
        InstalledApp(
            url: URL(fileURLWithPath: "/Applications/Test.app"),
            name: "Test",
            bundleIdentifier: "com.test",
            shortVersion: short,
            buildVersion: build,
            architectures: nil,
            installationDate: nil,
            modificationDate: nil,
            minimumOSVersion: nil,
            isAppStoreApp: false,
            iconFileURL: nil,
            isQuarantined: false,
            copyright: nil
        )
    }

    @Test func versionDescriptionBothSame() {
        let app = makeApp(short: "1.0", build: "1.0")
        #expect(app.versionDescription == "1.0")
    }

    @Test func versionDescriptionDiffer() {
        let app = makeApp(short: "1.0", build: "42")
        #expect(app.versionDescription == "1.0 (42)")
    }

    @Test func versionDescriptionShortOnly() {
        let app = makeApp(short: "2.1", build: nil)
        #expect(app.versionDescription == "2.1")
    }

    @Test func versionDescriptionBuildOnly() {
        let app = makeApp(short: nil, build: "99")
        #expect(app.versionDescription == "99")
    }

    @Test func versionDescriptionNone() {
        let app = makeApp(short: nil, build: nil)
        #expect(app.versionDescription == nil)
    }

    @Test func sourceDescriptionAppStore() {
        let app = InstalledApp(
            url: URL(fileURLWithPath: "/Applications/Test.app"),
            name: "Test", bundleIdentifier: nil, shortVersion: nil, buildVersion: nil,
            architectures: nil, installationDate: nil, modificationDate: nil,
            minimumOSVersion: nil, isAppStoreApp: true, iconFileURL: nil,
            isQuarantined: false, copyright: nil
        )
        #expect(app.sourceDescription == "Mac App Store")
    }

    @Test func sourceDescriptionOutsideStore() {
        let app = makeApp(short: nil, build: nil)
        #expect(app.sourceDescription == "Outside App Store")
    }
}

// MARK: - AppLocation

@Suite("AppLocation")
struct AppLocationTests {
    private let home = "/Users/example"

    private func location(_ path: String) -> AppLocation {
        AppLocation(url: URL(fileURLWithPath: path), homeDirectory: home)
    }

    @Test(arguments: [
        ("/Applications/Example.app", false, false, false),
        ("/Applications/Utilities/Example.app", true, false, false),
        ("/System/Applications/Calculator.app", false, true, false),
        ("/System/Applications/Utilities/Terminal.app", true, true, false),
        ("/Users/example/Applications/Example.app", false, false, true),
        ("/Users/example/Applications/Utilities/Example.app", true, false, true),
        ("/Users/someone-else/Applications/Example.app", false, false, false),
    ])
    func classifiesPath(path: String, isUtility: Bool, isAppleDefault: Bool, isPersonal: Bool) {
        let location = location(path)
        #expect(location.isUtility == isUtility)
        #expect(location.isAppleDefault == isAppleDefault)
        #expect(location.isPersonal == isPersonal)
    }

    @Test func standardizesPathBeforeClassifying() {
        #expect(location("/System/Applications/../Applications/Utilities/Terminal.app").isUtility)
        #expect(location("/System/Applications/../Applications/Utilities/Terminal.app").isAppleDefault)
    }

    @Test func installedAppDerivesLocationFromURL() {
        let app = InstalledApp(
            url: URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app"),
            name: "Terminal", bundleIdentifier: nil, shortVersion: nil, buildVersion: nil,
            architectures: nil, installationDate: nil, modificationDate: nil,
            minimumOSVersion: nil, isAppStoreApp: false, iconFileURL: nil,
            isQuarantined: false, copyright: nil
        )
        #expect(app.location.isUtility)
        #expect(app.location.isAppleDefault)
        #expect(!app.location.isPersonal)
    }
}

// MARK: - AppListFilter

@Suite("AppListFilter")
struct AppListFilterTests {
    private static func app(_ path: String, _ name: String, _ bundleID: String?) -> InstalledApp {
        let url = URL(fileURLWithPath: path)
        return InstalledApp(
            url: url, name: name, bundleIdentifier: bundleID, shortVersion: nil, buildVersion: nil,
            architectures: nil, installationDate: nil, modificationDate: nil,
            minimumOSVersion: nil, isAppStoreApp: false, iconFileURL: nil,
            isQuarantined: false, copyright: nil,
            location: AppLocation(url: url, homeDirectory: "/Users/example")
        )
    }

    private let apps = [
        app("/Applications/Editor.app", "Editor", "com.example.editor"),
        app("/Applications/Utilities/Helper.app", "Helper", "com.example.helper"),
        app("/System/Applications/Calculator.app", "Calculator", "com.apple.calculator"),
        app("/System/Applications/Utilities/Terminal.app", "Terminal", "com.apple.Terminal"),
        app("/Users/example/Applications/Personal.app", "Personal", nil),
    ]

    private func names(_ filter: AppListFilter) -> [String] {
        filter.apply(to: apps).map(\.name)
    }

    private func filter(
        utilities: Bool = false, appleDefaults: Bool = true, personal: Bool = true, search: String = ""
    ) -> AppListFilter {
        AppListFilter(
            showUtilityApps: utilities, showAppleDefaultApps: appleDefaults,
            showPersonalApps: personal, searchText: search
        )
    }

    @Test func defaultsHideUtilitiesOnly() {
        #expect(names(filter()) == ["Editor", "Calculator", "Personal"])
    }

    @Test func showingEverythingKeepsScanOrder() {
        #expect(names(filter(utilities: true)) == ["Editor", "Helper", "Calculator", "Terminal", "Personal"])
    }

    @Test func hidingAppleDefaultsHidesSystemUtilitiesEvenWhenUtilitiesShow() {
        #expect(names(filter(utilities: true, appleDefaults: false)) == ["Editor", "Helper", "Personal"])
    }

    @Test func hidingPersonalApps() {
        #expect(names(filter(personal: false)) == ["Editor", "Calculator"])
    }

    @Test func searchMatchesNameIgnoringCase() {
        #expect(names(filter(search: "calc")) == ["Calculator"])
    }

    @Test func searchMatchesBundleIdentifier() {
        #expect(names(filter(search: "example.editor")) == ["Editor"])
    }

    @Test func searchSkipsAppsWithoutBundleIdentifierUnlessNameMatches() {
        #expect(names(filter(search: "com.")) == ["Editor", "Calculator"])
        #expect(names(filter(search: "pers")) == ["Personal"])
    }

    @Test func searchDoesNotRevealHiddenApps() {
        #expect(names(filter(search: "terminal")).isEmpty)
    }
}

// MARK: - RelatedFileFinder

@Suite("RelatedFileFinder")
struct RelatedFileFinderTests {

    @Test func emptyBundleIDReturnsNothing() {
        let app = InstalledApp(
            url: URL(fileURLWithPath: "/Applications/Test.app"),
            name: "Test", bundleIdentifier: nil, shortVersion: nil, buildVersion: nil,
            architectures: nil, installationDate: nil, modificationDate: nil,
            minimumOSVersion: nil, isAppStoreApp: false, iconFileURL: nil,
            isQuarantined: false, copyright: nil
        )
        #expect(RelatedFileFinder.discover(for: app).isEmpty)
    }

    @Test func blankBundleIDReturnsNothing() {
        let app = InstalledApp(
            url: URL(fileURLWithPath: "/Applications/Test.app"),
            name: "Test", bundleIdentifier: "", shortVersion: nil, buildVersion: nil,
            architectures: nil, installationDate: nil, modificationDate: nil,
            minimumOSVersion: nil, isAppStoreApp: false, iconFileURL: nil,
            isQuarantined: false, copyright: nil
        )
        #expect(RelatedFileFinder.discover(for: app).isEmpty)
    }

    @Test func nonExistentBundleIDFindsNothing() {
        let app = InstalledApp(
            url: URL(fileURLWithPath: "/Applications/Test.app"),
            name: "Test",
            bundleIdentifier: "com.bundlereport.tests.doesnotexist.ever.12345",
            shortVersion: nil, buildVersion: nil, architectures: nil,
            installationDate: nil, modificationDate: nil, minimumOSVersion: nil,
            isAppStoreApp: false, iconFileURL: nil, isQuarantined: false, copyright: nil
        )
        #expect(RelatedFileFinder.discover(for: app).isEmpty)
    }

    @Test func discoversPreferencesFile() throws {
        let bundleID = "com.bundlereport.tests.prefs.\(UUID().uuidString)"
        let prefsURL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Preferences/\(bundleID).plist")
        FileManager.default.createFile(atPath: prefsURL.path, contents: Data())
        defer { try? FileManager.default.removeItem(at: prefsURL) }

        let app = InstalledApp(
            url: URL(fileURLWithPath: "/Applications/Test.app"),
            name: "Test", bundleIdentifier: bundleID, shortVersion: nil, buildVersion: nil,
            architectures: nil, installationDate: nil, modificationDate: nil,
            minimumOSVersion: nil, isAppStoreApp: false, iconFileURL: nil,
            isQuarantined: false, copyright: nil
        )
        let results = RelatedFileFinder.discover(for: app)
        #expect(results.contains { $0.reason == "Preference file" })
    }
}

@Suite("AppSelection")
struct AppSelectionTests {
    private static func app(_ path: String, version: String? = nil) -> InstalledApp {
        InstalledApp(
            url: URL(fileURLWithPath: path), name: "App", bundleIdentifier: nil,
            shortVersion: version, buildVersion: nil, architectures: nil,
            installationDate: nil, modificationDate: nil, minimumOSVersion: nil,
            isAppStoreApp: false, iconFileURL: nil, isQuarantined: false, copyright: nil,
            location: AppLocation(url: URL(fileURLWithPath: path), homeDirectory: "/Users/example")
        )
    }

    private let first = app("/Applications/First.app")
    private let second = app("/Applications/Second.app")

    @Test func keepsSelectionWhenAppIsStillInstalled() {
        let result = AppSelection.resolve(current: second.url, in: [first, second], visible: [first, second])
        #expect(result == second.url)
    }

    @Test func keepsSelectionWhenVersionChanges() {
        let updated = Self.app("/Applications/Second.app", version: "2.0")
        let result = AppSelection.resolve(current: second.url, in: [first, updated], visible: [first, updated])
        #expect(result == second.url)
    }

    @Test func keepsSelectionHiddenByFilter() {
        let result = AppSelection.resolve(current: second.url, in: [first, second], visible: [first])
        #expect(result == second.url)
    }

    @Test func clearsSelectionWhenAppIsRemoved() {
        let result = AppSelection.resolve(current: second.url, in: [first], visible: [first])
        #expect(result == nil)
    }

    @Test func selectsFirstVisibleAppWhenNothingIsSelected() {
        let result = AppSelection.resolve(current: nil, in: [first, second], visible: [second])
        #expect(result == second.url)
    }

    @Test func staysEmptyWhenNothingIsVisible() {
        #expect(AppSelection.resolve(current: nil, in: [first], visible: []) == nil)
    }
}

@Suite("AppIconCache")
@MainActor
struct AppIconCacheTests {
    private final class Counter { var loads: [URL] = [] }

    private func makeCache(_ counter: Counter) -> AppIconCache {
        AppIconCache { url in
            counter.loads.append(url)
            return NSImage(size: NSSize(width: 1, height: 1))
        }
    }

    private let editor = URL(fileURLWithPath: "/Applications/Editor.app")
    private let helper = URL(fileURLWithPath: "/Applications/Helper.app")

    @Test func loadsEachIconOnce() {
        let counter = Counter()
        let cache = makeCache(counter)
        let first = cache.icon(for: editor)
        let second = cache.icon(for: editor)
        #expect(first === second)
        #expect(counter.loads == [editor])
    }

    @Test func keepsIconsSeparatePerApp() {
        let counter = Counter()
        let cache = makeCache(counter)
        #expect(cache.icon(for: editor) !== cache.icon(for: helper))
        #expect(counter.loads == [editor, helper])
    }

    @Test func reloadsAfterRemoveAll() {
        let counter = Counter()
        let cache = makeCache(counter)
        _ = cache.icon(for: editor)
        cache.removeAll()
        _ = cache.icon(for: editor)
        #expect(counter.loads == [editor, editor])
    }
}
