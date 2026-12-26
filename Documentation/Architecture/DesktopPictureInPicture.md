# Desktop Picture in Picture

Crest hosts WebKit and Chromium video in the same floating Picture in Picture
window, with the controls the system's own player has. Close, Return to Tab
and Settings share one capsule at the top. Skip back, a larger play or pause
and skip forward, 10 seconds a step, sit in the middle. A
timeline along the bottom shows elapsed and remaining time, and a press or
drag on its bar moves within the video. A live video shows that it is live
and offers neither. The controls show while the pointer is over the window
and act on the first click. Drag the window
to place it freely, flick it toward a corner to snap it there, or drag from a
resize cursor at an edge or corner. The settings button opens General →
Picture in Picture in Crest’s Settings tab. The optional border uses the
source Space’s theme and the device’s window border width. The Settings
preview updates as you change the border or choose square corners. The same
section has separate automatic entry options for switching tabs, switching apps, and
leaving Crest's macOS desktop, and whether a muted video floats too. Tab
switching and returning video on focus are enabled by default; floating muted
video is not. Site Controls → Site Settings can block automatic entry
for a site in the page's Space. Manual entry is available regardless of these
settings.

The Mac shell receives the live video view from each engine through the native
picture-in-picture presentation entry point. It preserves the engine's playback
and presentation callbacks while hosting the view in its own AppKit panel.
Placement, gesture state and border appearance belong to the shell.
The panel keeps its window and video-surface dimensions on whole points across
initial placement, live resize, aspect-ratio updates, and frame animations so
QuartzCore's flipped autoresizing layer does not accumulate rounding drift.
The panel refreshes the hosted video at its settled size and after app or
desktop transitions, including transitions that leave its geometry unchanged.
The core owns behavior preferences and routes the return to the source page. When the presentation
bridge is unavailable, the system presenter handles the video.

The controls read playback from the same entry point. Each engine reports the
video's position, rate, length and whether it is live to the presenter, as the
system's player reads them, and the player moves within the video through the
presenter's skip action, which the engine carries out. A seek to a point on
the timeline is a skip from where the video stands.

## WebKit integration

Desktop WebKit exposes the JavaScript PiP API while separately disabling PiP
media presentation by default for embedders. Thus
`document.pictureInPictureEnabled` and the existence of
`requestPictureInPicture()` do not establish that a WKWebView can present it.
Requests can fail with `NotSupportedError` even when those APIs are present.

WebKit's own MiniBrowser enables the desktop preference through
`-[WKPreferences _setAllowsPictureInPictureMediaPlayback:]`.
`BrowserDesktopPictureInPictureAccess` resolves this selector at runtime and
uses a typed implementation pointer, following Crest's existing inspector
access pattern. The preference is enabled before constructing each page's
WKWebView, including adopted popup configurations. Missing SPI fails closed.
The iOS configuration property with a similar name is unavailable on macOS.
A page that keeps rendering for PiP turns off occlusion detection through
`-[WKWebView _setWindowOcclusionDetectionEnabled:]`, resolved the same way,
and restores the earlier value when PiP ends.

Crest's direct-distribution Mac app uses hardened runtime without App Sandbox.

Reference implementation and definitions:

- [MiniBrowser's preferences](https://github.com/WebKit/WebKit/blob/main/Tools/MiniBrowser/mac/AppDelegate.m)
- [WKPreferences desktop SPI](https://github.com/WebKit/WebKit/blob/main/Source/WebKit/UIProcess/API/Cocoa/WKPreferencesPrivate.h)
- [WebKit preference defaults](https://github.com/WebKit/WebKit/blob/main/Source/WTF/Scripts/Preferences/UnifiedWebPreferences.yaml)
- [WebKit native context-menu eligibility](https://github.com/WebKit/WebKit/blob/main/Source/WebCore/page/ContextMenuController.cpp)
- [Native PiP control routing](https://github.com/WebKit/WebKit/blob/main/Source/WebCore/platform/mac/VideoPresentationInterfaceMac.mm)
- [Inline-return delegate dispatch](https://github.com/WebKit/WebKit/blob/main/Source/WebKit/UIProcess/Cocoa/UIDelegate.mm)

## Chromium integration

The Crest host implements Chromium's video overlay window interface through the
shared picture-in-picture presentation entry point. A dedicated compositor
embeds the video's Viz surface and sends its Core Animation layers to the panel.
The source tab keeps its own player and media session. Blink renders WebVTT
outside the video surface, so the host reads the Text-Track Subtitles, the
showing caption and subtitle cues, from the active PiP document and displays
their text in the floating view. The host stops reading cues when the
presentation ends. Page Subtitles reach the player another way, as
"Subtitles" below describes. The playback
and close callbacks go through Chromium's existing video controller and window
manager. The host reports the controller's media position to the presenter and
carries out its skip action through the controller's seek, which uses the
page's own seeking when its media session handles it. Crest resolves the system
controller at runtime and Chromium declines video PiP when it is unavailable.
Website-created Document Picture in Picture continues to host the document and
its page-defined controls. A floating document that asks to share the screen
asks as the page that opened it, whose Space answers. When that page's tab is
not on screen, Crest asks over the tab its window shows, or over the window's
content when it shows no web page, naming the site that asks, and brings the
window forward when another window or app is in front. The picker takes the
keyboard while it shows: Escape or its close button refuses, and closing the
asking tab withdraws the question.

## Subtitles

The player shows two kinds of subtitles. Text-Track Subtitles are the video's
own showing WebVTT cues of kind captions or subtitles, which Chromium's host
reads and draws as above. Page Subtitles are lines a site draws as page
elements over its video, which no engine sees as part of the video.

The core-owned `page_subtitles` content bridge reads Page Subtitles on both
engines, in every frame of a page, so a video embedded from another site is
read in its own frame. Its table of Site Caption Readers gives each site's
hosts, the selector of its subtitle container, the selector of each line in
it and the selector of each separately styled segment of a line (`segment`).
YouTube (`youtube.com`, `m.youtube.com` and `youtube-nocookie.com`, with
their subdomains) is the only entry. The bridge acts only in the document whose
video enters Picture in Picture. It ties the container to that video through
the player around it, so another player's or an unrelated video's subtitles
are never read, and watches that player for changes. Each line is a list of
runs, one for each stretch of text in one style, which the bridge reads from
each segment's inline style as the site renders it, the viewer's own caption
options in the site included: its text colour, as the CSS string, and whether
it is italic, bold or underlined. Empty segments are dropped, whitespace is
collapsed across a line's runs, and neighbouring runs in the same style are
joined. The message is `{"lines": [[{"text", "color", "italic", "bold",
"underline"}, …], …]}`, with no lines for no subtitles, and carries at most
500 UTF-16 units of text in at most 64 runs, the last run cut short. The bridge
posts only when the lines change, and posts none when the video leaves Picture
in Picture or the page hides. On WebKit the presentation mode can change before
the player opens, so when the same video then enters Picture in Picture the
bridge posts its current lines again, even unchanged. The player mirrors the
page: subtitles show only while the site shows them, so turning them off in the
page clears them from the player.

The lines go from the bridge to the page and on to the presenter, never
through the core. The presenter shows only the lines of the page whose video
it presents, and clears them when the player closes. Crest applies the same
caps when it decodes the message. It reads a colour only in the `rgb()`
and `rgba()` forms a browser gives an inline colour in; a run in any other
colour takes the caption style's. The player draws the lines between the video
and its controls in the caption style from Accessibility settings: its window
colour, opacity and corner radius as the band's box, and its background colour
and opacity behind the text, or a dark band where it gives none. The site's
segment background is ignored. Each run keeps the page's italic, bold and
underline. Its text colour and opacity follow WebKit's rule for each property:
the page's value wins unless the person chose a customized caption style with
"Allow video to override" off for that property, which macOS reports as its
use-value behavior. A run with no page colour takes the style's text colour and
opacity, and for any other run each property the style wins takes the style's
value, with white where the style gives no colour. The accessibility value
stays the plain text. They sit at 5.5% of the
video's height and 9% of it above the video's bottom, as Chromium's host
places Text-Track Subtitles. While the controls show, the subtitles rise clear of the
timeline. So that the two kinds never show together, the bridge switches each
of the floated video's text tracks that is showing to hidden while it finds a
caption container for that video, and hides any track the site shows or adds
meanwhile. YouTube shows a track when its video floats on WebKit, whose player
would otherwise draw those cues as well; Chromium's host reads only showing
tracks. Without a container the bridge has no lines to show, so the video keeps
its tracks and the player draws their cues. When the container goes away, the
video leaves Picture in Picture or the page hides, the bridge shows again the
tracks it hid that are still the video's and that the site has not switched to
another mode meanwhile, and never changes any other track. The bridge reads the
lines again when the captions' elements, text or inline styles change, so a
segment whose colour changes without new text shows the new colour.

## Ownership and tab transitions

On tab switches, `BrowserPagePool` requests automatic entry for pages leaving
the visible tab set. Moving focus between cards in a visible split does not enter PiP.
If multiple cards leave together, the focused card is considered first.
Entering an unlocked empty Space or start page follows the same departure
lifecycle. Locking a protected Space withdraws its pages' pending automatic
requests. A departing page floats a video only as "When a video floats"
below describes. A WebKit page enters through Crest's bridge in the page. A
Chromium page that is playing, and not already in Picture in Picture, enters
through the `EnterPictureInPicture` page request, which asks Chromium's media
session to move its video.

The Mac app observes app deactivation and macOS desktop departures. Both
routes ask the originating browser window's page pool to consider the focused
card first, then the other cards whose live views the window hosts. The
window's tab and Space must still match, and the Space must be unlocked.
The three choices are stored in the core's app preferences, and every
automatic request uses the same application-wide reservation.

With return on focus enabled, coming back to the source page ends its PiP
session and returns the video inline. The core applies this policy to both
engines. Each page reports its PiP
activity in its snapshot, and when a window shows a page again (by the sidebar,
a Space switch, a shortcut, the Dock menu or a window opening on it) the core
sends that page's engine `ExitPictureInPicture`. The active browser window
asks the same policy for the pages it presents when AppKit reports focus
returning to Crest. WebKit closes the page's media
presentations; Chromium closes its PiP window only when the page owns it. A page
that stays on screen, such as one the person floated without leaving it, keeps
its PiP. On return, WebKit cancels a pending automatic request. Chromium checks
for a late presentation and asks the core to redock it when the source is
still visible.

A Space this process may not show keeps no video on screen. When a protected
Space locks, on demand or as Crest goes to the background, or a Space is being
deleted or is gone, the core sends `ExitPictureInPicture` to every page of that
Space that reports PiP: its tabs' pages, in the background or not, and its Quick
Window and Peek pages. A page that reports PiP again while its Space is locked
is asked again at once. The rule is the core's, so it holds for both engines and
covers Chromium's document PiP for a page that owns the window. Private
workspaces never lock.

The player's return control reports `PictureInPictureReturned` for its page,
and the engine returns the video inline itself. WebKit reports it from
`_webViewFullscreenMayReturnToInline:` for an active, valid PiP source only.
Chromium's return control asks the page's `Browser` to activate it; the host's
`BrowserWindow` hands that ask to the binding, which reports it when the page
holds PiP or left it in the same task. The core then shows the page's tab in the
window that hosts the page, switching its Space and restoring its split group,
and publishes `WindowBroughtForward`. That window's page pool raises and
activates it without replacing the media pipeline. When the page's window has
closed, another window over its workspace shows the tab, preferring one that
shows the tab's Space; with none open, nothing happens, since the return never
opens a window. Closed tabs, locked Spaces and Spaces being deleted show
nothing, and a private page returns only within the private workspace. Ordinary
PiP dismissal does not request this routing.

One application-wide coordinator serves all windows and private Spaces.
It reserves the slot before dispatching a request, rejects requests while a
registered page is active or a request is pending, and checks macOS PIPAgent
window metadata for an existing system session. A running PIPAgent alone is
insufficient: it remains running after PiP closes. The check reads public
window metadata without capturing the screen or requesting Screen Recording
permission. It is a best-effort snapshot: macOS provides no public atomic PiP
reservation shared with other applications, and the agent identity is an OS
implementation detail.

The WebKit page controller tracks the exact frame, document, video, and
automatic request ID. JavaScript revalidates the player synchronously
immediately before requesting PiP through WebKit's native evaluation context. A promise result,
native presentation callback, and four-second timeout settle the request.
Returning during entry cancels the matching request and returns a late
presentation inline. Automatic cancellation never targets an unrelated
manually entered session.

An active or pending PiP presentation protects the source page from automatic
unloading, including when playback is paused. While a WebKit page has a video
in PiP, or is entering it, switching away from its tab or its Space keeps its
WKWebView in the window, out of sight below the window's content, where it
takes no clicks or keys and assistive technologies do not see it. One rule
places the view: it stays in the host showing it while the window draws that
host and the host still holds its page. Otherwise it shows in the newest host
the window draws that holds the page, or else waits in the window out of
sight, even after no tab holds it any more. It leaves the window only when the
window closes, and then goes to another open window that holds the page, or
else leaves every window. A Space the window does not show stays
hidden with its page's host in it, so the view leaves that host rather than
stay in a hidden view, which WebKit stops drawing; the host takes it back when
its Space shows again, as does the host of a pinned tab in another Space of a
group. The same holds for a Space's host the window drops without hiding it
first. The page keeps rendering, as
Chromium's hidden-but-painting page with a PiP video does, so scripts that draw
on animation frames, such as a site's captions, keep updating. WebKit's window
occlusion detection is off for that view meanwhile, so a covered Crest window
does not stop it either; a minimized window still does. When PiP ends, the
view leaves the window unless a tab shows it again or a hidden Space still
holds it, which takes it back as before. Closing, explicitly
unloading, navigating, or terminating the source ends its presentation.
Locking a protected Space also closes its video, including a Space in the
background, as the core asks.

## When a video floats

Automatic entry floats a video only when, as the person leaves its tab, app
or desktop, the video is playing, never paused or ended, and the site allows it
Picture in Picture (`disablePictureInPicture` or
`controlslist="nopictureinpicture"` keep it out). It must also play with sound,
neither the page nor the tab muting it, unless the person lets muted video
float too. A video playing with sound comes first. Site Settings can block
automatic entry for a site. Manual entry is not subject to these checks.

Sound marks the video a person is watching. Previews, backgrounds and timeline
posts play muted, so by default a muted video never floats on its own, whatever
its controls look like.

- **WebKit** applies the checks in Crest's bridge, below.
- **Chromium** applies them in the engine. Its media session floats its one
  player with sound, and keeps that player while it is paused or the page mutes
  it, so the session floats only while it plays and offers to float that
  player, which it does only when the site allows it, and, unless muted video
  may float, while the page has not muted it. A paused player was often paused
  as it scrolled away and has no picture to show. A page that handles the
  session's Picture in Picture action itself, as a call floats its own
  document, decides for itself. A video that plays without sound, or in a muted
  tab, never joins the session (muting a tab takes its players out): when
  muted video may float, the first video playing now that its page allows
  floats instead (one with sound first, then the one that started last) or,
  for the entry that follows the page leaving the screen, the first that
  played as it left. The engine pauses a muted video in a
  hidden page and resumes it as it enters; a video the page paused itself
  stays. Crest's host reports a video whose controls list asks for no
  Picture in Picture as unavailable to the browser's own entry, which the
  session and the muted path both read, so it stays too; the page's own
  request is unchanged.

## Recognizing a player in WebKit

The bridge runs in a named isolated content world in every frame. Popups may
share a user-content controller, so scripts are installed once per controller
and messages are routed by their originating WKWebView.

Automatic entry requires all of the following:

- A playing video with current frame data and nonzero video dimensions, with
  sound (not muted, a volume above zero and an enabled audio track) unless muted video
  may float.
- A rendered player at least 160 × 90 CSS pixels intersecting the viewport.
- WebKit presentation support and no website PiP opt-out
  (`disablePictureInPicture` or `controlslist="nopictureinpicture"`).
- A visible video and ancestor chain: hidden, inert, transparent or
  presentation-only content is excluded.

A player qualifies whatever its controls, including controls that hide
themselves and an overlay that takes the pointer from the video. A bounded media set is updated from DOM, playback and volume
events, with coalesced state reports rather than periodic full-document
polling.

Parents propagate iframe eligibility across frame boundaries. Each hop checks
the sender's Window identity, so a cross-origin player can account for its
embedding frame's presentation role and visibility. The parent messages carry
only eligibility, never media URLs or page contents.

An iframe with `role="presentation"` is excluded even when it embeds a
playing video. Frame eligibility is evaluated separately from the player's own
state.

Classification intentionally favors skipping an ambiguous player over opening
decorative video. Sites with closed shadow trees or media restrictions may need
additional compatibility work. Manual PiP remains a separate WebKit capability
and is not subject to the automatic classifier.

## Validation

Retained tests cover the player's resize geometry, and the bridge hiding a
floated video's text tracks only while it finds a caption container, showing
them again when the container goes, and posting a caption segment's inline
style change. The core's tests cover ending PiP when a page comes back on
screen, and the return control's routing to the owning window, Space and tab.

Exercise the actual macOS PiP controls in an isolated app with a disposable video
fixture on both engines. Check each automatic trigger independently, including
leaving a full-screen desktop, then check manual entry, Return to tab from
another tab, Space and browser window, coming back to the source tab by the
sidebar, a Space switch and a shortcut, ordinary Close, playback continuity, and
source navigation or closure. These native UI checks complement the core's
tests; a reported return does not establish that the native control sends it.

## Media pipeline

Copying `video.currentSrc` into a new native player would discard the original
pipeline. It cannot generally recreate Media Source Extensions, encrypted
media, authentication, or site controls. Native PiP keeps the original WebKit
page and media pipeline alive.

The Chromium adapter uses the same macOS controller WebKit uses for its
remote layer. Both engines own their live media and send the system a
presentation surface. Text-Track Subtitles follow the engine's rendering of
that surface; Page Subtitles come from the page, as "Subtitles" describes. See [WebKit's controller integration](https://github.com/WebKit/WebKit/blob/main/Source/WebCore/platform/mac/VideoPresentationInterfaceMac.mm).
