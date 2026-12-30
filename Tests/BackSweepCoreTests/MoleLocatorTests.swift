import XCTest

@testable import BackSweepCore

/// If the search is wrong the whole app is useless: it says that Mole is missing when it is there,
/// or it tries to launch something that is not Mole.
final class MoleLocatorTests: XCTestCase {
    private var root: URL!
    private var homebrew: URL!
    private var usrLocal: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        homebrew = root.appendingPathComponent("opt/homebrew/bin")
        usrLocal = root.appendingPathComponent("usr/local/bin")
        for directory in [homebrew!, usrLocal!] {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: root)
    }

    private var locator: MoleLocator { MoleLocator(directories: [homebrew.path, usrLocal.path]) }

    private func install(in directory: URL, permissions: Int = 0o755) throws {
        let created = FileManager.default.createFile(
            atPath: directory.appendingPathComponent("mo").path, contents: Data("#!/bin/sh\n".utf8),
            attributes: [.posixPermissions: permissions])
        XCTAssertTrue(created)
    }

    func testLooksInBothFoldersBecauseAppsDoNotInheritTheShellPath() {
        XCTAssertEqual(MoleLocator.defaultDirectories, ["/opt/homebrew/bin", "/usr/local/bin"])
    }

    func testFindsMoleFromHomebrew() throws {
        try install(in: homebrew)
        XCTAssertEqual(locator.locate()?.path, homebrew.appendingPathComponent("mo").path)
    }

    func testFindsMoleFromItsOwnInstaller() throws {
        try install(in: usrLocal)
        XCTAssertEqual(locator.locate()?.path, usrLocal.appendingPathComponent("mo").path)
    }

    func testPrefersHomebrewWhenBothAreInstalled() throws {
        try install(in: usrLocal)
        try install(in: homebrew)
        XCTAssertEqual(locator.locate()?.path, homebrew.appendingPathComponent("mo").path)
    }

    func testReportsNothingWhenMoleIsNotInstalled() {
        XCTAssertNil(locator.locate())
    }

    func testReportsNothingWhenTheDirectoriesDoNotExist() {
        XCTAssertNil(MoleLocator(directories: [root.appendingPathComponent("missing").path]).locate())
    }

    func testSkipsAFileThatCannotBeExecuted() throws {
        try install(in: homebrew, permissions: 0o644)
        XCTAssertNil(locator.locate())
        try install(in: usrLocal)
        XCTAssertEqual(locator.locate()?.path, usrLocal.appendingPathComponent("mo").path)
    }

    func testSkipsADirectoryNamedMo() throws {
        try FileManager.default.createDirectory(
            at: homebrew.appendingPathComponent("mo"), withIntermediateDirectories: false)
        XCTAssertNil(locator.locate())
    }

    func testFollowsTheSymbolicLinkThatHomebrewCreates() throws {
        let cellar = root.appendingPathComponent("Cellar")
        try FileManager.default.createDirectory(at: cellar, withIntermediateDirectories: true)
        try install(in: cellar)
        let link = homebrew.appendingPathComponent("mo")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: cellar.appendingPathComponent("mo"))
        XCTAssertEqual(locator.locate()?.path, link.path)

        // `brew uninstall` can leave the link behind.
        try FileManager.default.removeItem(at: cellar)
        XCTAssertNil(locator.locate())
    }
}
