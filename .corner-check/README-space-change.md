# Second part: page corners while Spaces change on the Mac

The change: `mac-space-change.patch`, applied after `corner-audit.patch` (same worktree, incremental build).

Run these before the clean-up of the first part, in the same made-up library and with the same conditions.

1. Apply the patch, regenerate the Xcode project if new files need it (`mise run bootstrap` with tools already here), build once more. If it doesn't compile, fix only the obvious error and report the exact change. `swift-format lint --strict` on the changed Swift files.
2. Make sure Reduce Motion is off for the test, without changing Paul's own setting: if Paul has it on, stop and report.
3. Two Spaces, a dark page (dark.html) in one and a light page (light.html) in the other, sidebar docked on the left.
4. Film ONLY the test window (`screencapture -v -l <window id>`, or a quick series of `screencapture -l` stills) while the Space changes with the menu's Next Space and Previous Space. If a slower slide is needed to catch the middle, hold a two finger swipe over the sidebar with swipe.swift.
5. Take PNG stills at rest, about a quarter, half and nearly done. Enlarge all four corners of the page area in each, 8 times or more.
   Expected: all four corners stay rounded at the same place as at rest, the thin edge and soft shadow stay still, and the pages pass beneath them. The curve runs smoothly into the straight sides, with no angle. No jump of the page's edge as the slide starts or ends.
6. The same with a Split View in one Space: the focused card's coloured ring stays inside the frame and isn't cut. It may move 1.5 points inwards while it slides.
7. The same with: the sidebar on the right, the sidebar hidden, Window Border at 0 and at its largest, a Start Page in one Space.
8. After each change the page takes clicks and scrolling at once. Quick changes back and forth end on the right Space. Turn off sliding pages in Appearance: pages fade, with nothing odd at the corners. Resize the sidebar and the window afterwards.
9. Say whether the slide looks as smooth as before.

Save the pictures and films in ~/Dev/Crest-agent-tools/corner-audit/space-change/, then clean up as the first part says.
