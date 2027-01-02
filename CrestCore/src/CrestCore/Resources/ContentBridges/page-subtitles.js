(() => {
  "use strict";
  const handler = globalThis.webkit?.messageHandlers?.crestPageSubtitles;
  if (!handler || typeof MutationObserver !== "function") return;

  // Site Caption Readers: the sites that draw their subtitles as page
  // elements over the video, each with the hosts it matches (a host and its
  // subdomains), the subtitle container, each subtitle line in it and each
  // separately styled segment of a line.
  const readers = [
    {
      hosts: ["youtube.com", "m.youtube.com", "youtube-nocookie.com"],
      root: ".ytp-caption-window-container",
      line: ".caption-visual-line",
      segment: ".ytp-caption-segment",
    },
  ];
  const host = location.hostname;
  const matching = readers.filter(reader => reader.hosts.some(name => host === name || host.endsWith("." + name)));
  if (!matching.length) return;

  // The most text one message carries, in UTF-16 units, and the most runs,
  // as the player caps them too; and how far up from the video the bridge
  // looks for its player.
  const maximumLength = 500, maximumRuns = 64, maximumDepth = 6;
  // A message is the lines shown now, each a list of runs: text with the
  // colour, as the segment's inline CSS gives it, and the italic, bold and
  // underline it is drawn with. No subtitles is a message with no lines.
  const none = JSON.stringify({ lines: [] });
  let video = null, observer = null, posted = none;

  const unstyled = { color: null, italic: false, bold: false, underline: false };

  // A segment's style as its own inline style sets it. The site writes its
  // own and the viewer's caption options there.
  const styleOf = element => {
    const style = element.style;
    const weight = style.fontWeight;
    return {
      color: style.color || null,
      italic: style.fontStyle === "italic",
      bold: weight === "bold" || Number(weight) >= 600,
      underline: `${style.textDecoration} ${style.textDecorationLine}`.includes("underline"),
    };
  };

  const sameStyle = (run, other) => run.color === other.color && run.italic === other.italic &&
    run.bold === other.bold && run.underline === other.underline;

  // Splits the segments into lines at each line element and each line break
  // in their text, keeping each segment's style on its runs.
  const linesOf = groups => {
    const lines = [];
    for (const segments of groups) {
      let line = [];
      lines.push(line);
      for (const { text, style } of segments) {
        text.split("\n").forEach((part, index) => {
          if (index > 0) lines.push(line = []);
          line.push({ text: part, ...style });
        });
      }
    }
    return lines;
  };

  // Collapses a line's whitespace across its runs as if they were one text,
  // trims the line, drops the runs left empty and joins neighbours that
  // share a style.
  const cleanLine = line => {
    const runs = [];
    for (const run of line) {
      const previous = runs[runs.length - 1];
      let text = run.text.replace(/\s+/g, " ");
      if (!previous || previous.text.endsWith(" ")) text = text.replace(/^ /, "");
      if (!text) continue;
      if (previous && sameStyle(previous, run)) previous.text += text;
      else runs.push({ ...run, text });
    }
    while (runs.length) {
      const last = runs[runs.length - 1];
      last.text = last.text.replace(/ $/, "");
      if (last.text) break;
      runs.pop();
    }
    return runs;
  };

  // Keeps the first runs up to the caps, cutting the last one short, never
  // between the two halves of a surrogate pair, and drops the rest.
  const capped = lines => {
    let room = maximumLength, count = maximumRuns;
    const kept = [];
    for (const line of lines) {
      const runs = [];
      for (const run of line) {
        if (room <= 0 || count <= 0) break;
        let text = run.text;
        if (text.length > room) {
          const end = room;
          const high = text.charCodeAt(end - 1);
          text = text.slice(0, high >= 0xd800 && high <= 0xdbff ? end - 1 : end);
          room = 0;
        } else {
          room -= text.length;
        }
        if (!text) break;
        runs.push({ ...run, text });
        count--;
      }
      if (runs.length) kept.push(runs);
      if (room <= 0 || count <= 0) break;
    }
    return kept;
  };

  const clean = groups => capped(linesOf(groups).map(cleanLine).filter(line => line.length));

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
        return belongsTo(root, player, element) ? { player, root, reader } : null;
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

  // Each line element's segments with their styles, or a line without
  // segments as one, or the container's text unstyled when it has no lines.
  const read = () => {
    const container = video && containerFor(video);
    if (!container) return [];
    const { root, reader } = container;
    const lines = Array.from(root.querySelectorAll(reader.line), line => {
      const segments = line.querySelectorAll(reader.segment);
      return Array.from(segments.length ? segments : [line],
        segment => ({ text: segment.textContent ?? "", style: styleOf(segment) }));
    });
    return clean(lines.length ? lines : [[{ text: root.textContent ?? "", style: unstyled }]]);
  };

  const post = lines => {
    const message = JSON.stringify({ lines });
    if (message === posted) return;
    posted = message;
    try { handler.postMessage({ lines }); } catch (_) {}
  };

  // The floated video's text tracks the bridge switched from showing to
  // hidden.
  const hiddenTracks = new Set();

  // While the bridge reads the floated video's subtitles from a caption
  // container, the video shows none of its own text tracks, as the player
  // would draw their cues too, under the bridge's lines. YouTube shows a
  // track when its video floats on WebKit. Only a showing track is switched,
  // so the change events the bridge's own switches fire find nothing left to
  // do. A track the bridge hid that the site has since switched to another
  // mode is no longer the bridge's to show again, even if the site hides it
  // later.
  const hideTracks = () => {
    for (const track of hiddenTracks) {
      if (track.mode !== "hidden") hiddenTracks.delete(track);
    }
    for (const track of video?.textTracks ?? []) {
      if (track.mode !== "showing") continue;
      track.mode = "hidden";
      hiddenTracks.add(track);
    }
  };

  // Shows again only the tracks the bridge hid that are still the video's
  // and still hidden, as the site may have changed them since. It forgets
  // every track it hid, so the change events its own switches fire find
  // nothing left to show.
  const restoreTracks = () => {
    const tracks = Array.from(video?.textTracks ?? []);
    for (const track of hiddenTracks) {
      if (track.mode === "hidden" && tracks.includes(track)) track.mode = "showing";
    }
    hiddenTracks.clear();
  };

  // Without a caption container the bridge has no lines to show, so the
  // video keeps its own tracks and the player draws their cues instead. The
  // container may appear or vanish while the video floats.
  const syncTracks = () => {
    if (video && containerFor(video)) hideTracks();
    else restoreTracks();
  };

  // Whether a node sits inside a caption container of a reader for this
  // page, where a style change alters the lines the bridge reads.
  const inCaptions = node => matching.some(reader => node.closest?.(reader.root));

  // The player's own controls change their inline styles all the time, as
  // its progress bar does, so only a change of the captions or of the
  // player's elements reads the subtitles again.
  const mutated = records => {
    if (records.every(record => record.type === "attributes" && !inCaptions(record.target))) return;
    syncTracks();
    post(read());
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
    video?.textTracks.removeEventListener("change", syncTracks);
    video?.textTracks.removeEventListener("addtrack", syncTracks);
    restoreTracks();
    video = null;
    post([]);
  };

  const attach = element => {
    // On WebKit the presentation mode changes before the player opens, and
    // the app drops lines that arrive while no player is open, so when the
    // video then enters Picture in Picture, post its current line again.
    if (video === element) {
      posted = none;
      post(read());
      return;
    }
    detach();
    video = element;
    // The site may draw its container only once subtitles are on, so watch
    // the player around the video rather than one container.
    const player = containerFor(element)?.player || outermostPlayer(element);
    // A segment's inline style carries its colour and style, which the site
    // may change without changing its text.
    observer = new MutationObserver(mutated);
    observer.observe(player, {
      childList: true, subtree: true, characterData: true, attributes: true, attributeFilter: ["style"],
    });
    // A video the page removes while it floats no longer passes its events
    // through the document, so hear it leave on the video, by either event.
    element.addEventListener("leavepictureinpicture", detach);
    element.addEventListener("webkitpresentationmodechanged", presentationChanged);
    // The site may show or add a track at any time while the video floats.
    element.textTracks.addEventListener("change", syncTracks);
    element.textTracks.addEventListener("addtrack", syncTracks);
    syncTracks();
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
