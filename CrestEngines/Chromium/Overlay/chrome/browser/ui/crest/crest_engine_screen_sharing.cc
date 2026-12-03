#include "chrome/browser/ui/crest/crest_engine_screen_sharing.h"

#include "build/build_config.h"

#if BUILDFLAG(IS_MAC)
#include <CoreGraphics/CoreGraphics.h>
#endif

#include <algorithm>
#include <map>
#include <set>
#include <utility>

#include "base/feature_list.h"
#include "base/functional/bind.h"
#include "base/no_destructor.h"
#include "base/strings/utf_string_conversions.h"
#include "base/task/bind_post_task.h"
#include "base/task/sequenced_task_runner.h"
#include "base/types/expected.h"
#include "base/uuid.h"
#include "chrome/browser/infobars/confirm_infobar_creation_allowlist.h"
#include "chrome/browser/infobars/confirm_infobar_creator.h"
#include "chrome/browser/picture_in_picture/picture_in_picture_window_manager.h"
#include "chrome/browser/ui/crest/crest_chrome_hooks.h"
#include "chrome/browser/ui/crest/crest_engine_binding.h"
#include "chrome/browser/ui/crest/crest_engine_page.h"
#include "chrome/browser/ui/crest/crest_engine_prompts.h"
#include "chrome/grit/generated_resources.h"
#include "components/infobars/content/content_infobar_manager.h"
#include "components/infobars/core/confirm_infobar_delegate.h"
#include "components/infobars/core/infobar.h"
#include "components/url_formatter/elide_url.h"
#include "content/public/browser/browser_task_traits.h"
#include "content/public/browser/browser_thread.h"
#include "content/public/browser/desktop_capture.h"
#include "content/public/browser/media_stream_request.h"
#include "content/public/browser/render_frame_host.h"
#include "content/browser/renderer_host/render_frame_host_impl.h"
#include "content/public/browser/render_process_host.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_contents_media_capture_id.h"
#include "media/base/media_switches.h"
#include "third_party/blink/public/mojom/mediastream/media_stream.mojom.h"
#include "third_party/webrtc/modules/desktop_capture/desktop_capture_types.h"
#include "ui/base/l10n/l10n_util.h"
#include "url/origin.h"

namespace crest {

namespace {

using blink::mojom::MediaStreamRequestResult;
using content::DesktopMediaID;

// A refusal the page hears as NotAllowedError.
DesktopMediaPicker::DoneCallbackArgumentType Refusal(MediaStreamRequestResult result) {
  return base::unexpected(result);
}

// Closes the system picker's session `session` when no capture holds it.
void CloseSession(DesktopMediaID::Id session) {
  content::GetIOThreadTaskRunner({})->PostTask(
      FROM_HERE, base::BindOnce(&content::desktop_capture::CloseNativeScreenCapturePicker,
                                DesktopMediaID(DesktopMediaID::TYPE_NONE, session)));
}

// The pickers whose offer of tabs waits for the person, by offer.
std::map<engine::Guid, ScreenSharingPicker*>& Offers() {
  static base::NoDestructor<std::map<engine::Guid, ScreenSharingPicker*>> offers;
  return *offers;
}

// An origin as the person reads it, as Chrome's sharing bar names it.
std::u16string SiteName(const url::Origin& origin) {
  return url_formatter::FormatOriginForSecurityDisplay(origin, url_formatter::SchemeDisplay::OMIT_HTTP_AND_HTTPS);
}

// The tab `media_id` names, while it exists.
content::WebContents* SharedTab(const DesktopMediaID& media_id) {
  if (media_id.type != DesktopMediaID::TYPE_WEB_CONTENTS) {
    return nullptr;
  }
  content::RenderFrameHost* frame = content::RenderFrameHost::FromID(
      media_id.web_contents_id.render_process_id, media_id.web_contents_id.main_render_frame_id);
  return frame ? content::WebContents::FromRenderFrameHost(frame) : nullptr;
}

// The tab whose page Crest shows for `contents`: `contents` itself, or, for
// the window a page's document floats in Picture in Picture, the page that
// opened it, which answers for that window.
content::WebContents* ShownContents(content::WebContents* contents) {
  if (!contents || EngineBinding::Get().PageFor(contents)) {
    return contents;
  }
  PictureInPictureWindowManager* manager = PictureInPictureWindowManager::GetInstance();
  return manager->GetChildWebContents() == contents ? manager->GetWebContents() : contents;
}

// The site a capture request came from, as the core reads it, or nothing for
// an origin that names no site.
std::optional<engine::SiteOrigin> RequestingSiteOrigin(const url::Origin& origin) {
  if (origin.opaque() || origin.host().empty()) {
    return std::nullopt;
  }
  return engine::SiteOrigin{.scheme = origin.scheme(),
                            .host = origin.host(),
                            .port = origin.port()};
}

// A tab named as its sidebar row names it: its title, or its site when it
// has none.
std::u16string TabName(content::WebContents* tab) {
  const std::u16string title = tab->GetTitle();
  return title.empty() ? SiteName(tab->GetPrimaryMainFrame()->GetLastCommittedOrigin()) : title;
}

}  // namespace

namespace {

class TabSharingCaptureRegistry {
 public:
  struct Capture {
    engine::Guid id = RandomGuid();
    engine::Guid capturer_page_id = {};
    base::WeakPtr<content::WebContents> capturer;
    base::WeakPtr<content::WebContents> source;
    std::optional<engine::Guid> source_page_id;
    base::WeakPtr<content::WebContents> pending_destination;
    std::optional<engine::TabSharingAttempt> pending;
    content::GlobalRenderFrameHostId requesting_frame_id;
    std::string requesting_document_id;
    std::string capturer_document_id;
    std::optional<engine::SiteOrigin> requesting_origin;
    // The same origin as the capture policy reads it, which compares a URL.
    GURL requesting_origin_url;
    content::MediaStreamUI::SourceCallback source_callback;
    uint64_t attachment_generation = 0;
    bool can_switch_source = false;
    // What a source change must preserve and the core never sees: whether the
    // confirmed source shares its audio, and whether the page used the
    // captured surface control. Chromium replaces the indicator that reports
    // them, so the registry keeps them while the capture lasts.
    bool audio_share = false;
    bool captured_surface_control_active = false;
  };

