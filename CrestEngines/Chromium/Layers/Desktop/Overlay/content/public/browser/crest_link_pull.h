#ifndef CONTENT_PUBLIC_BROWSER_CREST_LINK_PULL_H_
#define CONTENT_PUBLIC_BROWSER_CREST_LINK_PULL_H_

#include "content/common/content_export.h"

namespace gfx {
class Point;
}

namespace content {
struct DropData;
class WebContents;

// A mouse drag that passed Aura's data-control and native input checks.
using CrestLinkPull = bool (*)(WebContents*, const DropData&, const gfx::Point&);
CONTENT_EXPORT void SetCrestLinkPull(CrestLinkPull callback);
}  // namespace content

#endif  // CONTENT_PUBLIC_BROWSER_CREST_LINK_PULL_H_
