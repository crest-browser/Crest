// Off everywhere, on at /on, on three seconds after /later loads, off three seconds after /leaves loads.
chrome.action.disable();
chrome.tabs.onUpdated.addListener((id, change, tab) => {
  if (change.status !== "complete" || !tab.url) return;
  const path = new URL(tab.url).pathname;
  if (path === "/on" || path === "/leaves") chrome.action.enable(id);
  if (path === "/later") setTimeout(() => chrome.action.enable(id), 3000);
  if (path === "/leaves") setTimeout(() => chrome.action.disable(id), 3000);
});
