import AppKit

/// A rendered Space tab belongs to the profile the person opened. A lock, deletion,
/// profile change or retired document invalidates its pending requests too.
@MainActor
final class BrowserSpaceSettingsSession: BrowserPageSession {
    // MARK: - Types

    struct Confirmation {
        let change: SettingsConfirmedCommit
        let accept: () -> Void
    }

    // MARK: - Variables

    private let browser: BrowserStore
    private let access: BrowserSpaceAccessController
    private let permissions: BrowserSitePermissionCenter
    private let question: SettingsSpaceTabContent
    private let assignment: BrowserSpaceRuntimeAssignment
    private let select: (SettingsDestination) -> Void
    private let present: (SettingsSurface) -> Void
    private let confirm: (Confirmation) -> Void
    private lazy var downloads = BrowserSpaceDownloadSettingsModel()
    private var refresh: (@MainActor () -> Void)?
    private var menu: NSMenu?
    private var updating = false

    var core: CrestCore { browser.core }
    var document: BrowserInternalPage.Document { .spaceSettings(question.spaceID, question.tab) }

    private var current: SpaceModel? {
        guard refresh != nil, browser.profileSettingsBrowser.family.workspaceID == question.workspaceID,
            let space = browser.spaceModel(matching: assignment), !access.isLocked(space)
        else { return nil }
        return space
    }

    // MARK: - Initializers

    init(
        browser: BrowserStore, space: SpaceModel, tab: SettingsSpaceTab,
        access: BrowserSpaceAccessController, permissions: BrowserSitePermissionCenter,
        select: @escaping (SettingsDestination) -> Void, present: @escaping (SettingsSurface) -> Void,
        confirm: @escaping (Confirmation) -> Void
    ) {
        self.browser = browser
        self.access = access
        self.permissions = permissions
        self.select = select
        self.present = present
        self.confirm = confirm
        assignment = BrowserSpaceRuntimeAssignment(space: space)
        question = SettingsSpaceTabContent(
            tab: tab, workspaceID: browser.profileSettingsBrowser.family.workspaceID,
            spaceID: space.id, systemFeatures: [])
    }

    // MARK: - Actions - Reading

    func follow(owner: AnyObject, refresh: @escaping @MainActor () -> Void) {
        self.refresh = refresh
        core.follow(question, owner: owner, refresh: refresh)
    }

    func retire() {
        refresh = nil
        menu?.cancelTracking()
    }

    func snapshot() throws -> Data {
        guard let space = current else { throw WireError.malformed("Unavailable Space") }
        var writer = WireWriter()
        SettingsDestination.spaces.encode(into: &writer)
        question.tab.encode(into: &writer)
        switch question.tab {
        case .browsing:
            downloads.refresh(for: space.id)
            SpaceBrowsingSnapshot(
                spaceID: space.id, folderName: downloads.chosenDirectoryName, folderError: downloads.errorMessage
            ).encode(into: &writer)
        case .privacy:
            SpacePrivacySnapshot(
                lockTitle: String(localized: BrowserSpaceLockMethod.current.toggleTitle),
                requiresAuthentication: space.settings.requiresAuthentication, updating: updating,
                records: core.state.offers(.permissions) ? permissions.records(in: space.id) : []
            ).encode(into: &writer)
        default: throw WireError.malformed("Unavailable Space tab")
        }
        return try writer.payload(appending: core.encodedAnswer(question))
    }

    // MARK: - Actions - Responding

    func respond(
        to message: BrowserInternalPage.Message, data: Data, in view: NSView,
        reply: @escaping @MainActor (Data) -> Void
    ) throws {
        if message == .menu {
            try openMenu(data, in: view)
            reply(Data())
        } else {
            reply(try respond(to: message, data: data))
        }
    }

    func respond(to message: BrowserInternalPage.Message, data: Data) throws -> Data {
        guard let space = current else { throw WireError.malformed("Unavailable Space") }
        switch message {
        case .edit:
            return try edit(try WireReader.payload(data, CoreCodec.decodeIntent(from:)), in: space)
        case .open:
            select(try core.query(question).destination(in: data))
        case .request:
            let required = try WireReader.payload(data) { try $0.readBool() }
            try core.query(question).require(.spaceLock)
            guard !updating, required != space.settings.requiresAuthentication else { break }
            updating = true
            refresh?()
            Task { [weak self] in await self?.updateLock(required) }
        case .surface:
            let surface = try core.query(question).surface(in: data)
            switch surface {
            case .downloadLocation:
                Task { [weak self] in await self?.chooseFolder() }
            case .websiteData, .clearBrowsingData:
                present(surface)
            default: throw WireError.malformed("Unavailable Space control")
            }
        default: throw WireError.malformed("Unavailable Space action")
        }
        return Data()
    }

    // MARK: - Actions - Editing

    private func edit(_ intent: any Intent, in space: SpaceModel) throws -> Data {
        let request = SettingsSpaceTabEdit(
            tab: question.tab, workspaceID: question.workspaceID, spaceID: space.id,
            profileID: assignment.profileID, edit: intent)
        switch try core.query(request).change {
        case .settingsImmediateCommit(let change):
            if change.intent is SetSpaceDownloadFolder {
                downloads.resetDirectory(for: space.id)
                refresh?()
                return Data()
            }
            return send(change.intent)
        case .settingsConfirmedCommit(let asked):
            confirm(
                Confirmation(change: asked) { [weak self] in
                    guard let self, current != nil,
                        case .settingsConfirmedCommit(let change) = try? core.query(request).change,
                        asked.title == change.title, asked.message == change.message,
                        asked.confirmTitle == change.confirmTitle, asked.isDestructive == change.isDestructive
                    else { return }
                    _ = send(change.intent)
                })
            return Data()
        default: throw WireError.malformed("Unavailable Space edit")
        }
    }

    private func chooseFolder() async {
        guard let space = current else { return }
        await downloads.chooseDirectory(for: space) { self.current != nil }
        refresh?()
    }

    private func updateLock(_ required: Bool) async {
        defer {
            updating = false
            refresh?()
        }
        guard let space = current, space.settings.requiresAuthentication != required else { return }
        await access.updatePolicy(required ? .deviceOwnerAuthentication : .open, matching: assignment, in: browser)
    }

    // MARK: - Actions - Permissions

    private func openMenu(_ data: Data, in view: NSView) throws {
        let request = try WireReader.payload(data, SpacePermissionMenuRequest.init(from:))
        let point = NSPoint(x: request.x, y: view.isFlipped ? request.y : view.bounds.height - request.y)
        guard let space = current, view.bounds.contains(point), view.window?.isKeyWindow == true,
            let record = permissions.records(in: space.id).first(where: { $0.id == request.recordID })
        else { return }
        try core.query(question).require(.savedSitePermissions)
        let rows = try core.query(SitePermissionRecordMenu(spaceID: space.id, recordID: record.id)).rows
        guard !rows.isEmpty else { return }
        var selected: MenuChoice?
        menu = CoreAppKitMenu(rows: rows) { selected = $0 }.make()
        menu?.popUp(positioning: nil, at: point, in: view)
        menu = nil
        guard let selected, current != nil, view.window?.isKeyWindow == true,
            permissions.records(in: space.id).contains(record)
        else { return }
        try core.query(question).require(.savedSitePermissions)
        core.choose(selected)
    }
}