  uint64_t Attach(const std::string& label,
                  content::WebContents* capturer,
                  content::WebContents* source,
                  int requesting_process_id,
                  int requesting_frame_id,
                  const std::string& requesting_document_id,
                  const url::Origin& requesting_origin,
                  bool audio_share,
                  bool captured_surface_control_active,
                  const content::MediaStreamUI::SourceCallback& source_callback) {
    DCHECK_CURRENTLY_ON(content::BrowserThread::UI);
    if (label.empty() || !capturer || !source || requesting_document_id.empty()) {
      return 0;
    }

    const content::GlobalRenderFrameHostId frame_id(requesting_process_id,
                                                     requesting_frame_id);
    content::RenderFrameHostImpl* requester =
        content::RenderFrameHostImpl::FromID(frame_id);
    content::RenderFrameHostImpl* main_frame =
        capturer->GetPrimaryMainFrame()
            ? content::RenderFrameHostImpl::FromID(
                  capturer->GetPrimaryMainFrame()->GetGlobalId())
            : nullptr;
    EnginePage* capturer_page = EngineBinding::Get().PageFor(capturer);
    if (!requester || !main_frame || !capturer_page ||
        requester->GetDocumentToken().ToString() != requesting_document_id ||
        content::WebContents::FromRenderFrameHost(requester) != capturer) {
      return 0;
    }

    auto [it, inserted] = captures_.try_emplace(label);
    Capture& capture = it->second;
    const std::string current_capturer_document =
        main_frame->GetDocumentToken().ToString();
    if (inserted) {
      capture.capturer_page_id = capturer_page->id();
      capture.capturer = capturer->GetWeakPtr();
      capture.requesting_frame_id = frame_id;
      capture.requesting_document_id = requesting_document_id;
      capture.capturer_document_id = current_capturer_document;
      capture.requesting_origin = RequestingSiteOrigin(requesting_origin);
      capture.requesting_origin_url = requesting_origin.GetURL();
    } else if (capture.capturer.get() != capturer ||
               capture.capturer_page_id != capturer_page->id() ||
               capture.requesting_document_id != requesting_document_id ||
               capture.capturer_document_id != current_capturer_document) {
      return 0;
    }

    capture.source = source->GetWeakPtr();
    capture.source_page_id = PageIdFor(source);
    capture.pending_destination.reset();
    capture.pending.reset();
    capture.source_callback = source_callback;
    capture.can_switch_source = !source_callback.is_null();
    capture.audio_share = audio_share;
    capture.captured_surface_control_active =
        capture.captured_surface_control_active ||
        captured_surface_control_active;
    ++capture.attachment_generation;
    const uint64_t generation = capture.attachment_generation;
    Publish(capture.capturer_page_id);
    SyncParticipation();
    return generation;
  }

  void Detach(const std::string& label, uint64_t generation) {
    DCHECK_CURRENTLY_ON(content::BrowserThread::UI);
    auto it = captures_.find(label);
    if (it == captures_.end() ||
        generation != it->second.attachment_generation) {
      return;
    }
    it->second.source_callback.Reset();
    it->second.can_switch_source = false;
    Publish(it->second.capturer_page_id);
    SyncParticipation();
  }

  // The page used the captured surface control, which a source change keeps.
  void SurfaceControlUsed(const std::string& label) {
    DCHECK_CURRENTLY_ON(content::BrowserThread::UI);
    auto it = captures_.find(label);
    if (it != captures_.end()) {
      it->second.captured_surface_control_active = true;
    }
  }

  // Asks Chromium to capture `destination` in place of the source this
  // capture confirmed, keeping its audio and what its surface control did.
  // Chromium reports the change it starts, or the refusal it finds, as it
  // reports one the person asks for. A request the rules here refuse changes
  // nothing, so there is no pending state to take back, but it reports the
  // capture as it is: the core ends a request on the capture's next report.
  bool RequestSourceChange(const engine::Guid& session_id,
                           content::WebContents* destination) {
    DCHECK_CURRENTLY_ON(content::BrowserThread::UI);
    if (!destination || !destination->GetPrimaryMainFrame() ||
        !destination->GetPrimaryMainFrame()->IsRenderFrameLive()) {
      // No capture is matched here, so the binding reports the capturer page
      // the command names, which is all that is known to report.
      return false;
    }
    for (auto& entry : captures_) {
      Capture& capture = entry.second;
      if (capture.id != session_id) {
        continue;
      }
      // A request the engine cannot carry out still reports, because the core
      // waits for a report, not for this method's answer.
      if (!IsCurrent(capture) || capture.pending ||
          capture.source_callback.is_null() ||
          capture.source.get() == destination ||
          capture.capturer.get() == destination ||
          destination->GetBrowserContext() !=
              capture.capturer->GetBrowserContext()) {
        Decline(capture);
        return false;
      }
      // A policy that forbids sharing this tab applies again here, where the
      // person asks for it, not only where the picker offered it.
      if (capture.requesting_origin) {
        const AllowedScreenCaptureLevel level =
            capture_policy::GetAllowedCaptureLevel(capture.requesting_origin_url,
                                                   capture.capturer.get());
        if (level == AllowedScreenCaptureLevel::kDisallowed ||
            !capture_policy::GetIncludableWebContentsFilter(
                 capture.requesting_origin_url, level)
                 .Run(destination)) {
          Decline(capture);
          return false;
        }
      }
      content::RenderFrameHost* frame = destination->GetPrimaryMainFrame();
      DesktopMediaID media_id(
          DesktopMediaID::TYPE_WEB_CONTENTS, DesktopMediaID::kNullId,
          content::WebContentsMediaCaptureId(
              frame->GetProcess()->GetDeprecatedID(), frame->GetRoutingID()));
      media_id.audio_share = capture.audio_share;
      // Chromium keeps the callback through the change and lets this capture
      // go as it confirms the new source, so nothing here reads the entry
      // once it runs.
      const content::MediaStreamUI::SourceCallback source_callback =
          capture.source_callback;
      const bool captured_surface_control_active =
          capture.captured_surface_control_active;
      source_callback.Run(media_id, captured_surface_control_active);
      SyncParticipation();
      return true;
    }
    // No capture holds `session_id`, so the binding reports the capturer page
    // the command names, which is all that is known to report.
    return false;
  }

