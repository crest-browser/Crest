# Check: Peek's corners on the Mac (one build)

The change: `corner-audit.patch`, made at main e636ca67a.

1. In a NEW worktree or clean clone under ~/Dev (never Paul's own checkouts), on e636ca67a, apply the patch. Take the shared build slot, and check that 15 GiB are free.
2. Build the Mac app once, arm64, Debug. Use Crest's Chromium engine if it's already on this Mac; if not, build with WebKit only and say so. Install or download nothing new (the repository's own pinned build tools that are already here are fine).
3. Run `swift-format lint --strict` with the repository's settings on the five changed Swift files.
4. Before starting the copy: prove with a harmless read and write test that the sandbox-exec block stops it from reaching Paul's own Crest library. Then start it isolated, with a made-up library: CREST_ISOLATED_SESSION=1, CREST_ISOLATED_PERSISTENCE_ID, CREST_USE_IN_MEMORY_CREDENTIALS=1. Set `crest.onboarding.completed` for that id only.
5. Serve this folder with `python3 -m http.server 8123 --bind 127.0.0.1`. Open light.html, then Option-click "A dark page" so it opens in Peek. Open dark.html and do it again there.
6. Take PNG pictures of the test window only, with the window's own id (`screencapture -l`), so nothing else of Paul's screen is in them: Peek over the light page, Peek over the dark page, Peek over a Split View, and Peek with Window Border off in Appearance.
7. Look at the enlarged corners. Expected: no pale line around the dark page in Peek, and no dark square outside the page's rounded corners. The Peek still opens, moves out of its link, closes back into it, and takes a click in its page and a click beside it.
8. Keep the window short-lived and out of the way of Paul's work. Afterwards quit the copy, unregister it with lsregister -u, and delete the copy, its library, the worktree and the build. Never touch Paul's installed Crest. Free the build slot.

Report each step as passed, failed or not done, and the folder of the pictures. Don't commit, push or open a pull request.
