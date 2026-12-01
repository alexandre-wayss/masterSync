import NexusCore
@testable import NexusMasterSync
import XCTest

final class NotificationSyncTests: XCTestCase {
    @MainActor func testSculptureSignalUsesLiveAlertsAndSkipsReposts() {
        let sync = visibleSync()
        var peers: [String] = []
        sync.didReceiveNotice = { peers.append($0) }
        let live = notice("live", at: 10)
        sync.handle(live, peer: "phone")
        sync.handle(live, peer: "phone")
        var update = notice("quiet", at: 11)
        update.silent = true
        sync.handle(update, peer: "phone")
        var snapshot = Message("noticeSnapshot")
        snapshot.id = Wire.id()
        snapshot.offset = 0
        snapshot.more = false
        snapshot.notices = [notice("history", at: 12)]
        sync.handle(snapshot, peer: "phone")
        XCTAssertEqual(peers, ["phone"])
    }

    @MainActor func testSnapshotReconcilesOnlyItsPeerAndDismissWaitsForAndroid() throws {
        let sync = NotificationSync()
        sync.enabled = true
        sync.handle(notice("stale", at: 30), peer: "phone")
        sync.handle(notice("other", at: 40), peer: "other")

        var snapshot = Message("noticeSnapshot")
        snapshot.id = Wire.id()
        snapshot.offset = 0
        snapshot.more = true
        snapshot.notices = [notice("older", at: 10)]
        sync.handle(snapshot, peer: "phone")
        XCTAssertEqual(sync.notices.map(\.remoteID), ["other", "stale"])

        snapshot.offset = 1
        snapshot.more = false
        snapshot.notices = [notice("newer", at: 20)]
        sync.handle(snapshot, peer: "phone")
        XCTAssertEqual(sync.notices.map(\.remoteID), ["other", "newer", "older"])

        var command: Message?
        sync.send = { _, message in command = message }
        sync.dismiss(try XCTUnwrap(sync.notices.first { $0.remoteID == "newer" }))
        XCTAssertEqual(command?.type, "noticeDismiss")
        XCTAssertTrue(sync.notices.contains { $0.remoteID == "newer" })

        var removed = Message("noticeRemoved")
        removed.id = "newer"
        sync.handle(removed, peer: "phone")
        XCTAssertEqual(sync.notices.map(\.remoteID), ["other", "older"])
    }

    @MainActor private func visibleSync() -> NotificationSync {
        let sync = NotificationSync()
        sync.enabled = true
        sync.hideContent = false
        return sync
    }

    @MainActor func testHiddenFixedNoticeStaysHiddenUntilItChanges() throws {
        let sync = visibleSync()
        sync.handle(notice("fixed", at: 10, canDismiss: false, text: "tocando"), peer: "phone")
        sync.hide(try XCTUnwrap(sync.notices.first))
        XCTAssertTrue(sync.notices.isEmpty)

        sync.handle(notice("fixed", at: 11, canDismiss: false, text: "tocando"), peer: "phone")
        XCTAssertTrue(sync.notices.isEmpty)

        sync.handle(notice("fixed", at: 12, canDismiss: false, text: "outra música"), peer: "phone")
        XCTAssertEqual(sync.notices.map(\.body), ["outra música"])
    }

    @MainActor func testHiddenNoticeForgottenWhenRemoved() throws {
        let sync = visibleSync()
        sync.handle(notice("fixed", at: 10, canDismiss: false), peer: "phone")
        sync.hide(try XCTUnwrap(sync.notices.first))
        var removed = Message("noticeRemoved")
        removed.id = "fixed"
        sync.handle(removed, peer: "phone")

        sync.handle(notice("fixed", at: 20, canDismiss: false), peer: "phone")
        XCTAssertEqual(sync.notices.map(\.remoteID), ["fixed"])
    }