  void LifecycleChanged(
      const std::string& label,
      TabSharingLifecycleEvent event,
      const std::optional<std::string>& requested_media_id) {
    DCHECK_CURRENTLY_ON(content::BrowserThread::UI);
    auto it = captures_.find(label);
    if (it == captures_.end()) {
      return;
    }
    Capture& capture = it->second;
    switch (event) {
      case TabSharingLifecycleEvent::kSourceChangeStarted: {
        if (capture.pending) {
          return;
        }
        engine::TabSharingAttempt attempt{.id = RandomGuid()};
        if (requested_media_id) {
          content::WebContents* destination =
              SharedTab(DesktopMediaID::Parse(*requested_media_id));
          if (destination) {
            capture.pending_destination = destination->GetWeakPtr();
            attempt.destination_page_id = PageIdFor(destination);
          }
        }
        capture.pending = attempt;
        capture.can_switch_source = false;
        Publish(capture.capturer_page_id);
        SyncParticipation();
        return;
      }
      case TabSharingLifecycleEvent::kSourceChangeRejected:
        if (!capture.pending) {
          return;
        }
        capture.pending.reset();
        capture.pending_destination.reset();
        capture.can_switch_source = !capture.source_callback.is_null();
        Publish(capture.capturer_page_id);
        SyncParticipation();
        return;
      case TabSharingLifecycleEvent::kCaptureEnded: {
        const engine::Guid page_id = capture.capturer_page_id;
        captures_.erase(it);
        Publish(page_id);
        SyncParticipation();
        return;
      }
    }
  }

  void SurfaceStarted(const std::string& label, bool is_tab_capture) {
    DCHECK_CURRENTLY_ON(content::BrowserThread::UI);
    if (is_tab_capture) {
      return;
    }
    auto it = captures_.find(label);
    if (it == captures_.end()) {
      return;
    }
    const engine::Guid page_id = it->second.capturer_page_id;
    captures_.erase(it);
    Publish(page_id);
    SyncParticipation();
  }

  void PageStopped(const engine::Guid& page_id) {
    DCHECK_CURRENTLY_ON(content::BrowserThread::UI);
    std::set<engine::Guid> affected;
    for (auto it = captures_.begin(); it != captures_.end();) {
      Capture& capture = it->second;
      if (capture.capturer_page_id == page_id) {
        it = captures_.erase(it);
        continue;
      }
      bool changed = false;
      if (capture.source_page_id == page_id) {
        capture.source.reset();
        capture.source_page_id.reset();
        changed = true;
      }
      if (capture.pending && capture.pending->destination_page_id == page_id) {
        capture.pending_destination.reset();
        capture.pending->destination_page_id.reset();
        changed = true;
      }
      if (changed) {
        affected.insert(capture.capturer_page_id);
      }
      ++it;
    }
    for (const auto& affected_page : affected) {
      Publish(affected_page);
    }
    SyncParticipation();
  }

  void CapturerDocumentChanged(const engine::Guid& page_id) {
    DCHECK_CURRENTLY_ON(content::BrowserThread::UI);
    bool changed = false;
    for (auto it = captures_.begin(); it != captures_.end();) {
      if (it->second.capturer_page_id == page_id) {
        it = captures_.erase(it);
        changed = true;
      } else {
        ++it;
      }
    }
    if (changed) {
      Publish(page_id);
    }
    SyncParticipation();
  }

  void Clear() {
    DCHECK_CURRENTLY_ON(content::BrowserThread::UI);
    captures_.clear();
    sequences_.clear();
    participating_.clear();
  }

  // Reports what `page_id` captures now, unchanged, so a source change the
  // engine declines or never saw still ends in the core.
  void Report(const engine::Guid& page_id) {
    DCHECK_CURRENTLY_ON(content::BrowserThread::UI);
    Publish(page_id);
  }

 private:
  // Tells every page that took part, or takes part now, what its part is: it
  // captures a tab, another page shares it as one, or neither. The pages
  // draw their marks from this, so the captures here are the only writer.
  void SyncParticipation() {
    DCHECK_CURRENTLY_ON(content::BrowserThread::UI);
    if (EngineBinding::Get().disposing()) {
      return;
    }
    std::set<engine::Guid> captures;
    std::set<engine::Guid> shares;
    for (const auto& entry : captures_) {
      const Capture& capture = entry.second;
      captures.insert(capture.capturer_page_id);
      if (capture.source_page_id) {
        shares.insert(*capture.source_page_id);
      }
    }
    std::set<engine::Guid> pages = participating_;
    participating_.clear();
    pages.insert(captures.begin(), captures.end());
    pages.insert(shares.begin(), shares.end());
    for (const engine::Guid& page_id : pages) {
      EnginePage* page = EngineBinding::Get().Find(GuidText(page_id));
      if (!page || page->id() != page_id) {
        continue;
      }
      const bool captures_tab = captures.contains(page_id);
      const bool shared_as_tab = shares.contains(page_id);
      page->SetTabSharing(captures_tab, shared_as_tab);
      if (captures_tab || shared_as_tab) {
        participating_.insert(page_id);
      }
    }
  }

