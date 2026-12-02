#ifndef CHROME_BROWSER_UI_CREST_CREST_DESKTOP_HTTP_AUTHENTICATION_H_
#define CHROME_BROWSER_UI_CREST_CREST_DESKTOP_HTTP_AUTHENTICATION_H_

#include "content/public/browser/login_delegate.h"

namespace content {
class NavigationHandle;
class WebContents;
}

namespace crest {

void RememberDesktopHttpAuthenticationTransport(content::NavigationHandle& navigation);
void HttpAuthenticationNavigationStarted(content::NavigationHandle& navigation, bool authenticated_reload);
void HttpAuthenticationNavigationFinished(content::NavigationHandle& navigation);
bool PresentDesktopHttpAuthentication(content::NavigationHandle& navigation,
                                      content::LoginDelegate::LoginAuthRequiredCallback* reply);
bool CanReloadDesktopHttpAuthentication(content::WebContents& contents);

}  // namespace crest

#endif  // CHROME_BROWSER_UI_CREST_CREST_DESKTOP_HTTP_AUTHENTICATION_H_
