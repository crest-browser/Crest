#ifndef CHROME_BROWSER_UI_CREST_CREST_DESKTOP_FILE_PICTURE_H_
#define CHROME_BROWSER_UI_CREST_CREST_DESKTOP_FILE_PICTURE_H_

#include <cstdint>
#include <optional>
#include <vector>

#include "base/functional/callback_forward.h"

namespace base {
class FilePath;
}

namespace gfx {
class Size;
}

namespace crest {

// A picture of a file as the system draws it, PNG encoded: the file's own
// contents where the system has a thumbnail for its kind, as the Mac's Quick
// Look thumbnail (BrowserDownloadThumbnail), or else the file's icon.
struct FilePicture {
  std::vector<uint8_t> png;
  // Whether the picture shows the file's contents rather than only its icon.
  bool shows_contents = false;
};

using FilePictureDrawn = base::OnceCallback<void(std::optional<FilePicture>)>;

// Draws `file` to fit within `size` pixels, away from the UI thread, and
// answers on the calling sequence: none for a file that is missing or a
// folder, or one the system draws no picture of. A host that has no system
// thumbnails answers none, and its interface shows the file's kind instead.
// Each host builds one definition: the Windows layer's draws with the shell's
// own thumbnails and icons, and the desktop layer's answers none.
void DrawFilePicture(const base::FilePath& file, const gfx::Size& size, FilePictureDrawn drawn);

}  // namespace crest

#endif  // CHROME_BROWSER_UI_CREST_CREST_DESKTOP_FILE_PICTURE_H_