    @MainActor func testSnapshotKeepsHiddenNoticeHidden() throws {
        let sync = visibleSync()
        sync.handle(notice("fixed", at: 10, canDismiss: false), peer: "phone")
        sync.hide(try XCTUnwrap(sync.notices.first))

        var snapshot = Message("noticeSnapshot")
        snapshot.id = Wire.id()
        snapshot.offset = 0
        snapshot.more = false
        snapshot.notices = [notice("fixed", at: 10, canDismiss: false), notice("new", at: 30)]
        sync.handle(snapshot, peer: "phone")
        XCTAssertEqual(sync.notices.map(\.remoteID), ["new"])
    }

    @MainActor func testHiddenNoticeSurvivesReconnect() throws {
        let sync = visibleSync()
        sync.handle(notice("fixed", at: 10, canDismiss: false), peer: "phone")
        sync.hide(try XCTUnwrap(sync.notices.first))
        sync.removePeer("phone")

        var snapshot = Message("noticeSnapshot")
        snapshot.id = Wire.id()
        snapshot.offset = 0
        snapshot.more = false
        snapshot.notices = [notice("fixed", at: 10, canDismiss: false)]
        sync.handle(snapshot, peer: "phone")
        XCTAssertTrue(sync.notices.isEmpty)
    }

    @MainActor func testRedactedRepostKeepsHiddenNoticeHidden() throws {
        let sync = visibleSync()
        sync.handle(notice("fixed", at: 10, canDismiss: false, text: "tocando"), peer: "phone")
        sync.hide(try XCTUnwrap(sync.notices.first))
        var locked = notice("fixed", at: 11, canDismiss: false, text: "")
        locked.name = "Notificação recebida"
        sync.handle(locked, peer: "phone")
        XCTAssertTrue(sync.notices.isEmpty)
    }

    @MainActor func testHiddenWhileRedactedStaysHiddenWhenContentArrives() throws {
        let sync = visibleSync()
        var locked = notice("fixed", at: 10, canDismiss: false, text: "")
        locked.name = "Notificação recebida"
        sync.handle(locked, peer: "phone")
        sync.hide(try XCTUnwrap(sync.notices.first))

        sync.handle(notice("fixed", at: 11, canDismiss: false, text: "tocando"), peer: "phone")
        XCTAssertTrue(sync.notices.isEmpty)
        sync.handle(notice("fixed", at: 12, canDismiss: false, text: "outra música"), peer: "phone")
        XCTAssertEqual(sync.notices.map(\.body), ["outra música"])
    }

    @MainActor func testClearAllDismissesClearableAndHidesFixed() {
        let sync = visibleSync()
        var sent: [(String, Message)] = []
        sync.send = { peer, message in sent.append((peer, message)) }
        sync.handle(notice("clear", at: 10), peer: "phone")
        sync.handle(notice("fixed", at: 20, canDismiss: false), peer: "phone")
        sync.handle(notice("elsewhere", at: 30), peer: "other")

        sync.clearAll(peer: "phone")
        XCTAssertEqual(sent.map(\.0), ["phone"])
        XCTAssertEqual(sent.map(\.1.type), ["noticeDismiss"])
        XCTAssertEqual(sent.map(\.1.id), ["clear"])
        XCTAssertEqual(Set(sync.notices.map(\.remoteID)), ["clear", "elsewhere"])
    }

    @MainActor func testDiscardDismissesOnAndroidWhenAllowedAndHidesOtherwise() {
        let sync = visibleSync()
        var sent: [Message] = []
        sync.send = { _, message in sent.append(message) }
        sync.handle(notice("clear", at: 10), peer: "phone")
        sync.handle(notice("fixed", at: 20, canDismiss: false), peer: "phone")
        sync.handle(notice("keep", at: 30), peer: "phone")

        sync.discard(sync.notices.first { $0.remoteID == "clear" }!)
        sync.discard(sync.notices.first { $0.remoteID == "fixed" }!)
        XCTAssertEqual(sent.map(\.id), ["clear"])
        // "clear" leaves once the phone confirms; "fixed" is hidden on this Mac right away.
        XCTAssertEqual(Set(sync.notices.map(\.remoteID)), ["clear", "keep"])
    }

