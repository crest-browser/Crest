#ifndef CHROME_BROWSER_UI_CREST_CREST_PROFILE_ROOT_H_
#define CHROME_BROWSER_UI_CREST_CREST_PROFILE_ROOT_H_

#include "base/files/file_path.h"

namespace crest {

// The effective Windows root, provided it satisfies the launch's request.
base::FilePath WindowsProfileRoot();

}  // namespace crest

#endif  // CHROME_BROWSER_UI_CREST_CREST_PROFILE_ROOT_H_