  std::optional<engine::Guid> PageIdFor(content::WebContents* contents) {
    EnginePage* page = EngineBinding::Get().PageFor(contents);
    return page ? std::optional<engine::Guid>(page->id()) : std::nullopt;
  }

  bool IsCurrent(const Capture& capture) {
    if (!capture.capturer) {
      return false;
    }
    EnginePage* page = EngineBinding::Get().PageFor(capture.capturer.get());
    content::RenderFrameHostImpl* requester =
        content::RenderFrameHostImpl::FromID(capture.requesting_frame_id);
    content::RenderFrameHostImpl* main_frame =
        capture.capturer->GetPrimaryMainFrame()
            ? content::RenderFrameHostImpl::FromID(
                  capture.capturer->GetPrimaryMainFrame()->GetGlobalId())
            : nullptr;
    return page && page->id() == capture.capturer_page_id && requester &&
           main_frame &&
           requester->GetDocumentToken().ToString() ==
               capture.requesting_document_id &&
           main_frame->GetDocumentToken().ToString() ==
               capture.capturer_document_id &&
           content::WebContents::FromRenderFrameHost(requester) ==
               capture.capturer.get();
  }

  // A request this registry declines changes nothing in the capture, but it
  // still reports the capturer's snapshot, since the core waits for a report.
  // The page is copied first: the report erases a capture that is no longer
  // current, the one this refusal may be about.
  void Decline(const Capture& capture) {
    const engine::Guid page_id = capture.capturer_page_id;
    Publish(page_id);
    SyncParticipation();
  }

  void Publish(const engine::Guid& page_id) {
    DCHECK_CURRENTLY_ON(content::BrowserThread::UI);
    EnginePage* page = EngineBinding::Get().Find(GuidText(page_id));
    if (!page || page->id() != page_id || EngineBinding::Get().disposing()) {
      return;
    }

    std::vector<engine::TabSharingSessionFact> facts;
    for (auto it = captures_.begin(); it != captures_.end();) {
      Capture& capture = it->second;
      if (capture.capturer_page_id != page_id) {
        ++it;
        continue;
      }
      if (!IsCurrent(capture)) {
        it = captures_.erase(it);
        continue;
      }
      if (capture.source) {
        capture.source_page_id = PageIdFor(capture.source.get());
      } else {
        capture.source_page_id.reset();
      }
      if (capture.pending) {
        capture.pending->destination_page_id =
            capture.pending_destination
                ? PageIdFor(capture.pending_destination.get())
                : std::nullopt;
      }
      facts.push_back(engine::TabSharingSessionFact{
          .id = capture.id,
          .capturing_page_id = capture.capturer_page_id,
          .source_page_id = capture.source_page_id,
          .can_switch_source = capture.can_switch_source && !capture.pending,
          .pending_switch = capture.pending,
          .requesting_origin = capture.requesting_origin,
          .requesting_document_id = capture.requesting_document_id,
      });
      ++it;
    }
    std::sort(facts.begin(), facts.end(),
              [](const auto& left, const auto& right) {
                return left.id < right.id;
              });
    EngineBinding::Get().Report(engine::TabSharingSessionsReported{
        .page_id = page_id,
        .sequence = ++sequences_[page_id],
        .sessions = std::move(facts),
    });
  }

