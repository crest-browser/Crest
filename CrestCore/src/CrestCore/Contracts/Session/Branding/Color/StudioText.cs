namespace CrestCore.Contracts;

/// Text the Crest Studio shows for a layer's swatch and its enabling hint,
/// which each platform resolves in the person's language: Swift receives a
/// localized `String` and the desktop interface an English `string`.
[ContractUnion(ResolvesToText = true)]
public abstract record StudioText {
    #region Variables

    /// The English wording this text resolves to.
    internal abstract string Text { get; }

    #endregion
}

#region Words

/// A crest layer's name on the stage, `CrestLayer.Title`.
[LocalizedSource(nameof(CrestLayer.Title))]
public sealed record CrestLayerTitleText(CrestLayer Layer) : StudioText {
    internal override string Text => Layer.Title;
}

/// What to do to draw a crest layer, `CrestLayer.EnablingHint`.
[LocalizedSource(nameof(CrestLayer.EnablingHint))]
public sealed record CrestLayerHintText(CrestLayer Layer) : StudioText {
    internal override string Text => Layer.EnablingHint;
}

/// A Studio caption for a plain-symbol icon, `StudioLabel.Title`.
public sealed record StudioLabelText(StudioLabel Label) : StudioText {
    internal override string Text => Label.Title;
}

#endregion
