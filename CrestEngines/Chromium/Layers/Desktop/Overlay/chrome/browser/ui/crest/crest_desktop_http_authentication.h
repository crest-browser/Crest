#ifndef CHROME_BROWSER_UI_CREST_CREST_DESKTOP_HTTP_AUTHENTICATION_H_
#define CHROME_BROWSER_UI_CREST_CREST_DESKTOP_HTTP_AUTHENTICATION_H_

#include <memory>

#include "content/public/browser/login_delegate.h"

class GURL;

namespace content {
struct GlobalRequestID;
class WebContents;
}

namespace crest {

std::unique_ptr<content::LoginDelegate> PresentDesktopHttpAuthentication(
    content::WebContents& contents, const net::AuthChallengeInfo& question,
    const content::GlobalRequestID& request, const GURL& url, bool first_attempt,
    content::LoginDelegate::QuerySecureTransport* query,
    content::LoginDelegate::SubmitWithProof* submit,
    content::LoginDelegate::LoginAuthRequiredCallback reply);

}  // namespace crest

#endif  // CHROME_BROWSER_UI_CREST_CREST_DESKTOP_HTTP_AUTHENTICATION_H_
