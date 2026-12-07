#include "chrome/browser/ui/crest/crest_desktop_file_picture.h"

#include <windows.h>

#include <shlobj.h>
#include <shobjidl.h>
#include <wrl/client.h>

#include <algorithm>
#include <optional>
#include <utility>

#include "base/files/file_path.h"
#include "base/files/file_util.h"
#include "base/functional/bind.h"
#include "base/functional/callback.h"
#include "base/location.h"
#include "base/task/sequenced_task_runner.h"
#include "base/task/single_thread_task_runner.h"
#include "base/task/task_traits.h"
#include "base/task/thread_pool.h"
#include "base/win/scoped_gdi_object.h"
#include "base/win/scoped_hdc.h"
#include "third_party/skia/include/core/SkBitmap.h"
#include "third_party/skia/include/core/SkColor.h"
#include "ui/gfx/codec/png_codec.h"
#include "ui/gfx/geometry/size.h"

namespace crest {

namespace {

// What the shell is asked to draw, in turn: the file's own thumbnail, which
// shows its contents, then its icon.
struct PictureKind {
  SIIGBF flags;
  bool shows_contents;
};

constexpr PictureKind kPictureKinds[] = {
    {SIIGBF_THUMBNAILONLY, true},
    {SIIGBF_ICONONLY, false},
};

// The bitmap the shell drew, as Skia's bitmap of the same pixels, top row
// first. The shell's pictures carry premultiplied alpha, as Skia's do,
// except a thumbnail of a picture with none, whose alpha is zero
// throughout: that one is opaque.
std::optional<SkBitmap> BitmapFrom(HBITMAP drawn) {
  BITMAP description{};
  if (!::GetObject(drawn, sizeof(description), &description) || description.bmWidth <= 0 ||
      description.bmHeight <= 0) {
    return std::nullopt;
  }
  SkBitmap bitmap;
  if (!bitmap.tryAllocN32Pixels(description.bmWidth, description.bmHeight)) return std::nullopt;
  BITMAPINFO info{};
  info.bmiHeader.biSize = sizeof(info.bmiHeader);
  info.bmiHeader.biWidth = description.bmWidth;
  info.bmiHeader.biHeight = -description.bmHeight;
  info.bmiHeader.biPlanes = 1;
  info.bmiHeader.biBitCount = 32;
  info.bmiHeader.biCompression = BI_RGB;
  base::win::ScopedGetDC screen(nullptr);
  if (::GetDIBits(screen, drawn, 0, description.bmHeight, bitmap.getPixels(), &info, DIB_RGB_COLORS) !=
      description.bmHeight) {
    return std::nullopt;
  }
  uint32_t* pixels = bitmap.getAddr32(0, 0);
  uint32_t* const end = pixels + static_cast<size_t>(bitmap.width()) * bitmap.height();
  if (std::all_of(pixels, end, [](uint32_t pixel) { return SkColorGetA(pixel) == 0; })) {
    std::for_each(pixels, end, [](uint32_t& pixel) { pixel |= SkColorSetARGB(0xFF, 0, 0, 0); });
  }
  bitmap.notifyPixelsChanged();
  return bitmap;
}

// Draws `file` within `size` on a COM thread, as Explorer draws it.
std::optional<FilePicture> Draw(const base::FilePath& file, const gfx::Size& size) {
  if (!base::PathExists(file) || base::DirectoryExists(file)) return std::nullopt;
  Microsoft::WRL::ComPtr<IShellItemImageFactory> factory;
  if (FAILED(::SHCreateItemFromParsingName(file.value().c_str(), nullptr, IID_PPV_ARGS(&factory)))) {
    return std::nullopt;
  }
  const SIZE extent{size.width(), size.height()};
  for (const PictureKind& kind : kPictureKinds) {
    HBITMAP handle = nullptr;
    if (FAILED(factory->GetImage(extent, kind.flags, &handle)) || !handle) continue;
    const base::win::ScopedGDIObject<HBITMAP> drawn(handle);
    const std::optional<SkBitmap> bitmap = BitmapFrom(drawn.get());
    if (!bitmap) continue;
    std::optional<std::vector<uint8_t>> png =
        gfx::PNGCodec::EncodeBGRASkBitmap(*bitmap, /*discard_transparency=*/false);
    if (png) return FilePicture{std::move(*png), kind.shows_contents};
  }
  return std::nullopt;
}

}  // namespace

void DrawFilePicture(const base::FilePath& file, const gfx::Size& size, FilePictureDrawn drawn) {
  if (size.IsEmpty()) {
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(
        FROM_HERE, base::BindOnce(std::move(drawn), std::optional<FilePicture>()));
    return;
  }
  base::ThreadPool::CreateCOMSTATaskRunner(
      {base::MayBlock(), base::TaskPriority::USER_VISIBLE, base::TaskShutdownBehavior::SKIP_ON_SHUTDOWN})
      ->PostTaskAndReplyWithResult(FROM_HERE, base::BindOnce(&Draw, file, size), std::move(drawn));
}

}  // namespace crest
