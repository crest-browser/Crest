import Foundation

/// The scripts that give a page an agent's files, the same on both engines.
/// They run in the page's own world, where the page makes and clicks its file
/// inputs, some of which are never in the document. What they keep there goes
/// by the upload's own name and leaves with it.
extension BrowserAgentPageScript {
    // MARK: - Static Variables

    /// How long the page's own functions stay replaced if Crest never says the
    /// upload ended, as when it quits.
    private static let abandonedMilliseconds = 30_000

    // MARK: - Actions - Uploads

    /// Presses the element `uid` names when it is a file input itself, which
    /// may be too small or too covered to click, and answers whether it was.
    static func pressFileInput(_ uid: String) -> Self {
        Self(
            source: state + """
                const target = element(\(json(uid)));
                if (!(target instanceof HTMLInputElement) || target.type !== "file") return false;
                target.click();
                return true;
                """)
    }

    /// Catches the next file picker the page opens, for upload `id`, in place
    /// of the picker itself. The page's own functions come back as soon as one
    /// is caught.
    static func catchFilePicker(for id: UUID) -> Self {
        Self(
            source: """
                const upload = { input: null, refusal: null, files: [], restore: () => {} };
                Object.defineProperty(globalThis, \(name(id)), { value: upload, configurable: true });
                const click = HTMLElement.prototype.click;
                const showPicker = HTMLInputElement.prototype.showPicker;
                const dispatchEvent = EventTarget.prototype.dispatchEvent;
                const systemPickers = ["showOpenFilePicker", "showDirectoryPicker"].filter((name) => window[name])
                  .map((name) => [name, window[name]]);
                const picks = (node) => node instanceof HTMLInputElement && node.type === "file";
                const caught = (input) => {
                  if (upload.input || upload.refusal) return;
                  if (input.webkitdirectory) upload.refusal = "folder";
                  else upload.input = input;
                  upload.restore();
                };
                const onClick = (event) => {
                  const node = event.composedPath()[0];
                  if (!picks(node) || node.disabled) return;
                  event.preventDefault();
                  caught(node);
                };
                // An input outside the document sends its click no further than itself.
                const watch = (node) => { if (picks(node)) node.addEventListener("click", onClick, { capture: true, once: true }); };
                upload.restore = () => {
                  removeEventListener("click", onClick, true);
                  HTMLElement.prototype.click = click;
                  if (showPicker) HTMLInputElement.prototype.showPicker = showPicker;
                  EventTarget.prototype.dispatchEvent = dispatchEvent;
                  for (const [name, original] of systemPickers) window[name] = original;
                  upload.restore = () => {};
                };
                addEventListener("click", onClick, true);
                HTMLElement.prototype.click = function () { watch(this); return click.call(this); };
                if (showPicker) HTMLInputElement.prototype.showPicker = function () {
                  if (!picks(this)) return showPicker.call(this);
                  caught(this);
                };
                EventTarget.prototype.dispatchEvent = function (event) {
                  if (!picks(this) || event?.type !== "click") return dispatchEvent.call(this, event);
                  watch(this);
                  // A click that can't be canceled would open the picker all the same.
                  return dispatchEvent.call(this, event.cancelable ? event
                    : new MouseEvent("click", { bubbles: event.bubbles, composed: event.composed, cancelable: true }));
                };
                for (const [name] of systemPickers) window[name] = () => {
                  upload.refusal ??= "system";
                  upload.restore();
                  return Promise.reject(new DOMException("The user aborted a request.", "AbortError"));
                };
                setTimeout(() => upload.restore(), \(abandonedMilliseconds));
                return true;
                """)
    }

    /// What the page asked for since `catchFilePicker(for:)`.
    static func caughtFilePicker(for id: UUID) -> Self {
        Self(
            source: held(id) + """
                return { asked: upload.input !== null, multiple: upload.input?.multiple === true, refusal: upload.refusal };
                """)
    }

    /// Starts the next file of upload `id`.
    static func addFile(named fileName: String, type: String, modified: Date, to id: UUID) -> Self {
        Self(
            source: held(id) + """
                upload.files.push({ name: \(json(fileName)), type: \(json(type)),
                  modified: \(Int64(modified.timeIntervalSince1970 * 1000)), pieces: [] });
                return true;
                """)
    }

    /// Adds `piece`, in base64, to the file upload `id` started last.
    static func addPiece(_ piece: String, to id: UUID) -> Self {
        Self(
            source: held(id) + """
                const text = atob("\(piece)");
                const bytes = new Uint8Array(text.length);
                for (let index = 0; index < text.length; index++) bytes[index] = text.charCodeAt(index);
                upload.files.at(-1).pieces.push(new Blob([bytes]));
                return true;
                """)
    }

    /// Gives the input the page asked with the files of upload `id`, as the
    /// picker would, and answers how many it took.
    static func finishUpload(_ id: UUID) -> Self {
        Self(
            source: held(id) + """
                const transfer = new DataTransfer();
                for (const file of upload.files) {
                  transfer.items.add(new File(file.pieces, file.name, { type: file.type, lastModified: file.modified }));
                }
                const input = upload.input;
                delete globalThis[\(name(id))];
                input.files = transfer.files;
                const taken = input.files.length;
                input.dispatchEvent(new Event("input", { bubbles: true, composed: true }));
                input.dispatchEvent(new Event("change", { bubbles: true }));
                return taken;
                """)
    }

    /// Ends upload `id` without files: the page's functions come back, and an
    /// input that asked hears that the person chose nothing.
    static func cancelUpload(_ id: UUID) -> Self {
        Self(
            source: """
                const upload = globalThis[\(name(id))];
                if (!upload) return true;
                upload.restore();
                delete globalThis[\(name(id))];
                upload.input?.dispatchEvent(new Event("cancel", { bubbles: true }));
                return true;
                """)
    }

    // MARK: - Static Variables - Scripts

    private static func name(_ id: UUID) -> String { "\"__crestUpload\(id.uuidString)\"" }

    /// Reads upload `id`, which a page that navigated away no longer has.
    private static func held(_ id: UUID) -> String {
        """
        const upload = globalThis[\(name(id))];
        if (!upload) return null;

        """
    }
}
