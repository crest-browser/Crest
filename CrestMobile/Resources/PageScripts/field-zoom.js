// WebKit zooms a page in to a field with small text, unless the page's viewport
// asks not to be zoomed. Crest calls this with `holds` to ask that for the page,
// or to give the page its own viewport back.
const fieldZoom = (window.crestFieldZoom ??= new (class {
  kept = new WeakMap();
  observer = new MutationObserver(() => this.hold());

  start() {
    this.observer.observe(document, {
      attributeFilter: ['content', 'name'],
      attributes: true,
      childList: true,
      subtree: true,
    });
    document.addEventListener('DOMContentLoaded', () => this.hold(), { once: true });
    this.holds = true;
    this.hold();
  }

  stop() {
    this.observer.disconnect();
    this.holds = false;
    this.viewports.forEach((meta) => {
      const { own, held } = this.kept.get(meta) ?? {};
      if (held !== undefined && meta.content === held) meta.content = own;
    });
  }

  get viewports() {
    return document.querySelectorAll('meta[name="viewport" i]');
  }

  hold() {
    if (!this.holds) return;
    if (!this.viewports.length && document.readyState !== 'loading') this.addViewport();
    this.viewports.forEach((meta) => {
      const own = meta.content;
      if (this.kept.get(meta)?.held === own) return;
      const rest = own.split(/[,;]/).filter((part) => part.trim() && !/^\s*user-scalable\s*=/i.test(part));
      const held = [...rest, 'user-scalable=no'].join(',');
      this.kept.set(meta, { own, held });
      meta.content = held;
    });
  }

  addViewport() {
    if (!(document instanceof HTMLDocument) || !document.head) return;
    const meta = document.createElement('meta');
    meta.name = 'viewport';
    meta.content = 'user-scalable=yes';
    document.head.append(meta);
  }
})());
if (holds && !fieldZoom.holds) fieldZoom.start();
if (!holds && fieldZoom.holds) fieldZoom.stop();
