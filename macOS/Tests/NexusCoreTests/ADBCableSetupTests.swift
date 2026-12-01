@testable import NexusMasterSync
import XCTest

final class ADBCableSetupTests: XCTestCase {
    func testOneAuthorizedPhoneOnTheCableIsReady() {
        let output = "List of devices attached\nRQCW308WKPA\tdevice\n"
        XCTAssertEqual(ADBCableSetup.plan(devicesOutput: output), .ready(serial: "RQCW308WKPA"))
    }

    func testAPhoneAlreadyOnTheNetworkIsNotACable() {
        let output = "List of devices attached\n192.168.3.31:5555\tdevice\n"
        XCTAssertEqual(ADBCableSetup.plan(devicesOutput: output), .noPhone)
    }

    func testWirelessDebuggingEntriesOfTheSamePhoneAreNotASecondCable() {
        let output = """
        List of devices attached
        RQCW308WKPA\tdevice
        192.168.0.217:5555\tdevice
        adb-RQCW308WKPA-ekE4CI._adb-tls-connect._tcp\tdevice

        """
        XCTAssertEqual(ADBCableSetup.plan(devicesOutput: output), .ready(serial: "RQCW308WKPA"))
    }

    func testAnUnauthorizedPhoneTellsThePersonToAllowDebugging() {
        let output = "List of devices attached\nRQCW308WKPA\tunauthorized\n"
        guard case .needsAuthorization(let message) = ADBCableSetup.plan(devicesOutput: output) else { return XCTFail("esperava needsAuthorization") }
        XCTAssertTrue(message.contains("Permitir depuração USB"))
    }

    func testNoPhoneAndSeveralPhonesAreTold() {
        XCTAssertEqual(ADBCableSetup.plan(devicesOutput: "List of devices attached\n\n"), .noPhone)
        let two = "List of devices attached\nAAA\tdevice\nBBB\tdevice\n"
        XCTAssertEqual(ADBCableSetup.plan(devicesOutput: two), .severalPhones)
    }

    func testTheWifiAddressComesFromTheWlanLine() {
        let output = """
        24: wlan0: <BROADCAST,MULTICAST,UP,LOWER_UP> mtu 1500 qdisc mq state UP group default qlen 3000
            inet 192.168.3.31/24 brd 192.168.3.255 scope global wlan0
               valid_lft forever preferred_lft forever
        """
        XCTAssertEqual(ADBCableSetup.wifiHost(fromIPOutput: output), "192.168.3.31")
    }

    func testLoopbackLinkLocalAndEmptyOutputGiveNoAddress() {
        XCTAssertNil(ADBCableSetup.wifiHost(fromIPOutput: ""))
        XCTAssertNil(ADBCableSetup.wifiHost(fromIPOutput: "inet 127.0.0.1/8 scope host lo"))
        XCTAssertNil(ADBCableSetup.wifiHost(fromIPOutput: "inet 169.254.10.2/16 scope global wlan0"))
        XCTAssertNil(ADBCableSetup.wifiHost(fromIPOutput: "inet6 fe80::1/64 scope link"))
    }

    func testTheNetworkAddressUsesPort5555() {
        XCTAssertEqual(ADBCableSetup.address(host: "192.168.3.31"), "192.168.3.31:5555")
    }
}
