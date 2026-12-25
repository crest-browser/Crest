#ifndef CHROME_BROWSER_UI_CREST_CREST_DESKTOP_FILE_DRAG_H_
#define CHROME_BROWSER_UI_CREST_CREST_DESKTOP_FILE_DRAG_H_

#include <cstdint>
#include <optional>

#include "base/containers/span.h"
#include "third_party/skia/include/core/SkBitmap.h"
#include "ui/gfx/geometry/point.h"
#include "ui/gfx/native_ui_types.h"

namespace base {
class FilePath;
}

namespace gfx {
class ImageSkia;
class Size;
class Vector2d;
}  // namespace gfx

namespace crest {

// `png`, a file's picture as DrawFilePicture draws it, laid whole and in its
// own proportions in the middle of a clear room `room` pixels large, as the
// interface lays a file's picture in its place, never cut, stretched or
// enlarged. Empty when it can't be read. It may run away from the UI thread.
SkBitmap PictureInRoom(base::span<const uint8_t> png, const gfx::Size& room);

// How a file carried with the pointer was put down: whether a drop target
// took it, and where the pointer let it go, in screen DIPs.
struct FileDrop {
  bool handed_on = false;
  gfx::Point screen_point;
};

// Carries `file` with the pointer as the system's file manager drags a file,
// as the Mac's BrowserDownloadFilePickUpView begins its dragging session:
// copied wherever it is put down, so a folder copies it and a page or an app
// takes it in. `picture` travels under the pointer, `grip` DIPs from its top
// left, where the press caught it. It goes through Chromium's drag client for
// the window, as Chromium drags a download from its own list
// (DragDownloadItem), so it serves every aura desktop.
//
// `source` is the view the press went to, and only a left press there that is
// still down and has started no drag yet lifts the file, as Chromium asks of
// a page's own drag. The call runs the system's drag loop and returns once
// the file is put down; none when no drag began.
std::optional<FileDrop> CarryFile(gfx::NativeView source,
                                  const base::FilePath& file,
                                  const gfx::ImageSkia& picture,
                                  const gfx::Vector2d& grip);

}  // namespace crest

#endif  // CHROME_BROWSER_UI_CREST_CREST_DESKTOP_FILE_DRAG_H_
