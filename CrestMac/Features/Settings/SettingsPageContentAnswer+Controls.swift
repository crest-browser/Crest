import Foundation

extension SettingsPageContentAnswer {
    // MARK: - Actions - Live controls

    /// Resolve an action against the latest enabled rows, even if an older snapshot is still visible.
    private func offered<Value>(_ match: (SettingsControl) -> Value?) throws -> Value {
        for section in sections {
            for row in section.rows where row.isEnabled {
                if let value = match(row.control) { return value }
            }
        }
        throw WireError.malformed("Unavailable settings row")
    }

    func require(_ surface: SettingsSurface) throws {
        let _: SettingsSurface = try offered { control in
            guard case .settingsSurfaceControl(let row) = control, row.surface == surface else { return nil }
            return surface
        }
    }

    func surface(in data: Data) throws -> SettingsSurface {
        let surface = try WireReader.payload(data, SettingsSurface.init(from:))
        try require(surface)
        return surface
    }

    func destination(in data: Data) throws -> SettingsDestination {
        let destination = try WireReader.payload(data, SettingsDestination.init(from:))
        return try offered { control in
            guard case .settingsDestinationControl(let row) = control, row.destination == destination else {
                return nil
            }
            return destination
        }
    }

    func spaceLink(in data: Data) throws -> SettingsSpaceLink {
        let id = try WireReader.payload(data) { try $0.readUUID() }
        return try offered { control in
            guard case .settingsSpaceLinksControl(let choices) = control else { return nil }
            return choices.links.first(where: { $0.spaceID == id })
        }
    }
}