  std::map<std::string, Capture> captures_;
  std::map<engine::Guid, int64_t> sequences_;
  // The pages the captures mark now, so one that stops taking part is told.
  std::set<engine::Guid> participating_;
};

TabSharingCaptureRegistry& CaptureRegistry() {
  static base::NoDestructor<TabSharingCaptureRegistry> registry;
  return *registry;
}

}  // namespace

ScreenSharingPicker::ScreenSharingPicker(const content::MediaStreamRequest& request)
    : origin_(request.security_origin),
      requester_(request.render_process_id, request.render_frame_id),
      excludes_own_tab_(request.exclude_self_browser_surface),
      shares_own_tab_(request.video_type == blink::mojom::MediaStreamType::DISPLAY_VIDEO_CAPTURE_THIS_TAB),
      excludes_screens_(request.exclude_monitor_type_surfaces),
      asks_audio_(request.audio_type == blink::mojom::MediaStreamType::DISPLAY_AUDIO_CAPTURE) {}

ScreenSharingPicker::~ScreenSharingPicker() {
  if (question_ && !EngineBinding::Get().disposing()) {
    EngineBinding::Get().Prompts().WithdrawShare(*question_);
  }
  WithdrawOffer();
  if (session_ && !chosen_) {
    CloseSession(*session_);
  }
}

void ScreenSharingPicker::Show(const Params& params,
                               std::vector<std::unique_ptr<DesktopMediaList>> source_lists,
                               DoneCallback done_callback) {
  DCHECK_CURRENTLY_ON(content::BrowserThread::UI);
  done_ = std::move(done_callback);
  // Only a page Crest shows has a Space whose choices answer it, and a page's
  // floating document asks as that page. The refusal is posted, since the
  // caller still holds this picker.
  content::WebContents* shown = ShownContents(params.web_contents);
  EnginePage* page = shown ? EngineBinding::Get().PageFor(shown) : nullptr;
  if (!page) {
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(
        FROM_HERE, base::BindOnce(&ScreenSharingPicker::Finish, weak_factory_.GetWeakPtr(),
                                  Refusal(MediaStreamRequestResult::PERMISSION_DENIED)));
    return;
  }
  page_ = page->id();
  if (content::WebContents* requesting = RequestingTab()) {
    capture_level_ = capture_policy::GetAllowedCaptureLevel(origin_, requesting);
  }
  Observe(params.web_contents);
  question_ = EngineBinding::Get().Prompts().AskToShareScreen(
      page->id(), origin_, shown->GetLastCommittedURL(),
      base::BindOnce(&ScreenSharingPicker::Answered, weak_factory_.GetWeakPtr()));
}

// The document that asked left its page before the person chose, as a
// navigation that keeps it in the back/forward cache does without ending the
// request. The question goes with the page, as Chrome's picker closes with
// it, so no answer reaches a document the person no longer sees: the core's
// question and the offer of tabs are taken back at once, and the refusal is
// posted, since a navigation is running.
void ScreenSharingPicker::RenderFrameHostStateChanged(content::RenderFrameHost* render_frame_host,
                                                      content::RenderFrameHost::LifecycleState old_state,
                                                      content::RenderFrameHost::LifecycleState new_state) {
  if (chosen_ || render_frame_host->GetGlobalId() != requester_ ||
      old_state != content::RenderFrameHost::LifecycleState::kActive ||
      new_state == content::RenderFrameHost::LifecycleState::kActive) {
    return;
  }
  Observe(nullptr);
  if (question_ && !EngineBinding::Get().disposing()) {
    EngineBinding::Get().Prompts().WithdrawShare(*question_);
  }
  question_.reset();
  WithdrawOffer();
  base::SequencedTaskRunner::GetCurrentDefault()->PostTask(
      FROM_HERE, base::BindOnce(&ScreenSharingPicker::Finish, weak_factory_.GetWeakPtr(),
                                Refusal(MediaStreamRequestResult::PERMISSION_DENIED)));
}

// The core answered: a Space that blocks the site refuses it, and otherwise
// the person chooses what to share.
void ScreenSharingPicker::Answered(bool proceeds) {
  question_.reset();
  if (!proceeds) {
    Finish(Refusal(MediaStreamRequestResult::PERMISSION_DENIED));
    return;
  }
  Offer();
}

// The platform asks the person first whether to share one of the tabs, which
// the engine captures itself, or a window or a display.
void ScreenSharingPicker::Offer() {
  const std::vector<content::WebContents*> tabs = ShareableTabs();
  if (tabs.empty() || !page_) {
    OpenSystemPicker();
    return;
  }
  engine::ShareSourcesOffered offered{.page_id = *page_,
                                      .share_id = RandomGuid(),
                                      .site = base::UTF16ToUTF8(SiteName(url::Origin::Create(origin_))),
                                      .audio = asks_audio_};
  for (content::WebContents* contents : tabs) {
    EnginePage* tab = EngineBinding::Get().PageFor(contents);
    const GURL& url = contents->GetLastCommittedURL();
    offered.tabs.push_back(engine::ShareableTab{
        .page_id = tab->id(),
        .title = base::UTF16ToUTF8(contents->GetTitle()),
        .url = url.is_valid() ? std::optional<std::string>(PresentedURL(url)) : std::nullopt,
        .icon = tab->icon()});
  }
  offer_ = offered.share_id;
  Offers()[*offer_] = this;
  EngineBinding::Get().Present(std::move(offered));
}

// The system's picker asks the person. It offers a window or a display, or
// only a window when the page left displays out or the capture policy allows
// no display; what it shows and the capture it grants are the system's own.
// A policy that allows tabs at most refuses the request instead. The refusal
// is posted, since the person's answer that led here may still be running.
void ScreenSharingPicker::OpenSystemPicker() {
  if (capture_level_ < AllowedScreenCaptureLevel::kWindow) {
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(
        FROM_HERE, base::BindOnce(&ScreenSharingPicker::Finish, weak_factory_.GetWeakPtr(),
                                  Refusal(MediaStreamRequestResult::CAPTURE_NOT_ALLOWED_BY_POLICY)));
    return;
  }
  const DesktopMediaID::Type type =
      excludes_screens_ || capture_level_ < AllowedScreenCaptureLevel::kDesktop ? DesktopMediaID::TYPE_WINDOW
                                                                                  : DesktopMediaID::TYPE_NONE;
  auto ui = content::GetUIThreadTaskRunner({});
  content::GetIOThreadTaskRunner({})->PostTask(
      FROM_HERE,
      base::BindOnce(
          &content::desktop_capture::OpenNativeScreenCapturePicker, type,
          base::BindPostTask(ui, base::BindOnce(&ScreenSharingPicker::Opened, weak_factory_.GetWeakPtr())),
          base::BindPostTask(ui, base::BindOnce(&ScreenSharingPicker::Chosen, weak_factory_.GetWeakPtr())),
          base::BindPostTask(ui, base::BindOnce(&ScreenSharingPicker::Finish, weak_factory_.GetWeakPtr(),
                                                Refusal(MediaStreamRequestResult::PERMISSION_DENIED_BY_USER))),
          base::BindPostTask(ui, base::BindOnce(&ScreenSharingPicker::Finish, weak_factory_.GetWeakPtr(),
                                                Refusal(MediaStreamRequestResult::PERMISSION_DENIED_BY_SYSTEM)))));
}

// The person answered the offer. A tab is captured by the engine, as Chrome
// captures one, with its sound when the page asked for audio and the person
// kept it. The result is posted: the platform's request is still running, and
// the request's handler may let this picker go.
bool ScreenSharingPicker::Choose(const engine::ChooseShareSource& choice) {
  DCHECK_CURRENTLY_ON(content::BrowserThread::UI);
  if (!offer_ || *offer_ != choice.share_id || !page_ || *page_ != choice.page_id) {
    return false;
  }
  Offers().erase(*offer_);
  offer_.reset();
  switch (choice.choice) {
    case engine::ShareSourceChoice::kCancel:
      base::SequencedTaskRunner::GetCurrentDefault()->PostTask(
          FROM_HERE, base::BindOnce(&ScreenSharingPicker::Finish, weak_factory_.GetWeakPtr(),
                                    Refusal(MediaStreamRequestResult::PERMISSION_DENIED_BY_USER)));
      return true;
    case engine::ShareSourceChoice::kWindowOrScreen:
      OpenSystemPicker();
      return true;
    case engine::ShareSourceChoice::kTab:
      break;
  }
  EnginePage* tab = choice.tab_page_id ? EngineBinding::Get().Find(GuidText(*choice.tab_page_id)) : nullptr;
  content::WebContents* contents = tab ? tab->web_contents() : nullptr;
  const std::vector<content::WebContents*> shareable = ShareableTabs();
  if (!contents || std::ranges::find(shareable, contents) == shareable.end()) {
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(
        FROM_HERE, base::BindOnce(&ScreenSharingPicker::Finish, weak_factory_.GetWeakPtr(),
                                  Refusal(MediaStreamRequestResult::INVALID_STATE)));
    return false;
  }
  content::RenderFrameHost* main = contents->GetPrimaryMainFrame();
  DesktopMediaID chosen(DesktopMediaID::TYPE_WEB_CONTENTS, DesktopMediaID::kNullId,
                        content::WebContentsMediaCaptureId(main->GetProcess()->GetDeprecatedID(), main->GetRoutingID()));
  chosen.audio_share = asks_audio_ && choice.audio;
  chosen_ = true;
  base::SequencedTaskRunner::GetCurrentDefault()->PostTask(
      FROM_HERE, base::BindOnce(&ScreenSharingPicker::Finish, weak_factory_.GetWeakPtr(), chosen));
  return true;
}

void ScreenSharingPicker::Opened(DesktopMediaID::Id session) {
  session_ = session;
}

// The person chose in the system's picker. A display carries its ID and a
// window none; either is the picker's session, which the engine captures
// with the system's own filter. Audio is not shared: the system's picker
// offers none.
void ScreenSharingPicker::Chosen(webrtc::DesktopCapturer::Source source) {
  chosen_ = true;
  DesktopMediaID chosen(
      source.display_id != webrtc::kInvalidDisplayId ? DesktopMediaID::TYPE_SCREEN : DesktopMediaID::TYPE_WINDOW,
      source.id);
  chosen.id_type = DesktopMediaID::IdType::kNativePickerSession;
  Finish(chosen);
}

void ScreenSharingPicker::Finish(DoneCallbackArgumentType result) {
  if (done_) {
    std::move(done_).Run(std::move(result));
  }
}

void ScreenSharingPicker::WithdrawOffer() {
  if (!offer_) {
    return;
  }
  Offers().erase(*offer_);
  if (page_) {
    EngineBinding::Get().Present(engine::ShareSourcesWithdrawn{.page_id = *page_, .share_id = *offer_});
  }
  offer_.reset();
}

// The live pages of the requesting tab's profile that the capture policy lets
// the page's origin share, as Chrome offers the tabs of the capturer's
// profile. The requesting tab is one of them unless the document asked to
// leave it out, and the only one when it asked to share its own tab.
std::vector<content::WebContents*> ScreenSharingPicker::ShareableTabs() const {
  std::vector<content::WebContents*> tabs;
  // A page's floating document asks as the page's own tab.
  content::WebContents* own = ShownContents(RequestingTab());
  if (!own) {
    return tabs;
  }
  const DesktopMediaList::WebContentsFilter includable =
      capture_policy::GetIncludableWebContentsFilter(origin_, capture_level_);
  for (EnginePage* page : EngineBinding::Get().LivePages()) {
    content::WebContents* contents = page->web_contents();
    if (page->phase() != EnginePage::Phase::kLive || contents->GetBrowserContext() != own->GetBrowserContext() ||
        (shares_own_tab_ ? contents != own : excludes_own_tab_ && contents == own) || contents->IsCrashed() ||
        !contents->GetPrimaryMainFrame()->IsRenderFrameLive() || !includable.Run(contents)) {
      continue;
    }
    tabs.push_back(contents);
  }
  return tabs;
}

content::WebContents* ScreenSharingPicker::RequestingTab() const {
  content::RenderFrameHost* requester = content::RenderFrameHost::FromID(requester_);
  return requester ? content::WebContents::FromRenderFrameHost(requester) : nullptr;
}

bool AnswerShareChoice(const engine::ChooseShareSource& choice) {
  auto found = Offers().find(choice.share_id);
  return found != Offers().end() && found->second->Choose(choice);
}

bool SharesScreenThroughSystem(const content::MediaStreamRequest& request) {
#if BUILDFLAG(IS_MAC)
  return IsEnabled() &&
         (request.video_type == blink::mojom::MediaStreamType::DISPLAY_VIDEO_CAPTURE ||
          request.video_type == blink::mojom::MediaStreamType::DISPLAY_VIDEO_CAPTURE_THIS_TAB) &&
         base::FeatureList::IsEnabled(media::kUseSCContentSharingPicker);
#else
  // Only macOS has a system picker for windows and displays; elsewhere
  // Chromium's own picker shows.
  return false;
#endif
}

std::unique_ptr<DesktopMediaPicker> CreateScreenSharingPicker(const content::MediaStreamRequest& request) {
  return std::make_unique<ScreenSharingPicker>(request);
}

// The bar a shared tab, or the page that captures it, carries. Its one button
// stops the sharing; the bar goes when the sharing ends, not before.
class TabSharingIndicator::SharingBar final : public ConfirmInfoBarDelegate {
 public:
  SharingBar(base::WeakPtr<TabSharingIndicator> indicator, std::u16string message)
      : indicator_(std::move(indicator)), message_(std::move(message)) {}
  SharingBar(const SharingBar&) = delete;
  SharingBar& operator=(const SharingBar&) = delete;
  ~SharingBar() override {
    if (indicator_) {
      indicator_->Removed(this);
    }
  }

