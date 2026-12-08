(() => {
  "use strict";
  const handler = globalThis.webkit?.messageHandlers?.crestPageSubtitles;
  if (!handler || typeof MutationObserver !== "function") return;

  // Site Caption Readers: the sites that draw their subtitles as page
  // elements over the video, each with the hosts it matches (a host and its
  // subdomains), the subtitle container and each subtitle line in it.
  const readers = [
    {
      hosts: ["youtube.com", "m.youtube.com", "youtube-nocookie.com"],
      root: ".ytp-caption-window-container",
      line: ".caption-visual-line",
    },
  ];
  const host = location.hostname;
  const matching = readers.filter(reader => reader.hosts.some(name => host === name || host.endsWith("." + name)));
  if (!matching.length) return;

  // The most text one message carries, and how far up from the video the
  // bridge looks for its player.
  const maximumLength = 500, maximumDepth = 6;
  let video = null, observer = null, posted = "";

  const clean = text => text.split("\n").map(line => line.replace(/\s+/g, " ").trim())
    .filter(Boolean).join("\n").slice(0, maximumLength);

  // A container belongs to the floated video only when no other video in
  // the same player sits closer to it, as another player's does. A second
  // video inside the same player, such as an ad's, is as close.
  const belongsTo = (root, player, element) => {
    for (const other of player.querySelectorAll("video")) {
      if (other === element) continue;
      let ancestor = root.parentElement;
      while (ancestor && ancestor !== player && !ancestor.contains(other)) ancestor = ancestor.parentElement;
      if (ancestor !== player) return false;
    }
    return true;
  };

  // The ancestors of an element the bridge looks through for its player,
  // nearest first, short of the document's body.
  const ancestors = function* (element) {
    for (let node = element.parentElement, depth = 0;
         node && node !== document.body && node !== document.documentElement && depth < maximumDepth;
         node = node.parentElement, depth++) {
      yield node;
    }
  };

  const containerFor = element => {
    for (const player of ancestors(element)) {
      for (const reader of matching) {
        const root = player.querySelector(reader.root);
        if (!root) continue;
        return belongsTo(root, player, element) ? { player, root, line: reader.line } : null;
      }
    }
    return null;
  };

  // The highest ancestor containerFor searches, so the observer sees any
  // container that search could find, or the video itself when it has none.
  const outermostPlayer = element => {
    let outermost = element;
    for (const player of ancestors(element)) outermost = player;
    return outermost;
  };

  const read = () => {
    const container = video && containerFor(video);
    if (!container) return "";
    const lines = Array.from(container.root.querySelectorAll(container.line), line => line.textContent ?? "");
    return clean(lines.length ? lines.join("\n") : container.root.textContent ?? "");
  };

  const post = text => {
    if (text === posted) return;
    posted = text;
    try { handler.postMessage(text); } catch (_) {}
  };

  // On WebKit, the floated video leaves when its presentation mode changes
  // to any other mode.
  const presentationChanged = event => {
    if (event.currentTarget.webkitPresentationMode !== "picture-in-picture") detach();
  };

  const detach = () => {
    observer?.disconnect();
    observer = null;
    video?.removeEventListener("leavepictureinpicture", detach);
    video?.removeEventListener("webkitpresentationmodechanged", presentationChanged);
    video = null;
    post("");
  };

  const attach = element => {
    // On WebKit the presentation mode changes before the player opens, and
    // the app drops lines that arrive while no player is open, so when the
    // video then enters Picture in Picture, post its current line again.
    if (video === element) {
      posted = "";
      post(read());
      return;
    }
    detach();
    video = element;
    // The site may draw its container only once subtitles are on, so watch
    // the player around the video rather than one container.
    const player = containerFor(element)?.player || outermostPlayer(element);
    observer = new MutationObserver(() => post(read()));
    observer.observe(player, { childList: true, subtree: true, characterData: true });
    // A video the page removes while it floats no longer passes its events
    // through the document, so hear it leave on the video, by either event.
    element.addEventListener("leavepictureinpicture", detach);
    element.addEventListener("webkitpresentationmodechanged", presentationChanged);
    post(read());
  };

  // Only the document whose own video floats reads its subtitles.
  document.addEventListener("enterpictureinpicture", event => {
    const element = event.target;
    if (element instanceof HTMLVideoElement && document.pictureInPictureElement === element) attach(element);
  }, true);
  // WebKit can float a video through its presentation mode alone.
  document.addEventListener("webkitpresentationmodechanged", event => {
    const element = event.target;
    if (!(element instanceof HTMLVideoElement)) return;
    if (element.webkitPresentationMode === "picture-in-picture") attach(element);
    else if (element === video) detach();
  }, true);
  addEventListener("pagehide", detach);
})();