    // MARK: Verification codes

    @MainActor private func found(_ sync: NotificationSync) -> () -> [String] {
        var codes: [String] = []
        sync.didFindCode = { code, app in codes.append("\(app):\(code)") }
        return { codes }
    }

    private var nowMillis: Int64 { Int64(Date.now.timeIntervalSince1970 * 1000) }

    @MainActor func testACodeInTheTextIsAnnouncedOnce() {
        let sync = NotificationSync(); sync.enabled = true
        let codes = found(sync)
        let message = notice("a", at: nowMillis, text: "Seu código de verificação é 482 913")
        sync.handle(message, peer: "phone")
        sync.handle(message, peer: "phone")
        XCTAssertEqual(codes(), ["App:482913"])
    }

    @MainActor func testTheCodeSentByThePhoneWorksWhenTheTextIsHidden() {
        let sync = NotificationSync(); sync.enabled = true
        let codes = found(sync)
        var message = notice("b", at: nowMillis, text: "")
        message.name = "Notificação recebida"
        message.codeDetectionRevision = 2
        message.code = "739104"
        sync.handle(message, peer: "phone")
        XCTAssertEqual(codes(), ["App:739104"])
    }

    @MainActor func testLegacyAndroidGuessDoesNotCopyAnOrderNumber() {
        let sync = NotificationSync(); sync.enabled = true
        let codes = found(sync)
        var message = notice("legacy", at: nowMillis, text: "Confirmação do pedido 123456")
        message.code = "123456"
        sync.handle(message, peer: "phone")
        XCTAssertTrue(codes().isEmpty)

        message.text = "Código de verificação: 654321"
        sync.handle(message, peer: "phone")
        XCTAssertEqual(codes(), ["App:654321"])
    }

    @MainActor func testAnInvalidCodeFromThePhoneIsNotTrusted() {
        let sync = NotificationSync(); sync.enabled = true
        let codes = found(sync)
        var message = notice("c", at: nowMillis, text: "Olá")
        message.codeDetectionRevision = 2
        message.code = "12; rm -rf"
        sync.handle(message, peer: "phone")
        XCTAssertTrue(codes().isEmpty)
    }

    @MainActor func testOldNoticesNeverCopyACode() {
        let sync = NotificationSync(); sync.enabled = true
        let codes = found(sync)
        sync.handle(notice("d", at: nowMillis - 600_000, text: "Código 482913"), peer: "phone")
        XCTAssertTrue(codes().isEmpty)
    }

    @MainActor func testNoticesFromBlockedAppsAreIgnored() {
        let sync = NotificationSync(); sync.enabled = true
        sync.blocked = ["test.app"]
        let codes = found(sync)
        sync.handle(notice("e", at: nowMillis, text: "Código 482913"), peer: "phone")
        XCTAssertTrue(codes().isEmpty)
    }

    @MainActor func testPlainChatIsNotACode() {
        let sync = NotificationSync(); sync.enabled = true
        let codes = found(sync)
        sync.handle(notice("f", at: nowMillis, text: "bora às 1930 no futebol?"), peer: "phone")
        XCTAssertTrue(codes().isEmpty)
    }

    @MainActor func testAHiddenAppArrivesWithoutItsText() {
        let sync = NotificationSync(); sync.enabled = true; sync.hideContent = false
        sync.hiddenApps = ["test.app"]
        let codes = found(sync)
        sync.handle(notice("w1", at: nowMillis, text: "Código 482913"), peer: "phone")
        XCTAssertEqual(sync.notices.first?.title, "Conteúdo oculto")
        XCTAssertEqual(sync.notices.first?.body, "")
        XCTAssertEqual(sync.notices.first?.canReply, false)
        XCTAssertTrue(codes().isEmpty, "um app oculto não deve copiar códigos")
    }

