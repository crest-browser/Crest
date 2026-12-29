# Third part: sharp page edges while Spaces change

The change: `corner-audit-all.patch` holds everything (both earlier patches plus this correction), made at main e636ca67a. Only three Swift files differ from the build already in ~/Dev/Crest-corner-audit: SpaceContentFrame.swift, SpaceContentPagesView.swift and BrowserSpacePageSurface.swift.

1. In that worktree, bring the files to the state of the full patch (undo the earlier patches with git, apply this one). Build once, incrementally, Debug arm64. Take the shared build slot, 15 GiB free. Fix only an obvious compile error and report the exact change.
2. `swift-format lint --strict` on every Swift file the patch changes.
3. Same safety steps as before: prove the sandbox-exec block on Paul's Crest library before the start, isolated, made-up library, window short-lived and behind others, pictures of the test window only.
4. Two Spaces, a light page and a dark page. Stills at rest and in the middle of a slide, on the 1x display, and on a 2x display too if one is connected or built in. Compare the outermost pixels of the left, right, top and bottom page edge at rest and in the slide: they must be the same, with no half covered pixel. Repeat with Window Border at 3 and at 10, and with the sidebar on the right.
5. Save these lossless PNGs in ~/Dev/Crest-agent-tools/corner-audit/page/ (the raw window pictures, not enlarged):
   - space-rest.png and space-mid.png: the window with the dark page at rest, and about halfway through a Space change
   - peek-over-light.png and peek-over-dark.png: Peek showing a dark page, over the light and over the dark page (reuse the pictures of part one)
   - split-mid.png: a Split View halfway through (reuse part two's)
6. Quit and unregister the test copy, stop the page server, free the build slot. Leave the folder ~/Dev/Crest-corner-audit where it is: Paul will be asked about it.
