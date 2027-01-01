#ifndef CONTENT_PUBLIC_BROWSER_CREST_FULLSCREEN_PLAYER_H_
#define CONTENT_PUBLIC_BROWSER_CREST_FULLSCREEN_PLAYER_H_

#include "base/functional/callback_forward.h"
#include "base/supports_user_data.h"
#include "content/common/content_export.h"

namespace content {

class WebContents;

// Reserve the native window only after Chromium accepts the source page.
CONTENT_EXPORT void EnterCrestPageFullscreen(WebContents* contents,
                                             bool (*reserve)(WebContents*));

// WebContents user data owned by the Mac host for the lifetime of a separate
// fullscreen player. Ordinary tabs and inline fullscreen never carry it.
inline constexpr char kCrestFullscreenPlayerKey = 0;

class CrestFullscreenPlayer : public base::SupportsUserData::Data {
 public:
  virtual bool RejectNestedFullscreen() = 0;
  virtual void AfterExit(base::OnceClosure command) = 0;
};

}  // namespace content

#endif  // CONTENT_PUBLIC_BROWSER_CREST_FULLSCREEN_PLAYER_H_
