#include "chrome/browser/ui/crest/crest_desktop_file_drag.h"

#include <algorithm>
#include <memory>
#include <utility>

#include "base/files/file_path.h"
#include "base/task/current_thread.h"
#include "build/build_config.h"
#include "third_party/skia/include/core/SkCanvas.h"
#include "third_party/skia/include/core/SkColor.h"
#include "third_party/skia/include/core/SkImage.h"
#include "third_party/skia/include/core/SkRect.h"
#include "third_party/skia/include/core/SkSamplingOptions.h"
#include "ui/aura/client/drag_drop_client.h"
#include "ui/aura/env.h"
#include "ui/aura/window.h"
#include "ui/base/dragdrop/drag_drop_types.h"
#include "ui/base/dragdrop/mojom/drag_drop_types.mojom.h"
#include "ui/base/dragdrop/os_exchange_data.h"
#include "ui/base/dragdrop/os_exchange_data_provider.h"
#include "ui/display/screen.h"
#include "ui/gfx/codec/png_codec.h"
#include "ui/gfx/geometry/size.h"
#include "ui/gfx/geometry/vector2d.h"
#include "ui/gfx/geometry/vector2d_conversions.h"
#include "ui/gfx/geometry/vector2d_f.h"
#include "ui/gfx/image/image_skia.h"
#include "ui/gfx/image/image_skia_rep.h"

namespace crest {

SkBitmap PictureInRoom(base::span<const uint8_t> png, const gfx::Size& room) {
  const SkBitmap picture = gfx::PNGCodec::Decode(png);
  if (picture.drawsNothing() || room.IsEmpty()) return SkBitmap();
  SkBitmap drawn;
  if (!drawn.tryAllocN32Pixels(room.width(), room.height())) return SkBitmap();
  drawn.eraseColor(SK_ColorTRANSPARENT);
  // Whole and in its own proportions, never cut, stretched or enlarged.
  const float fit = std::min({1.0f, static_cast<float>(room.width()) / picture.width(),
                              static_cast<float>(room.height()) / picture.height()});
  const float width = picture.width() * fit;
  const float height = picture.height() * fit;
  SkCanvas canvas(drawn);
  canvas.drawImageRect(picture.asImage(),
                       SkRect::MakeXYWH((room.width() - width) / 2, (room.height() - height) / 2, width, height),
                       SkSamplingOptions(SkFilterMode::kLinear, SkMipmapMode::kLinear));
  return drawn;
}

std::optional<FileDrop> CarryFile(gfx::NativeView source,
                                  const base::FilePath& file,
                                  const gfx::ImageSkia& picture,
                                  const gfx::Vector2d& grip) {
  aura::Window* root = source ? source->GetRootWindow() : nullptr;
  aura::client::DragDropClient* client = root ? aura::client::GetDragDropClient(root) : nullptr;
  if (!client || client->IsDragDropInProgress() || picture.isNull() || file.empty() || !source->IsVisible()) {
    return std::nullopt;
  }
  // A press held elsewhere, such as on the window's caption, or one whose
  // release the system already took, lifts nothing, as WebContentsViewAura
  // asks of a page's drag.
  aura::Env* env = aura::Env::GetInstance();
  if (!env->ConsumeLeftMousePressForDrag(source)) return std::nullopt;
  const gfx::Point pointer = env->last_mouse_location();
  if (!source->GetBoundsInScreen().Contains(pointer)) return std::nullopt;

#if BUILDFLAG(IS_WIN)
  // Windows places the picture by its pixels, so the grip goes in them too,
  // as RenderWidgetHostImpl::StartDragging scales a page's drag offset.
  const float scale = picture.image_reps().empty() ? 1.0f : picture.image_reps().front().scale();
  const gfx::Vector2d offset = gfx::ToRoundedVector2d(gfx::ScaleVector2d(gfx::Vector2dF(grip), scale));
#else
  const gfx::Vector2d offset = grip;
#endif
  auto data = std::make_unique<ui::OSExchangeData>();
  data->SetFilename(file);
  data->provider().SetDragImage(picture, offset);

  ui::mojom::DragOperation operation = ui::mojom::DragOperation::kNone;
  {
    // Pages and the interface go on working while the system's drag loop
    // runs, so a page can take the file.
    base::CurrentThread::ScopedAllowApplicationTasksInNativeNestedLoop allow;
    operation = client->StartDragAndDrop(std::move(data), root, source, pointer, ui::DragDropTypes::DRAG_COPY,
                                         ui::mojom::DragEventSource::kMouse);
  }
  return FileDrop{operation != ui::mojom::DragOperation::kNone, display::Screen::Get()->GetCursorScreenPoint()};
}

}  // namespace crest