    @MainActor func testOnlyTheHiddenConversationLosesItsText() {
        let sync = NotificationSync(); sync.enabled = true; sync.hideContent = false
        sync.hiddenConversations = [NotificationSync.conversationKey(group: "test.app", conversation: "mae")]
        var fromMom = notice("w1", at: nowMillis, text: "segredo")
        fromMom.conversation = "mae"
        fromMom.conversationName = "Mãe"
        var fromWork = notice("w2", at: nowMillis, text: "reunião às 10")
        fromWork.conversation = "trabalho"
        sync.handle(fromMom, peer: "phone")
        sync.handle(fromWork, peer: "phone")
        let mom = sync.notices.first { $0.remoteID == "w1" }
        XCTAssertEqual(mom?.body, "")
        XCTAssertEqual(mom?.conversationName, "Mãe")
        XCTAssertEqual(sync.notices.first { $0.remoteID == "w2" }?.body, "reunião às 10")
    }

    @MainActor func testANoticeSilentOnThePhoneIsListedButNeverAnnounced() {
        let sync = NotificationSync(); sync.enabled = true; sync.hideContent = false
        sync.style = .custom
        var banners: [String] = []
        sync.showCustomBanner = { banners.append($0.body) }
        var checking = notice("wa", at: nowMillis, text: "Procurando mensagens")
        checking.silent = true
        sync.handle(checking, peer: "phone")
        var removed = Message("noticeRemoved")
        removed.id = "wa"
        sync.handle(removed, peer: "phone")
        sync.handle(checking, peer: "phone")
        XCTAssertTrue(banners.isEmpty)
        XCTAssertEqual(sync.notices.first?.body, "Procurando mensagens")
    }

    @MainActor func testQuietUpdatesChangeTheListWithoutANewBanner() {
        let sync = NotificationSync(); sync.enabled = true; sync.hideContent = false
        sync.style = .custom
        var banners: [String] = []
        sync.showCustomBanner = { banners.append($0.body) }
        var charging = notice("battery", at: nowMillis, text: "20%")
        charging.quietUpdate = true
        sync.handle(charging, peer: "phone")
        charging.text = "21%"
        sync.handle(charging, peer: "phone")
        XCTAssertEqual(banners, ["20%"])
        XCTAssertEqual(sync.notices.first?.body, "21%")

        // A normal notice that changes (a new chat message) still alerts.
        var chat = notice("chat", at: nowMillis, text: "oi")
        sync.handle(chat, peer: "phone")
        chat.text = "tudo bem?"
        sync.handle(chat, peer: "phone")
        XCTAssertEqual(banners, ["20%", "oi", "tudo bem?"])
    }

    @MainActor func testChatMessagesUseTheCustomBannerWhenChosen() {
        let sync = NotificationSync()
        sync.style = .custom
        var shown: [NotificationSync.Notice] = []
        sync.showCustomBanner = { shown.append($0) }
        sync.postChatMessage(id: "m1", from: "Galaxy S23", text: "oi", peer: "phone")
        XCTAssertEqual(shown.map(\.body), ["oi"])
        XCTAssertEqual(shown.first?.group, NotificationSync.chatGroup)
        XCTAssertEqual(shown.first?.peer, "phone")
        XCTAssertEqual(shown.first?.canReply, true)

        sync.quiet = true
        sync.postChatMessage(id: "m2", from: "Galaxy S23", text: "de novo", peer: "phone")
        XCTAssertEqual(shown.count, 1)
    }

    private func notice(_ id: String, at: Int64, canDismiss: Bool = true, text: String = "t") -> Message {
        var message = Message("notice")
        message.id = id
        message.app = "App"
        message.group = "test.app"
        message.at = at
        message.name = "Título"
        message.text = text
        message.canDismiss = canDismiss
        return message
    }
}
