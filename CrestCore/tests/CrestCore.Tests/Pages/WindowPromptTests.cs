using System.Collections;
using System.Reflection;

using CrestCore.Application;
using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

/// The questions waiting on the person, as each window reads them: a question
/// belongs to the window and Space its page, download or review began in,
/// only that window lists and answers it, one whose page goes or moves is
/// refused once, each kind offers the Mac's buttons and what each commits,
/// and nothing the person types reaches a change, an answer or a refusal.
public sealed partial class BrowserContractsTests {
    #region Types

    /// Two Spaces of one workspace on a WebKit binding, with a window showing
    /// the first Space's tab and holding the second's page out of sight, and
    /// another window holding a Quick Window's page of the first Space.
    private sealed record PromptDesk(CrestApp App, Engine Engine, RecordingEngine Binding, Guid Workspace, Guid Window, Guid Other,
        Guid First, Guid Second, Guid Shown, Guid Hidden, Guid Quick) : IDisposable {
        public void Dispose() => App.Dispose();

        public WindowPromptAnswer Queue(Guid window) => App.Query(new WindowPromptQueue(window));

        public IReadOnlyList<Guid> Waiting(Guid window) => [.. Queue(window).Waiting.Select(prompt => prompt.PromptId)];
    }

    #endregion

    #region Fixtures

    private static PromptDesk Desk() {
        var session = TwoSpaceSession();
        var (first, second) = (SpaceId(session["spaces"]![0]!), SpaceId(session["spaces"]![1]!));
        var (app, engine, binding, workspace, window) = PageHost(session);
        var other = Guid.NewGuid();
        app.Send(new OpenWindow(other, workspace, Saved: false, null, null, [], RestoresTabs: true));
        var (shown, hidden, quick) = (Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid());
        app.Send(new OpenPage(shown, workspace, first, TabId(session["spaces"]![0]!, 0), window));
        app.Send(new OpenPage(hidden, workspace, second, TabId(session["spaces"]![1]!, 0), window));
        app.Send(new OpenPage(quick, workspace, first, null, other));
        foreach (var page in new[] { shown, hidden, quick }) app.Report(engine, new PageCreated(page));
        // The window shows the second Space's tab, then the first's, so it returns to each.
        app.Send(new ShowTab(window, second, TabId(session["spaces"]![1]!, 0)));
        app.Send(new ShowTab(window, first, TabId(session["spaces"]![0]!, 0)));
        app.Drain();
        return new(app, engine, binding, workspace, window, other, first, second, shown, hidden, quick);
    }

    private static ScriptDialogQuestion Dialog(JavaScriptDialogKind kind, string message = "Continue?", string defaultText = "") =>
        new(kind, message, defaultText, "https://example.com:8443/form");

    private static AuthenticationQuestion SignInQuestion(string url = "https://intranet.example/", int failures = 0) =>
        new(url, "intranet.example", 443, "Staff", AuthenticationScheme.Basic, IsProxy: false, failures);

    /// The display a surface carries, for the cases that show one.
    private static PromptDisplay DisplayOf(PromptSurface surface) => surface switch {
        ButtonPrompt button => button.Display,
        ScriptTextPrompt text => text.Display,
        SignInPrompt signIn => signIn.Display,
        AnchoredPermissionPrompt permission => permission.Display,
        ExtensionConsentPrompt consent => consent.Display,
        _ => throw new InvalidOperationException($"{surface} shows no display.")
    };

    /// Each button as what pressing it commits: the intent a commit sends,
    /// or the move itself, with whether it is the default, answers Escape and
    /// is destructive.
    private static IReadOnlyList<(object Commits, bool IsDefault, bool AnswersEscape, bool IsDestructive)> Buttons(PromptSurface surface) =>
        [.. DisplayOf(surface).Actions.Select(action => (action.Move is PromptCommitMove commit ? (object)commit.Intent : action.Move,
            action.IsDefault, action.AnswersEscape, action.IsDestructive))];

