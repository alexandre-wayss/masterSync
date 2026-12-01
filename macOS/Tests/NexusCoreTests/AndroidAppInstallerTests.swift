@testable import NexusMasterSync
import XCTest

final class AndroidAppInstallerTests: XCTestCase {
    private let sums = """
    a1b2c3d4e5f60718293a4b5c6d7e8f90a1b2c3d4e5f60718293a4b5c6d7e8f90  MasterSync-Android-Completo.apk
    ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff  MasterSync-Android-Direto.apk
    0000000000000000000000000000000000000000000000000000000000000000  MasterSync-macOS.dmg
    """

    func testFindsTheHashOfTheCompleteApp() {
        XCTAssertEqual(AndroidAppInstaller.checksum(for: "MasterSync-Android-Completo.apk", in: sums),
                       "a1b2c3d4e5f60718293a4b5c6d7e8f90a1b2c3d4e5f60718293a4b5c6d7e8f90")
    }

    func testAMissingFileOrABrokenLineHasNoHash() {
        XCTAssertNil(AndroidAppInstaller.checksum(for: "MasterSync-Android-Completo-debug.apk", in: sums))
        XCTAssertNil(AndroidAppInstaller.checksum(for: "x.apk", in: "nada-hex  x.apk"))
    }

    func testTheSignedNameComesBeforeTheDebugOne() {
        XCTAssertEqual(AndroidAppInstaller.completeAppNames, ["MasterSync-Android-Completo.apk", "MasterSync-Android-Completo-debug.apk"])
    }

    func testInstallOutputs() {
        XCTAssertEqual(AndroidAppInstaller.outcome(fromInstallOutput: "Performing Streamed Install\nSuccess\n"), .installed)
        XCTAssertEqual(AndroidAppInstaller.outcome(fromInstallOutput:
            "Failure [INSTALL_FAILED_UPDATE_INCOMPATIBLE: Existing package com.nexus.mastersync signatures do not match newer version; ignoring!]"),
            .signatureMismatch)
        guard case .failed(let text) = AndroidAppInstaller.outcome(fromInstallOutput: "Failure [INSTALL_FAILED_VERIFICATION_FAILURE]") else {
            return XCTFail("esperava failed")
        }
        XCTAssertFalse(text.isEmpty)
        guard case .failed = AndroidAppInstaller.outcome(fromInstallOutput: "") else { return XCTFail("saída vazia não é sucesso") }
    }

    func testTheDirectAppIsSpottedInThePackageList() {
        XCTAssertTrue(AndroidAppInstaller.hasDirectApp(packageList: "package:com.whatsapp\npackage:com.nexus.mastersync.direct\n"))
        XCTAssertFalse(AndroidAppInstaller.hasDirectApp(packageList: "package:com.nexus.mastersync\n"))
    }

    func testDownloadPercentIsWholeAndUnknownWithoutSize() {
        XCTAssertNil(AndroidAppInstaller.percent(received: 10, expected: -1))
        XCTAssertEqual(AndroidAppInstaller.percent(received: 0, expected: 200), 0)
        XCTAssertEqual(AndroidAppInstaller.percent(received: 99, expected: 200), 49)
        XCTAssertEqual(AndroidAppInstaller.percent(received: 200, expected: 200), 100)
    }

    func testTheCompleteAppOpensInItsQrReader() {
        XCTAssertEqual(AndroidAppInstaller.openForPairingCommand,
                       "am start -n com.nexus.mastersync/com.nexus.mastersync.MainActivity --ez read-qr true")
    }
}
