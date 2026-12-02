#ifndef CHROME_BROWSER_UI_CREST_CREST_DESKTOP_SCREEN_SHARING_H_
#define CHROME_BROWSER_UI_CREST_CREST_DESKTOP_SCREEN_SHARING_H_

#include <memory>
#include <optional>

class DesktopMediaPicker;

namespace content {
struct MediaStreamRequest;
class WebContents;
}  // namespace content

namespace crest {
namespace engine {
struct ChooseShareSource;
struct StopMediaCapture;
}  // namespace engine

// A Crest page asks the core before choosing a tab, window or display.
std::unique_ptr<DesktopMediaPicker> CreateDesktopScreenSharingPicker(
    content::WebContents* contents,
    const content::MediaStreamRequest& request);

// Empty when the desktop picker did not make the offer.
std::optional<bool> AnswerDesktopShareChoice(
    const engine::ChooseShareSource& choice);

// Ends display capture for a page even while its view stays in the archive.
std::optional<bool> StopDesktopScreenSharing(
    const engine::StopMediaCapture& request);

}  // namespace crest

#endif  // CHROME_BROWSER_UI_CREST_CREST_DESKTOP_SCREEN_SHARING_H_