    /// A value's whole printed form, following records, lists and fixed sets,
    /// so two answers compare by what they hold and a secret can be searched
    /// for in everything an answer carries.
    private static string Printed(object? value) => value switch {
        null => "null",
        string text => $"\"{text}\"",
        byte[] bytes => Convert.ToBase64String(bytes),
        IEnumerable items => $"[{string.Join(", ", items.Cast<object?>().Select(Printed))}]",
        _ when value.GetType().IsPrimitive || value is Guid or Enum or DateTimeOffset or TimeSpan => value.ToString()!,
        _ when value.GetType().GetProperty("All", BindingFlags.Public | BindingFlags.Static) is not null
            && value.GetType().GetProperty("Name") is { } name => $"{value.GetType().Name}.{name.GetValue(value)}",
        _ => $"{value.GetType().Name} {{ {string.Join(", ", value.GetType().GetProperties(BindingFlags.Public | BindingFlags.Instance)
            .Where(property => property.GetIndexParameters().Length == 0)
            .Select(property => $"{property.Name} = {Printed(property.GetValue(value))}"))} }}"
    };

    #endregion

    #region Ownership

    [Fact]
    public void APromptIsListedOnlyInItsWindowWhileItsPageIsShownAndAnsweredOnlyFromThere() {
        using var desk = Desk();
        var (shown, hidden, quick) = (Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid());
        desk.App.Report(desk.Engine, new ScriptDialogOpened(shown, desk.Shown, Dialog(JavaScriptDialogKind.Confirm)));
        desk.App.Report(desk.Engine, new ScriptDialogOpened(hidden, desk.Hidden, Dialog(JavaScriptDialogKind.Confirm)));
        desk.App.Report(desk.Engine, new ScriptDialogOpened(quick, desk.Quick, Dialog(JavaScriptDialogKind.Confirm)));
        desk.App.Drain();

        // Each window lists what its own shown pages asked; the hidden page's question waits.
        Assert.Equal([shown], desk.Waiting(desk.Window));
        Assert.Equal([quick], desk.Waiting(desk.Other));
        var routed = Assert.Single(desk.Queue(desk.Window).Waiting);
        Assert.Equal((desk.Window, desk.First, (Guid?)desk.Shown), (routed.WindowId, routed.SpaceId, routed.PageId));

        // The other window may not answer it, and nothing changes.
        var commands = desk.Binding.Commands.Count;
        Assert.Equal(new PromptNotInWindow(shown, desk.Other),
            Refusal(desk.App, new AnswerWindowPrompt(desk.Other, new AnswerScriptDialog(shown, Accepted: true, Text: null))));
        Assert.Equal(commands, desk.Binding.Commands.Count);
        Assert.Equal([shown], desk.Waiting(desk.Window));

        // Showing the hidden page's Space lists its question, and hides the other.
        desk.App.Send(new ShowSpace(desk.Window, desk.Second));
        Assert.Equal([hidden], desk.Waiting(desk.Window));

        // Its default button settles it once; a second answer is refused and reaches no engine.
        var accept = Buttons(Assert.Single(desk.Queue(desk.Window).Waiting).Surface).Single(button => button.IsDefault).Commits;
        Assert.Contains(new PromptSettled(hidden), desk.App.Send(Assert.IsAssignableFrom<Intent>(accept)));
        Assert.Equal(new SettleScriptDialog(hidden, Accepted: true, Text: null), desk.Binding.Commands[^1]);
        commands = desk.Binding.Commands.Count;
        Assert.Equal(new UnknownPrompt(hidden), Refusal(desk.App, Assert.IsAssignableFrom<Intent>(accept)));
        Assert.Equal(new UnknownPrompt(hidden), Refusal(desk.App, new AnswerScriptDialog(hidden, Accepted: false, Text: null)));
        Assert.Equal(commands, desk.Binding.Commands.Count);
        Assert.Empty(desk.Waiting(desk.Window));

        // The first Space's question waited, and is back once its page is.
        desk.App.Send(new ShowSpace(desk.Window, desk.First));
        Assert.Equal([shown], desk.Waiting(desk.Window));
    }

    [Fact]
    public void APromptWhosePageGoesOrMovesIsSettledOnceAndOnlyAMoveIsRefusedToTheEngine() {
        using var desk = Desk();
        int Settles(Guid prompt) => desk.Binding.Commands.Count(command => command is SettleScriptDialog settle && settle.PromptId == prompt);

        // A page that closes takes its question with it: it settles once, and
        // its engine, which closes the page, hears nothing more.
        var closing = Guid.NewGuid();
        desk.App.Report(desk.Engine, new ScriptDialogOpened(closing, desk.Quick, Dialog(JavaScriptDialogKind.Alert)));
        desk.App.Drain();
        Assert.Equal([closing], desk.Waiting(desk.Other));
        var released = desk.App.Send(new ReleasePage(desk.Quick, KeepsState: false));
        Assert.Single(released.OfType<PromptSettled>(), settled => settled.PromptId == closing);
        Assert.Equal(0, Settles(closing));
        Assert.Empty(desk.Waiting(desk.Other));

        // A page that moves to another window is refused to its engine, once.
        var moving = Guid.NewGuid();
        desk.App.Report(desk.Engine, new ScriptDialogOpened(moving, desk.Shown, Dialog(JavaScriptDialogKind.Prompt, defaultText: "draft")));
        desk.App.Drain();
        var moved = desk.App.Send(new MovePage(desk.Shown, desk.Workspace, desk.First, desk.App.Pages.Hosted(desk.Shown)!.TabId, desk.Other));
        Assert.Single(moved.OfType<PromptSettled>(), settled => settled.PromptId == moving);
        Assert.Equal(new SettleScriptDialog(moving, Accepted: false, Text: null), desk.Binding.Commands[^1]);
        desk.App.Send(new ShowSpace(desk.Other, desk.First));
        Assert.Equal(1, Settles(moving));
        Assert.Empty(desk.Waiting(desk.Window));
        Assert.Empty(desk.Waiting(desk.Other));

        // A page that moves to another Space of its profile is refused once too.
        var member = Guid.NewGuid();
        desk.App.Send(new AddSubSpace(desk.Workspace, desk.Window, member, desk.Second));
        var spaceMove = Guid.NewGuid();
        desk.App.Report(desk.Engine, new ScriptDialogOpened(spaceMove, desk.Hidden, Dialog(JavaScriptDialogKind.Confirm)));
        desk.App.Drain();
        var commands = desk.Binding.Commands.Count;
        desk.App.Send(new MovePage(desk.Hidden, desk.Workspace, member, null, desk.Window));
        Assert.Equal(commands + 1, desk.Binding.Commands.Count);
        Assert.Equal(new SettleScriptDialog(spaceMove, Accepted: false, Text: null), desk.Binding.Commands[^1]);
        Assert.Equal(new UnknownPrompt(spaceMove), Refusal(desk.App, new AnswerScriptDialog(spaceMove, Accepted: true, Text: null)));
        Assert.Equal(1, Settles(spaceMove));
    }

    #endregion

    #region Descriptions

    [Fact]
    public void EachScriptDialogOffersTheMacsButtonsInOrderAndWhatEachCommits() {
        using var desk = Desk();
        (Guid Prompt, PromptSurface Surface, IReadOnlyList<(object, bool, bool, bool)> Buttons) Asked(JavaScriptDialogKind kind) {
            var prompt = Guid.NewGuid();
            desk.App.Report(desk.Engine, new ScriptDialogOpened(prompt, desk.Shown, Dialog(kind)));
            var surface = desk.Queue(desk.Window).Waiting.Single(waiting => waiting.PromptId == prompt).Surface;
            return (prompt, surface, Buttons(surface));
        }
        AnswerWindowPrompt Answer(Guid prompt, bool accepted) => new(desk.Window, new AnswerScriptDialog(prompt, accepted, Text: null));

        // An alert's one button is its default and its Escape.
        var alert = Asked(JavaScriptDialogKind.Alert);
        Assert.IsType<ButtonPrompt>(alert.Surface);
        Assert.Equal([(Answer(alert.Prompt, true), true, true, false)], alert.Buttons);

        // A confirmation: OK accepts by default, Cancel declines on Escape.
        var confirm = Asked(JavaScriptDialogKind.Confirm);
        Assert.Equal([(Answer(confirm.Prompt, true), true, false, false), (Answer(confirm.Prompt, false), false, true, false)],
            confirm.Buttons);

        // Leaving a page: Leave Page by default, Stay on Page on Escape, drawn as a warning.
        var leave = Asked(JavaScriptDialogKind.BeforeUnload);
        Assert.Equal([(Answer(leave.Prompt, true), true, false, false), (Answer(leave.Prompt, false), false, true, false)], leave.Buttons);
        Assert.True(DisplayOf(leave.Surface).Warns);

        // A prompt's OK sends the field from the platform; Cancel declines on Escape.
        var text = Asked(JavaScriptDialogKind.Prompt);
        Assert.IsType<ScriptTextPrompt>(text.Surface);
        Assert.Equal([(new PromptSubmitTextMove(desk.Window, text.Prompt), true, false, false),
            ((object)Answer(text.Prompt, false), false, true, false)], text.Buttons);
    }

    [Fact]
    public void ASignInAndAPermissionRequestOfferTheMacsButtonsAndWhatEachCommits() {
        using var desk = Desk();
        var (signIn, permission) = (Guid.NewGuid(), Guid.NewGuid());
        var origin = new SiteOrigin("https", "meet.example", 443);
        desk.App.Report(desk.Engine, new AuthenticationChallenged(signIn, desk.Shown, SignInQuestion("http://intranet.example/", failures: 1)));
        desk.App.Report(desk.Engine, new PermissionRequested(permission, desk.Shown,
            new PermissionQuestion(SitePermission.Camera, origin, new SiteOrigin("https", "host.example", 443))));
        var waiting = desk.Queue(desk.Window).Waiting;
        Assert.Equal([signIn, permission], waiting.Select(prompt => prompt.PromptId));

        // Sign In sends the fields by default; Cancel answers no credential on Escape.
        var signInSurface = Assert.IsType<SignInPrompt>(waiting[0].Surface);
        Assert.Equal([(new PromptSubmitSignInMove(desk.Window, signIn), true, false, false),
            ((object)new AnswerWindowPrompt(desk.Window, new AnswerAuthentication(signIn, Credential: null)), false, true, false)],
            Buttons(signInSurface));
        Assert.True(signInSurface.Display.Warns);

        // Deny then Allow, each for the platform to finish with its remember
        // choice and the system's consent; neither is pressed by Return or Escape.
        var request = Assert.IsType<AnchoredPermissionPrompt>(waiting[1].Surface);
        Assert.Equal(desk.Shown, request.PageId);
        Assert.True(request.Remembers);
        Assert.Equal([(new PromptSubmitPermissionMove(desk.Window, permission, Grants: false), false, false, false),
            ((object)new PromptSubmitPermissionMove(desk.Window, permission, Grants: true), false, false, false)], Buttons(request));
        Assert.All(request.Display.Actions, action => Assert.NotNull(action.AccessibilityTitle));

        // The platform's answer for the window settles it as the existing answer does.
        desk.App.Send(new AnswerWindowPrompt(desk.Window, new AnswerPermission(permission, Grants: true, Remembers: false)));
        Assert.Equal(new SettlePermission(permission, Grants: true, Remembers: false), desk.Binding.Commands[^1]);
    }

    [Fact]
    public void ADownloadsQuestionsOfferTheMacsButtonsAndOutliveItsPage() {
        using var desk = Desk();
        var profile = ProfileOf(desk.App, desk.Workspace, desk.First);

        // A dangerous download asked about before its place: Download by default, Cancel on Escape.
        var risky = Destination(Guid.NewGuid(), Transfer(profile, desk.Shown), "setup.pkg", userInitiated: false) with {
            Facts = new DownloadRiskFacts("setup.pkg", "setup.pkg", null, ExtensionRunsCode: true, MimeTypeRunsCode: false, TypesRelated: null)
        };
        desk.App.Report(desk.Engine, risky);
        var proceed = Assert.Single(desk.Queue(desk.Window).Waiting);
        Assert.Equal((desk.Window, desk.First, (Guid?)null), (proceed.WindowId, proceed.SpaceId, proceed.PageId));
        Assert.Equal([(new AnswerWindowPrompt(desk.Window, new AnswerDownloadApproval(proceed.PromptId, Approved: true)), true, false, false),
            ((object)new AnswerWindowPrompt(desk.Window, new AnswerDownloadApproval(proceed.PromptId, Approved: false)), false, true, false)],
            Buttons(proceed.Surface));
        Assert.Empty(desk.Waiting(desk.Other));

        // Going on asks where its file goes, through the platform's chooser.
        desk.App.Send(Assert.IsAssignableFrom<Intent>(Buttons(proceed.Surface)[0].Commits));
        var destination = Assert.Single(desk.Queue(desk.Window).Waiting);
        Assert.Equal(new FileDestinationPrompt(desk.App.Downloads.Ledger.Items[0].Id, "setup.pkg", AsksWhereToSave: false),
            destination.Surface);
        desk.App.Send(new AnswerWindowPrompt(desk.Window, new AnswerDownloadDestination(destination.PromptId, "/tmp/setup.pkg")));

        // Its page goes; a warning about the file still asks in its window:
        // Cancel first and by default, Keep Download second.
        desk.App.Send(new ReleasePage(desk.Shown, KeepsState: false));
        desk.App.Report(desk.Engine, new EngineDownloadChanged(Transfer(profile, desk.Shown, EngineDownloadState.AwaitingApproval,
            warning: EngineDownloadWarning.UncommonContent, token: "uncommon")));
        var keep = Assert.Single(desk.Queue(desk.Window).Waiting);
        Assert.Equal([(new AnswerWindowPrompt(desk.Window, new AnswerDownloadApproval(keep.PromptId, Approved: false)), true, true, false),
            ((object)new AnswerWindowPrompt(desk.Window, new AnswerDownloadApproval(keep.PromptId, Approved: true)), false, false, false)],
            Buttons(keep.Surface));
        Assert.Equal(new PromptNotInWindow(keep.PromptId, desk.Other),
            Refusal(desk.App, new AnswerWindowPrompt(desk.Other, new AnswerDownloadApproval(keep.PromptId, Approved: true))));
    }

    [Fact]
    public void RemovingAnExtensionAsksInTheMacsWordsAndRemoveCommitsTheExistingChange() {
        var (app, chromium, binding, workspace, first, _, firstProfile, _) = ExtensionHost();
        using var disposal = app;
        Assert.Equal(new UnknownExtension("reader"), Assert.Throws<Rejected>(() =>
            app.Query(new ExtensionRemovalQuestion(first, EngineKind.Chromium, "reader"))).Rejection);
        app.Report(chromium, new ExtensionsListed(firstProfile, [Installed("reader"), Installed("managed", changeable: false)]));
        Assert.Equal(new ExtensionNotChangeable("managed"), Assert.Throws<Rejected>(() =>
            app.Query(new ExtensionRemovalQuestion(first, EngineKind.Chromium, "managed"))).Rejection);

        // Remove is destructive and pressed by neither key; Cancel only closes, on Escape.
        var question = Assert.IsType<ButtonPrompt>(app.Query(new ExtensionRemovalQuestion(first, EngineKind.Chromium, "reader")));
        Assert.Empty(question.Display.Paragraphs);
        Assert.Equal([(new ChangeExtension(first, EngineKind.Chromium, "reader", ExtensionChange.Remove), false, false, true),
            ((object)new PromptDismissMove(), false, true, false)], Buttons(question));
        app.Send(Assert.IsAssignableFrom<Intent>(Buttons(question)[0].Commits));
        Assert.Equal(new ChangeEngineExtension(firstProfile, "reader", ExtensionChange.Remove), binding.Commands[^1]);

        // A Space whose profile another Space of its group shares says the removal reaches them all.
        app.Send(new AddSubSpace(workspace, Guid.NewGuid(), Guid.NewGuid(), first));
        Assert.Single(Assert.IsType<ButtonPrompt>(app.Query(new ExtensionRemovalQuestion(first, EngineKind.Chromium, "reader"))).Display
            .Paragraphs);
    }

    #endregion

    #region Secrets

    [Fact]
    public void WhatThePersonTypesReachesOnlyTheEngineCommandThatCarriesIt() {
        const string user = "marker-user-5d1e", password = "marker-pass-93c7", typed = "marker-typed-27aa";
        using var desk = Desk();
        var published = new List<Change>();
        var answers = new List<string>();
        var refusals = new List<Rejection>();
        void Read() {
            published.AddRange(desk.App.Drain());
            answers.Add(Printed(desk.Queue(desk.Window)));
        }
        var (signIn, text) = (Guid.NewGuid(), Guid.NewGuid());
        desk.App.Report(desk.Engine, new AuthenticationChallenged(signIn, desk.Shown, SignInQuestion()));
        desk.App.Report(desk.Engine, new ScriptDialogOpened(text, desk.Shown, Dialog(JavaScriptDialogKind.Prompt, defaultText: "")));
        Read();
        var credential = new AuthenticationCredential(user, password);

        // A refused answer names neither, nor does the credential's own text.
        refusals.Add(Refusal(desk.App, new AnswerWindowPrompt(desk.Other, new AnswerAuthentication(signIn, credential))));
        refusals.Add(Refusal(desk.App, new AnswerWindowPrompt(desk.Other, new AnswerScriptDialog(text, Accepted: true, typed))));
        Read();
        published.AddRange(desk.App.Send(new AnswerWindowPrompt(desk.Window, new AnswerAuthentication(signIn, credential))));
        published.AddRange(desk.App.Send(new AnswerWindowPrompt(desk.Window, new AnswerScriptDialog(text, Accepted: true, typed))));
        Read();
        refusals.Add(Refusal(desk.App, new AnswerWindowPrompt(desk.Window, new AnswerAuthentication(signIn, credential))));
        refusals.Add(Refusal(desk.App, new AnswerWindowPrompt(desk.Window, new AnswerScriptDialog(text, Accepted: true, typed))));
        Read();

        foreach (var marker in new[] { user, password, typed }) {
            Assert.DoesNotContain(published, change => Printed(change).Contains(marker, StringComparison.Ordinal));
            Assert.DoesNotContain(answers, answer => answer.Contains(marker, StringComparison.Ordinal));
            Assert.DoesNotContain(refusals, refusal => Printed(refusal).Contains(marker, StringComparison.Ordinal));
            Assert.DoesNotContain(marker, credential.ToString(), StringComparison.Ordinal);
            Assert.DoesNotContain(marker, new AnswerScriptDialog(text, Accepted: true, typed).ToString(), StringComparison.Ordinal);
        }
        // Only the commands that carry the answers to the engine hold them.
        var carrying = desk.Binding.Commands.Where(command =>
            new[] { user, password, typed }.Any(marker => Printed(command).Contains(marker, StringComparison.Ordinal))).ToList();
        Assert.Equal([new SettleAuthentication(signIn, credential), (EngineCommand)new SettleScriptDialog(text, Accepted: true, typed)],
            carrying);
    }

    #endregion

    #region Extension reviews

    /// An extension host with a window over its workspace showing a store
    /// listing's page on Chromium in the first Space.
    private static (CrestApp App, Engine Chromium, RecordingEngine Binding, Guid Workspace, Guid Window, Guid First, Guid Second,
        Guid FirstProfile, Guid SecondProfile, Guid Listing) ReviewHost() {
        var (app, chromium, binding, workspace, first, second, firstProfile, secondProfile) = ExtensionHost();
        var window = Guid.NewGuid();
        app.Send(new OpenWindow(window, workspace, Saved: false, null, null, [], RestoresTabs: true));
        var listing = Guid.NewGuid();
        app.Send(new OpenPage(listing, workspace, first, null, window));
        app.Report(chromium, new PageCreated(listing));
        app.Report(chromium, new ExtensionsListed(firstProfile, []));
        app.Report(chromium, new ExtensionsListed(secondProfile, []));
        app.Drain();
        return (app, chromium, binding, workspace, window, first, second, firstProfile, secondProfile, listing);
    }

    [Fact]
    public void AReviewIsCanceledWhenItsListingGoesBeforeConsentAndFinishesAfterIt() {
        var (app, chromium, binding, workspace, window, first, second, firstProfile, secondProfile, listing) = ReviewHost();
        using var disposal = app;
        var question = new ExtensionInstallQuestion("reader", "Reader", "2.1", "Reads aloud.", ["Read your history"], Icon: null,
            CanWithholdSiteAccess: true, WithholdsSiteAccess: false);

        // A listing page in another window may not start the review here.
        var elsewhere = Guid.NewGuid();
        app.Send(new OpenWindow(elsewhere, workspace, Saved: false, null, null, [], RestoresTabs: true));
        Assert.Equal(new ExtensionReviewPageMismatch(listing), Refusal(app,
            new BeginExtensionReview(Guid.NewGuid(), elsewhere, first, listing, EngineKind.Chromium, "reader", [])));

        // Before consent, the listing going cancels the install.
        var canceled = Guid.NewGuid();
        app.Send(new BeginExtensionReview(canceled, window, first, listing, EngineKind.Chromium, "reader", []));
        var review = Assert.Single(app.Query(new WindowPromptQueue(window)).Reviews);
        Assert.Equal((window, first, (Guid?)listing, ExtensionInstallStage.Downloading),
            (review.WindowId, review.SpaceId, review.PageId, review.Install.Stage));
        Assert.Empty(app.Query(new WindowPromptQueue(elsewhere)).Reviews);
        app.Report(chromium, new ExtensionDownloaded(canceled));
        var asked = Guid.NewGuid();
        app.Report(chromium, new ExtensionInstallRequested(asked, canceled, question));
        app.Drain();
        var consent = Assert.IsType<ExtensionConsentPrompt>(Assert.Single(app.Query(new WindowPromptQueue(window)).Waiting).Surface);
        Assert.Equal([(new CancelExtensionInstall(canceled), false, true, false),
            ((object)new PromptSubmitConsentMove(window, asked), true, false, false)], Buttons(consent));
        Assert.Equal([second], consent.Copies.SpaceIds);
        var ended = app.Send(new ReleasePage(listing, KeepsState: false));
        Assert.Equal(new SettleExtensionInstall(asked, Accepted: false, WithholdsSiteAccess: false),
            binding.Commands.OfType<SettleExtensionInstall>().Last());
        Assert.Equal(ExtensionInstallFailure.Canceled, Assert.Single(ended.OfType<ExtensionInstallChanged>()).Install.Failure);
        Assert.Empty(app.Query(new WindowPromptQueue(window)).Reviews);

        // After consent, the copies the person chose finish without the listing.
        var listingAgain = Guid.NewGuid();
        app.Send(new OpenPage(listingAgain, workspace, first, null, window));
        app.Report(chromium, new PageCreated(listingAgain));
        var install = Guid.NewGuid();
        app.Send(new BeginExtensionReview(install, window, first, listingAgain, EngineKind.Chromium, "reader", []));
        app.Report(chromium, new ExtensionDownloaded(install));
        var consenting = Guid.NewGuid();
        app.Report(chromium, new ExtensionInstallRequested(consenting, install, question));
        app.Drain();
        app.Send(new AnswerWindowPrompt(window, new AnswerExtensionInstall(consenting, Accepted: true, WithholdsSiteAccess: true, [second])));
        app.Send(new ReleasePage(listingAgain, KeepsState: false));
        app.Report(chromium, new ExtensionInstalled(install, firstProfile));
        Assert.Equal(new InstallExtensionPackage(install, secondProfile), binding.Commands[^1]);

        // A copy that asks for more access than the person consented to is declined.
        var wider = Guid.NewGuid();
        app.Report(chromium, new ExtensionInstallRequested(wider, install,
            question with { Permissions = ["Read your history", "Change data on sites"] }));
        Assert.Equal(new SettleExtensionInstall(wider, Accepted: false, WithholdsSiteAccess: true), binding.Commands[^1]);
        Assert.DoesNotContain(app.Drain(), change => change is ExtensionInstallAsked);
        Assert.Empty(app.Query(new WindowPromptQueue(window)).Waiting);
    }

    #endregion

    #region Refreshing

    [Fact]
    public void TheQueueChangesWithEachChangeItNamesAndNotWithOthers() {
        using var desk = Desk();
        var names = typeof(WindowPromptQueue).GetCustomAttribute<RefreshedByAttribute>()!.Changes.ToHashSet();
        var proven = new HashSet<Type>();
        var before = Printed(desk.Queue(desk.Window));
        void Step(Type proving, Func<IReadOnlyList<Change>> act) {
            var changes = act();
            var after = Printed(desk.Queue(desk.Window));
            Assert.Contains(changes, change => change.GetType() == proving);
            Assert.NotEqual(before, after);
            // No other change the query names arrived with it, so this one alone refreshes it.
            Assert.All(changes.Where(change => change.GetType() != proving), change => Assert.DoesNotContain(change.GetType(), names));
            proven.Add(proving);
            before = after;
        }
        IReadOnlyList<Change> Reported(EngineEvent report) {
            desk.App.Report(desk.Engine, report);
            return desk.App.Drain();
        }
        var profile = ProfileOf(desk.App, desk.Workspace, desk.First);
        var dialog = Guid.NewGuid();

        Step(typeof(ScriptDialogAsked), () => Reported(new ScriptDialogOpened(dialog, desk.Shown, Dialog(JavaScriptDialogKind.Alert))));
        Step(typeof(AuthenticationAsked), () => Reported(new AuthenticationChallenged(Guid.NewGuid(), desk.Shown, SignInQuestion())));
        Step(typeof(PermissionAsked), () => Reported(new PermissionRequested(Guid.NewGuid(), desk.Shown,
            new PermissionQuestion(SitePermission.Location, new SiteOrigin("https", "maps.example", 443), new SiteOrigin("https", "maps.example", 443)))));
        Step(typeof(PromptSettled), () => desk.App.Send(new AnswerScriptDialog(dialog, Accepted: true, Text: null)));
        Step(typeof(DownloadDestinationAsked), () => Reported(Destination(Guid.NewGuid(), Transfer(profile, desk.Shown), "notes.txt")));
        Step(typeof(DownloadPreferencesChanged), () => desk.App.Send(new SetSpaceDownloads(new SpaceDownloadPreferences(desk.First,
            AsksWhereToSave: true, Folder: null))));
        Step(typeof(DownloadApprovalAsked), () => Reported(new EngineDownloadChanged(Transfer(profile, desk.Shown,
            EngineDownloadState.AwaitingApproval, warning: EngineDownloadWarning.DangerousFile, token: "danger"))));
        var settings = desk.App.Workspace(desk.Workspace).Current.KnownSpace(desk.First).Settings;
        Step(typeof(SpaceSettingsChanged), () => desk.App.Send(new SetSpaceIdentity(desk.Workspace, desk.First, "Renamed", settings.Symbol,
            settings.Accent)));
        Step(typeof(WindowChanged), () => desk.App.Send(new ShowSpace(desk.Window, desk.Second)));
        desk.App.Send(new ShowSpace(desk.Window, desk.First));
        before = Printed(desk.Queue(desk.Window));

        // A Quick Window's page the window adopts into a tab it does not show leaves the list.
        var quick = Guid.NewGuid();
        desk.App.Send(new OpenPage(quick, desk.Workspace, desk.Second, null, desk.Window));
        desk.App.Report(desk.Engine, new PageCreated(quick));
        desk.App.Report(desk.Engine, new ScriptDialogOpened(Guid.NewGuid(), quick, Dialog(JavaScriptDialogKind.Alert)));
        desk.App.Drain();
        before = Printed(desk.Queue(desk.Window));
        var secondTab = desk.App.Pages.Hosted(desk.Hidden)!.TabId;
        desk.App.Send(new ReleasePage(desk.Hidden, KeepsState: false));
        desk.App.Drain();
        before = Printed(desk.Queue(desk.Window));
        Step(typeof(PageChanged), () => desk.App.Send(new MovePage(quick, desk.Workspace, desk.Second, secondTab, desk.Window)));

        // A locked Space hides its downloads' questions until it unlocks.
        desk.App.Send(new SetSpaceAccess(desk.Workspace, desk.First, SpaceAccessPolicy.DeviceOwnerAuthentication));
        var unlocking = Guid.NewGuid();
        desk.App.Send(new BeginUnlockingSpace(desk.Workspace, desk.First, unlocking));
        before = Printed(desk.Queue(desk.Window));
        Step(typeof(SpaceLockChanged), () => desk.App.Send(new FinishUnlockingSpace(desk.First, unlocking, Authenticated: true)));
        Step(typeof(SpaceLockChanged), () => desk.App.Send(new LockSpace(desk.First)));

        // The review's own changes are proven with an extension host below.
        Assert.Equal(names.Where(name => !proven.Contains(name)).Select(name => name.Name).Order(),
            new[] { nameof(ExtensionInstallChanged), nameof(InstalledExtensionsChanged), nameof(SpacesChanged), nameof(WorkspaceChanged) }
                .Order());

        // Something the query does not name leaves the answer as it was.
        var unchanged = Printed(desk.Queue(desk.Window));
        var unrelated = desk.App.Send(new SetSiteZoom(quick, "https://example.com/", 1.25));
        Assert.Contains(unrelated, change => change is SiteZoomChanged);
        Assert.DoesNotContain(unrelated, change => names.Contains(change.GetType()));
        Assert.Equal(unchanged, Printed(desk.Queue(desk.Window)));
    }

    [Fact]
    public void AnExtensionReviewsQueueChangesWithTheExtensionChangesItNames() {
        var (app, chromium, _, workspace, window, first, _, _, secondProfile, listing) = ReviewHost();
        using var disposal = app;
        var names = typeof(WindowPromptQueue).GetCustomAttribute<RefreshedByAttribute>()!.Changes.ToHashSet();
        var before = Printed(app.Query(new WindowPromptQueue(window)));
        void Step(Type proving, IReadOnlyList<Change> changes) {
            var after = Printed(app.Query(new WindowPromptQueue(window)));
            Assert.Contains(changes, change => change.GetType() == proving);
            Assert.NotEqual(before, after);
            Assert.All(changes.Where(change => change.GetType() != proving), change => Assert.DoesNotContain(change.GetType(), names));
            before = after;
        }
        IReadOnlyList<Change> Reported(EngineEvent report) {
            app.Report(chromium, report);
            return app.Drain();
        }
        var install = Guid.NewGuid();
        Step(typeof(ExtensionInstallChanged), app.Send(new BeginExtensionReview(install, window, first, listing, EngineKind.Chromium, "reader", [])));
        app.Report(chromium, new ExtensionDownloaded(install));
        app.Drain();
        before = Printed(app.Query(new WindowPromptQueue(window)));
        var question = new ExtensionInstallQuestion("reader", "Reader", "2.1", "", [], Icon: null, CanWithholdSiteAccess: false,
            WithholdsSiteAccess: false);
        // The consent arrives with the review moving to Asking, so both names refresh it.
        var asked = Reported(new ExtensionInstallRequested(Guid.NewGuid(), install, question));
        Assert.Contains(asked, change => change is ExtensionInstallAsked);
        Assert.NotEqual(before, Printed(app.Query(new WindowPromptQueue(window))));
        before = Printed(app.Query(new WindowPromptQueue(window)));
        Step(typeof(InstalledExtensionsChanged), Reported(new ExtensionsListed(secondProfile, [Installed("reader")])));
        var added = Guid.NewGuid();
        Step(typeof(SpacesChanged), app.Send(new CreateSpace(workspace, Guid.NewGuid(), added)));
        Step(typeof(WorkspaceChanged), app.Send(new BeginDeletingSpace(workspace, Guid.NewGuid(), added, Guid.NewGuid())));
    }

    #endregion
}