  // ConfirmInfoBarDelegate:
  InfoBarIdentifier GetIdentifier() const override { return TAB_SHARING_INFOBAR_DELEGATE; }
  std::u16string GetMessageText() const override { return message_; }
  int GetButtons() const override { return BUTTON_OK; }
  std::u16string GetButtonLabel(InfoBarButton) const override {
    return l10n_util::GetStringUTF16(IDS_TAB_SHARING_INFOBAR_STOP_BUTTON);
  }
  bool Accept() override {
    if (indicator_) {
      indicator_->Stop();
    }
    return false;
  }
  bool IsCloseable() const override { return false; }
  bool ShouldExpire(const NavigationDetails& details) const override { return false; }
  bool EqualsDelegate(infobars::InfoBarDelegate* delegate) const override { return false; }

 private:
  const base::WeakPtr<TabSharingIndicator> indicator_;
  const std::u16string message_;
};

class TabSharingIndicator::CapturedSurfaceControlObserver final
    : public content::WebContentsObserver {
 public:
  CapturedSurfaceControlObserver(content::WebContents* capturer,
                                 base::OnceClosure callback)
      : callback_(std::move(callback)) {
    DCHECK_CURRENTLY_ON(content::BrowserThread::UI);
    Observe(capturer);
  }

  CapturedSurfaceControlObserver(const CapturedSurfaceControlObserver&) = delete;
  CapturedSurfaceControlObserver& operator=(const CapturedSurfaceControlObserver&) = delete;
  ~CapturedSurfaceControlObserver() override = default;

  void OnCapturedSurfaceControl() override {
    DCHECK_CURRENTLY_ON(content::BrowserThread::UI);
    Observe(nullptr);
    if (callback_) {
      std::move(callback_).Run();
    }
  }

 private:
  base::OnceClosure callback_;
};

TabSharingIndicator::TabSharingIndicator(content::WebContents* capturer,
                                         const content::DesktopMediaID& media_id,
                                         std::u16string application_title,
                                         bool captured_surface_control_active,
                                         int requesting_process_id,
                                         int requesting_frame_id,
                                         std::string requesting_document_id,
                                         url::Origin requesting_origin)
    : capturer_(capturer ? capturer->GetWeakPtr() : base::WeakPtr<content::WebContents>()),
      shared_(SharedTab(media_id) ? SharedTab(media_id)->GetWeakPtr() : base::WeakPtr<content::WebContents>()),
      application_title_(std::move(application_title)),
      requesting_process_id_(requesting_process_id),
      requesting_frame_id_(requesting_frame_id),
      requesting_document_id_(std::move(requesting_document_id)),
      requesting_origin_(std::move(requesting_origin)),
      captured_surface_control_active_(captured_surface_control_active) {
  if (capturer_ && !captured_surface_control_active_) {
    captured_surface_control_observer_ =
        std::make_unique<CapturedSurfaceControlObserver>(
            capturer_.get(),
            base::BindOnce(&TabSharingIndicator::CapturedSurfaceControlUsed,
                           weak_factory_.GetWeakPtr()));
  }
}

TabSharingIndicator::~TabSharingIndicator() {
  // Chromium replaces the indicator for a capture whose source changes, so
  // this one leaving does not end the capture: Detach takes back the source
  // callback and reports, while the registry keeps the entry for the
  // capture's own end event. A missing end event must not drop the state of a
  // capture that is still running.
  if (!request_label_.empty() && attachment_generation_ != 0) {
    CaptureRegistry().Detach(request_label_, attachment_generation_);
  }
  weak_factory_.InvalidateWeakPtrs();
  std::erase_if(Started(), [](const base::WeakPtr<TabSharingIndicator>& indicator) { return !indicator; });
  while (!bars_.empty()) {
    infobars::InfoBar* bar = bars_.back().bar;
    bars_.pop_back();
    bar->RemoveSelf();
  }
}

gfx::NativeViewId TabSharingIndicator::OnStarted(base::OnceClosure stop_callback,
                                                 content::MediaStreamUI::SourceCallback source_callback,
                                                 const std::vector<content::DesktopMediaID>& media_ids) {
  DCHECK_CURRENTLY_ON(content::BrowserThread::UI);
  stop_ = std::move(stop_callback);
  source_callback_ = std::move(source_callback);
  bool audio_share = false;
  if (media_ids.size() == 1 &&
      media_ids.front().type == DesktopMediaID::TYPE_WEB_CONTENTS) {
    content::WebContents* reported_source = SharedTab(media_ids.front());
    shared_ = reported_source ? reported_source->GetWeakPtr()
                              : base::WeakPtr<content::WebContents>();
    audio_share = media_ids.front().audio_share;
  } else {
    source_callback_.Reset();
  }
  if (started_ || !shared_) {
    return 0;
  }
  if (!request_label_.empty() && capturer_) {
    attachment_generation_ = CaptureRegistry().Attach(
        request_label_, capturer_.get(), shared_.get(),
        requesting_process_id_, requesting_frame_id_,
        requesting_document_id_, requesting_origin_, audio_share,
        captured_surface_control_active_, source_callback_);
  }
  started_ = true;
  Started().push_back(weak_factory_.GetWeakPtr());
  // The bars say where the tab goes, as Chrome's do: to the site the page
  // that captures it shows, which sends it on to the people it shares with.
  // The shared tab is named by its title, or its site when it has none.
  std::u16string site = application_title_;
  if (site.empty() && capturer_) {
    site = TabName(capturer_.get());
  }
  Add(shared_.get(), l10n_util::GetStringFUTF16(IDS_TAB_SHARING_INFOBAR_SHARING_CURRENT_TAB_LABEL, site));
  // A page's floating document captures for the page, whose tab shows the
  // bar and its stop control.
  content::WebContents* capturing = ShownContents(capturer_.get());
  if (capturing && capturing != shared_.get()) {
    const std::u16string shared_name = TabName(shared_.get());
    Add(capturing,
        shared_name.empty()
            ? l10n_util::GetStringFUTF16(IDS_TAB_SHARING_INFOBAR_SHARING_ANOTHER_UNTITLED_TAB_LABEL, site)
            : l10n_util::GetStringFUTF16(
                  IDS_TAB_SHARING_INFOBAR_SHARING_ANOTHER_TAB_LABEL,
                  shared_name, site));
  }
  return 0;
}

void TabSharingIndicator::OnCaptureStarted(const std::string& label) {
  DCHECK_CURRENTLY_ON(content::BrowserThread::UI);
  request_label_ = label;
}

void TabSharingIndicator::Add(content::WebContents* contents, std::u16string message) {
  auto* manager = infobars::ContentInfoBarManager::FromWebContents(contents);
  if (!manager) {
    return;
  }
  auto delegate = std::make_unique<SharingBar>(weak_factory_.GetWeakPtr(),
                                               std::move(message));
  const SharingBar* identity = delegate.get();
  if (infobars::InfoBar* bar = manager->AddInfoBar(CreateConfirmInfoBar(
          ConfirmInfoBarCreationAllowlist::GetPassKeyForMigration(), std::move(delegate)))) {
    bars_.push_back(Shown{.delegate = identity, .bar = bar});
  }
}

void TabSharingIndicator::CapturedSurfaceControlUsed() {
  DCHECK_CURRENTLY_ON(content::BrowserThread::UI);
  captured_surface_control_active_ = true;
  if (!request_label_.empty()) {
    CaptureRegistry().SurfaceControlUsed(request_label_);
  }
}

void TabSharingIndicator::Removed(const SharingBar* delegate) {
  std::erase_if(bars_, [delegate](const Shown& shown) { return shown.delegate == delegate; });
}

// The indicators whose sharing lasts now.
std::vector<base::WeakPtr<TabSharingIndicator>>& TabSharingIndicator::Started() {
  static base::NoDestructor<std::vector<base::WeakPtr<TabSharingIndicator>>> started;
  return *started;
}

bool StopTabSharing(content::WebContents* contents) {
  if (!contents) {
    return false;
  }
  // Stopping lets an indicator go, so the list is copied first.
  const std::vector<base::WeakPtr<TabSharingIndicator>> started = TabSharingIndicator::Started();
  bool stopped = false;
  for (const auto& indicator : started) {
    if (indicator && indicator->Involves(contents)) {
      indicator->Stop();
      stopped = true;
    }
  }
  return stopped;
}

// A capture from a page's floating document belongs to that page as well,
// as its sharing bar does, so the page can stop it.
bool TabSharingIndicator::Involves(content::WebContents* contents) const {
  return (shared_ && shared_.get() == contents) ||
         (capturer_ && (capturer_.get() == contents || ShownContents(capturer_.get()) == contents));
}

// Stopping ends the stream, and the stream's end lets this indicator go,
// which takes its bars down.
void TabSharingIndicator::Stop() {
  if (stop_) {
    std::move(stop_).Run();
  }
}

std::unique_ptr<MediaStreamUI> CreateTabSharingIndicator(content::WebContents* capturer,
                                                         const content::DesktopMediaID& media_id,
                                                         const std::u16string& application_title,
                                                         bool captured_surface_control_active,
                                                         int requesting_process_id,
                                                         int requesting_frame_id,
                                                         const std::string& requesting_document_id,
                                                         const url::Origin& requesting_origin) {
  return std::make_unique<TabSharingIndicator>(
      capturer, media_id, application_title, captured_surface_control_active,
      requesting_process_id, requesting_frame_id, requesting_document_id,
      requesting_origin);
}

void TabSharingCaptureLifecycleChanged(
    const std::string& label,
    TabSharingLifecycleEvent event,
    const std::optional<std::string>& requested_media_id) {
  CaptureRegistry().LifecycleChanged(label, event, requested_media_id);
}

void TabSharingCaptureSurfaceStarted(const std::string& label,
                                     bool is_tab_capture) {
  CaptureRegistry().SurfaceStarted(label, is_tab_capture);
}

void TabSharingCapturePageStopped(const engine::Guid& page_id) {
  CaptureRegistry().PageStopped(page_id);
}

void TabSharingCapturerDocumentChanged(const engine::Guid& page_id) {
  CaptureRegistry().CapturerDocumentChanged(page_id);
}

void ClearTabSharingCaptures() {
  CaptureRegistry().Clear();
}

bool RequestTabSharingSourceChange(const engine::Guid& session_id,
                                   content::WebContents* destination) {
  return CaptureRegistry().RequestSourceChange(session_id, destination);
}

void ReportTabSharingCaptures(const engine::Guid& page_id) {
  CaptureRegistry().Report(page_id);
}

// Screen Recording access, for capture that still needs it: a whole display or
// another app's window chosen some other way than through the system's picker,
// as an extension's `chrome.desktopCapture` can. macOS applies a grant only
// after Crest reopens, so the engine asks the system once per launch, which
// raises at most one system prompt, and after a refusal answers from memory
// without asking again. The person hears once where to allow it.
bool AllowsScreenCapture(content::WebContents* contents, const content::DesktopMediaID& source) {
  DCHECK_CURRENTLY_ON(content::BrowserThread::UI);
  const bool needs_access =
      source.id_type != DesktopMediaID::IdType::kNativePickerSession &&
      (source.type == DesktopMediaID::TYPE_SCREEN ||
       (source.type == DesktopMediaID::TYPE_WINDOW && source.window_id == DesktopMediaID::kNullId));
  if (!needs_access) {
    return true;
  }
#if !BUILDFLAG(IS_MAC)
  // Only macOS asks a person to allow an app to record the screen.
  return true;
#else
  static bool asked = false;
  static bool missing = false;
  if (missing) {
    return false;
  }
  if (CGPreflightScreenCaptureAccess()) {
    return true;
  }
  if (!asked) {
    asked = true;
    if (CGRequestScreenCaptureAccess()) {
      return true;
    }
  }
  missing = true;
  if (EnginePage* page = contents ? EngineBinding::Get().PageFor(ShownContents(contents)) : nullptr) {
    EngineBinding::Get().Present(engine::ScreenCaptureAccessMissing{.page_id = page->id()});
  }
  return false;
#endif
}

}  // namespace crest
