#include "chrome/browser/ui/crest/crest_desktop_file_picture.h"

#include <optional>
#include <utility>

#include "base/functional/bind.h"
#include "base/functional/callback.h"
#include "base/location.h"
#include "base/task/sequenced_task_runner.h"

namespace crest {

// A host without the system's thumbnails draws no picture of a file; its
// interface shows the file's kind instead. The Windows layer builds its own
// definition in place of this one.
void DrawFilePicture(const base::FilePath& file, const gfx::Size& size, FilePictureDrawn drawn) {
  base::SequencedTaskRunner::GetCurrentDefault()->PostTask(
      FROM_HERE, base::BindOnce(std::move(drawn), std::optional<FilePicture>()));
}

}  // namespace crest
