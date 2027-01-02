/// How a piece or command appears in a wide touch layout.
enum MobileLayoutPieceRole {
    case address
    case pins
    case tabs
    /// Every Space side by side, or one button for them.
    case spaces
    case spacesButton
    case nowPlaying
    case room
    case historyStep
    case reload
    case siteControls
    case library
    case newTab
    /// A button that only runs its command.
    case command
    /// One that another device draws and this one does not.
    case absent

    // MARK: - Initializers

    @MainActor init(_ piece: LayoutPiece) {
        switch piece.kind.role.member {
        case .windowControls, .pinnedCells: self = .absent
        case .command: self = Self.button(piece.command)
        case .addressField: self = .address
        case .pinnedTiles: self = .pins
        case .tabList: self = .tabs
        case .spaceSwitcher: self = .spaces
        case .spaceSelector: self = .spacesButton
        case .widgetDeck: self = .nowPlaying
        case .emptyRoom: self = .room
        }
    }

    // MARK: - Actions - Reading

    @MainActor private static func button(_ command: BrowserCommand?) -> MobileLayoutPieceRole {
        guard let command else { return .absent }
        switch command.button?.view.member ?? .plain {
        case .plain: return command == .newTab ? .newTab : .command
        case .historyStep: return .historyStep
        case .reload: return .reload
        case .siteControls: return .siteControls
        case .library: return .library
        case .downloads: return .command
        case .extensions: return .absent
        }
    }
}
