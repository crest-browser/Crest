    ,
    inspectForTesting(selector) {
      const selectedRoot = document.querySelector(selector);
      const root = selectedRoot?.shadowRoot || selectedRoot;
      if (!root) return null;
      const reading = read(root, root instanceof HTMLFormElement ? focusRootFor : rootFor);
      return { formID: reading.formID, readingID: reading.readingID, fields: reading.fields };
    },
    captureForTesting(selector) {
      const selectedRoot = document.querySelector(selector);
      const root = selectedRoot?.shadowRoot || selectedRoot;
      if (!root) return false;
      capture(root, "submit", null);
      return true;
    },
    focusForTesting(selector) {
      const input = document.querySelector(selector);
      if (!isReadable(input)) return false;
      return reportFocus(input);
    },
    // The person's own edit of the field `selector` names, as a trusted
    // input event makes it; true once the field is theirs, which waits for
    // every agent's input on its way to be through.
    editForTesting(selector) {
      const input = document.querySelector(selector);
      if (!isControl(input)) return false;
      releaseAgentFill(input);
      return !agentFills.has(input);
    }
