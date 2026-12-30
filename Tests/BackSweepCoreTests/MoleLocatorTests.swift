import XCTest

@testable import BackSweepCore

/// If the search is wrong the whole app is useless: it says that Mole is missing when it is there,
/// or it tries to launch something that is not Mole.
final class MoleLocatorTests: XCTestCase {
    private var root: URL!
    private var appleSilicon: URL!
    private var intel: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        appleSilicon = root.appendingPathComponent("opt/homebrew/bin")
        intel = root.appendingPathComponent("usr/local/bin")
        for directory in [appleSilicon!, intel!] {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: root)
    }

    private var locator: MoleLocator { MoleLocator(directories: [appleSilicon.path, intel.path]) }

    private func install(in directory: URL, permissions: Int = 0o755) throws {
        let created = FileManager.default.createFile(
            atPath: directory.appendingPathComponent("mo").path, contents: Data("#!/bin/sh\n".utf8),
            attributes: [.posixPermissions: permissions])
        XCTAssertTrue(created)
    }

    func testLooksInBothHomebrewPrefixesBecauseAppsDoNotInheritTheShellPath() {
        XCTAssertEqual(MoleLocator.defaultDirectories, ["/opt/homebrew/bin", "/usr/local/bin"])
    }

    func testFindsMoleOnAppleSilicon() throws {
        try install(in: appleSilicon)
        XCTAssertEqual(locator.locate()?.path, appleSilicon.appendingPathComponent("mo").path)
    }

    func testFindsMoleOnIntel() throws {
        try install(in: intel)
        XCTAssertEqual(locator.locate()?.path, intel.appendingPathComponent("mo").path)
    }

    func testPrefersTheNativeHomebrewWhenBothAreInstalled() throws {
        try install(in: intel)
        try install(in: appleSilicon)
        XCTAssertEqual(locator.locate()?.path, appleSilicon.appendingPathComponent("mo").path)
    }

    func testReportsNothingWhenMoleIsNotInstalled() {
        XCTAssertNil(locator.locate())
    }

    func testReportsNothingWhenTheDirectoriesDoNotExist() {
        XCTAssertNil(MoleLocator(directories: [root.appendingPathComponent("missing").path]).locate())
    }

    func testSkipsAFileThatCannotBeExecuted() throws {
        try install(in: appleSilicon, permissions: 0o644)
        XCTAssertNil(locator.locate())
        try install(in: intel)
        XCTAssertEqual(locator.locate()?.path, intel.appendingPathComponent("mo").path)
    }

    func testSkipsADirectoryNamedMo() throws {
        try FileManager.default.createDirectory(
            at: appleSilicon.appendingPathComponent("mo"), withIntermediateDirectories: false)
        XCTAssertNil(locator.locate())
    }

    func testFollowsTheSymbolicLinkThatHomebrewCreates() throws {
        let cellar = root.appendingPathComponent("Cellar")
        try FileManager.default.createDirectory(at: cellar, withIntermediateDirectories: true)
        try install(in: cellar)
        let link = appleSilicon.appendingPathComponent("mo")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: cellar.appendingPathComponent("mo"))
        XCTAssertEqual(locator.locate()?.path, link.path)

        // `brew uninstall` can leave the link behind.
        try FileManager.default.removeItem(at: cellar)
        XCTAssertNil(locator.locate())
    }
}
