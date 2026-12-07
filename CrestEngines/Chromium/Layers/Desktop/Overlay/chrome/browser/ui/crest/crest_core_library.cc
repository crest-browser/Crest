#include "chrome/browser/ui/crest/crest_core_library.h"

#include <memory>

#include "base/logging.h"

namespace crest {

namespace {

template <typename Function>
bool Resolve(base::NativeLibrary library, const char* name, Function* function) {
  *function = reinterpret_cast<Function>(base::GetFunctionPointerFromNativeLibrary(library, name));
  if (!*function) LOG(ERROR) << "The native core exports no " << name;
  return *function != nullptr;
}

}  // namespace

// static
std::unique_ptr<CoreLibrary> CoreLibrary::Load(const base::FilePath& path) {
  base::NativeLibraryLoadError error;
  base::NativeLibrary library = base::LoadNativeLibrary(path, &error);
  if (!library) {
    LOG(ERROR) << "Cannot load the native core at " << path << ": " << error.ToString();
    return nullptr;
  }
  std::unique_ptr<CoreLibrary> core(new CoreLibrary());
  core->library_ = library;
  const bool resolved = Resolve(library, "crest_core_abi_version", &core->abi_version_) &&
                        Resolve(library, "crest_app_create", &core->create_) &&
                        Resolve(library, "crest_app_dispatch", &core->dispatch_) &&
                        Resolve(library, "crest_app_query", &core->query_) &&
                        Resolve(library, "crest_app_drain", &core->drain_) &&
                        Resolve(library, "crest_app_end_turn", &core->end_turn_) &&
                        Resolve(library, "crest_app_set_wake", &core->set_wake_) &&
                        Resolve(library, "crest_buffer_free", &core->buffer_free_) &&
                        Resolve(library, "crest_engine_register", &core->engine_register_);
  if (!resolved) return nullptr;
  core->restore_ = reinterpret_cast<decltype(core->restore_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_app_restore"));
  core->destroy_ = reinterpret_cast<decltype(core->destroy_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_app_destroy"));
  core->frame_removed_ = reinterpret_cast<decltype(core->frame_removed_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_desktop_frame_removed"));
  core->saved_windows_for_launch_ = reinterpret_cast<decltype(core->saved_windows_for_launch_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_desktop_saved_windows_for_launch_v1"));
  core->download_file_ = reinterpret_cast<decltype(core->download_file_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_desktop_download_file_v1"));
  core->handoff_page_ = reinterpret_cast<decltype(core->handoff_page_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_desktop_handoff_page_v1"));
  core->bridge_source_ = reinterpret_cast<decltype(core->bridge_source_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_bridge_source_v1"));
  core->login_unlock_name_ = reinterpret_cast<decltype(core->login_unlock_name_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_unlock_name_v1"));
  core->login_unlock_attest_ = reinterpret_cast<decltype(core->login_unlock_attest_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_unlock_attest_v1"));
  core->login_list_ = reinterpret_cast<decltype(core->login_list_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_list_v1"));
  core->login_generate_ = reinterpret_cast<decltype(core->login_generate_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_generate_v1"));
  core->login_read_ = reinterpret_cast<decltype(core->login_read_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_read_v2"));
  core->login_read_with_capabilities_ =
      reinterpret_cast<decltype(core->login_read_with_capabilities_)>(
          base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_read_v3"));
  core->login_save_ = reinterpret_cast<decltype(core->login_save_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_save_v2"));
  core->login_save_code_ = reinterpret_cast<decltype(core->login_save_code_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_save_v3"));
  core->login_read_code_ = reinterpret_cast<decltype(core->login_read_code_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_code_v1"));
  core->login_remove_ = reinterpret_cast<decltype(core->login_remove_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_remove_v1"));
  core->login_move_ = reinterpret_cast<decltype(core->login_move_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_move_v1"));
  core->login_file_space_ = reinterpret_cast<decltype(core->login_file_space_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_file_space_v1"));
  core->login_export_ = reinterpret_cast<decltype(core->login_export_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_export_v1"));
  core->login_import_preview_ = reinterpret_cast<decltype(core->login_import_preview_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_import_preview_v1"));
  core->login_import_commit_ = reinterpret_cast<decltype(core->login_import_commit_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_import_commit_v1"));
  core->login_import_cancel_ = reinterpret_cast<decltype(core->login_import_cancel_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_import_cancel_v1"));
  core->login_import_compare_ = reinterpret_cast<decltype(core->login_import_compare_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_import_compare_v1"));
  core->login_open_ = reinterpret_cast<decltype(core->login_open_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_open_v1"));
  core->login_open_with_cards_ = reinterpret_cast<decltype(core->login_open_with_cards_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_open_v3"));
  core->login_choose_with_cards_ = reinterpret_cast<decltype(core->login_choose_with_cards_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_choose_v6"));
  core->card_list_ = reinterpret_cast<decltype(core->card_list_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_cards_list_v1"));
  core->card_read_ = reinterpret_cast<decltype(core->card_read_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_card_read_v1"));
  core->card_details_ = reinterpret_cast<decltype(core->card_details_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_card_details_v1"));
  core->card_save_ = reinterpret_cast<decltype(core->card_save_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_card_save_v1"));
  core->card_delete_ = reinterpret_cast<decltype(core->card_delete_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_card_delete_v1"));
    core->http_auth_begin_ = reinterpret_cast<decltype(core->http_auth_begin_)>(
        base::GetFunctionPointerFromNativeLibrary(library, "crest_host_http_auth_begin_v1"));
    core->login_open_with_http_auth_ = reinterpret_cast<decltype(core->login_open_with_http_auth_)>(
        base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_open_v4"));
    core->http_auth_submit_ = reinterpret_cast<decltype(core->http_auth_submit_)>(
        base::GetFunctionPointerFromNativeLibrary(library, "crest_host_http_auth_submit_v1"));
    core->http_auth_finish_ = reinterpret_cast<decltype(core->http_auth_finish_)>(
        base::GetFunctionPointerFromNativeLibrary(library, "crest_host_http_auth_finish_v1"));
  core->login_open_with_addresses_ = reinterpret_cast<decltype(core->login_open_with_addresses_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_open_v2"));
  core->login_choose_with_addresses_ = reinterpret_cast<decltype(core->login_choose_with_addresses_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_choose_v5"));
  core->address_list_ = reinterpret_cast<decltype(core->address_list_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_addresses_list_v1"));
  core->address_save_ = reinterpret_cast<decltype(core->address_save_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_address_save_v1"));
  core->address_delete_ = reinterpret_cast<decltype(core->address_delete_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_address_delete_v1"));
  core->login_report_ = reinterpret_cast<decltype(core->login_report_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_report_v2"));
  core->login_choose_ = reinterpret_cast<decltype(core->login_choose_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_choose_v4"));
  core->login_choose_with_revision_ = reinterpret_cast<decltype(core->login_choose_with_revision_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_choose_v3"));
  if (core->login_open_ && !core->login_choose_) {
    if (core->login_choose_with_revision_) {
      LOG(WARNING) << "The native core lacks crest_host_login_choose_v4; using v3 password fills.";
    } else {
      LOG(ERROR) << "The native core lacks compatible login choice exports; the login vault is unavailable.";
    }
  }
  core->login_confirm_fill_ = reinterpret_cast<decltype(core->login_confirm_fill_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_confirm_fill_v1"));
  core->login_lifecycle_ = reinterpret_cast<decltype(core->login_lifecycle_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_login_lifecycle_v1"));
  core->enable_filter_downloads_ = reinterpret_cast<decltype(core->enable_filter_downloads_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_enable_filter_downloads_v1"));
  core->register_login_vault_ = reinterpret_cast<decltype(core->register_login_vault_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_register_login_vault_v1"));
  core->due_filter_downloads_ = reinterpret_cast<decltype(core->due_filter_downloads_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_due_filter_downloads_v1"));
  core->finish_filter_download_ = reinterpret_cast<decltype(core->finish_filter_download_)>(
      base::GetFunctionPointerFromNativeLibrary(library, "crest_host_finish_filter_download_v1"));
  if (core->abi_version_() != CREST_ABI_VERSION) {
    LOG(ERROR) << "The native core speaks ABI " << core->abi_version_() << ", not " << CREST_ABI_VERSION;
    return nullptr;
  }
  return core;
}

// The library stays loaded until the process exits: crest_core.h forbids
// unloading a Native AOT library.
CoreLibrary::~CoreLibrary() = default;

std::vector<uint8_t> CoreLibrary::Take(crest_buffer_t& buffer) {
  std::vector<uint8_t> bytes;
  if (buffer.bytes && buffer.length) bytes.assign(buffer.bytes, buffer.bytes + buffer.length);
  if (buffer.bytes) buffer_free_(&buffer);
  return bytes;
}

CoreReply CoreLibrary::Create(const std::vector<uint8_t>& fingerprint, const std::vector<uint8_t>& configuration,
                              uint64_t* app) {
  crest_buffer_t rejection{};
  CoreReply reply;
  reply.status = create_(fingerprint.data(), fingerprint.size(), configuration.data(), configuration.size(), app,
                         &rejection);
  reply.bytes = Take(rejection);
  return reply;
}

CoreReply CoreLibrary::Dispatch(uint64_t app, const std::vector<uint8_t>& intent) {
  crest_buffer_t output{};
  CoreReply reply;
  reply.status = dispatch_(app, intent.data(), intent.size(), &output);
  reply.bytes = Take(output);
  return reply;
}

CoreReply CoreLibrary::FrameRemoved(uint64_t app, const std::string& window) {
  if (!frame_removed_) return {CREST_INTERNAL_ERROR, {}};
  crest_buffer_t output{};
  CoreReply reply;
  reply.status = frame_removed_(app, window.c_str(), &output);
  reply.bytes = Take(output);
  return reply;
}

CoreReply CoreLibrary::HandoffPage(uint64_t app, const std::string& page, const std::string& source,
                                   const std::string& destination, bool commit) {
  if (!handoff_page_) return {CREST_INTERNAL_ERROR, {}};
  crest_buffer_t output{};
  const auto status = handoff_page_(app, page.c_str(), source.c_str(), destination.c_str(), commit, &output);
  return {status, Take(output)};
}

std::optional<std::vector<engine::Guid>> CoreLibrary::SavedWindowsForLaunch(uint64_t app) {
  if (!saved_windows_for_launch_) return std::nullopt;
  crest_buffer_t buffer{};
  const auto status = saved_windows_for_launch_(app, &buffer);
  const auto bytes = Take(buffer);
  if (status != CREST_OK) return std::nullopt;
  return engine::Decode<std::vector<engine::Guid>>(bytes.data(), bytes.size());
}

std::string CoreLibrary::DownloadFile(uint64_t app, const std::string& download) {
  if (!download_file_) return {};
  crest_buffer_t buffer{};
  const auto status = download_file_(app, download.c_str(), &buffer);
  const auto bytes = Take(buffer);
  if (status != CREST_OK) return {};
  return std::string(bytes.begin(), bytes.end());
}

CoreReply CoreLibrary::Query(uint64_t app, const std::vector<uint8_t>& query) {
  crest_buffer_t output{};
  CoreReply reply;
  reply.status = query_(app, query.data(), query.size(), &output);
  reply.bytes = Take(output);
  return reply;
}

bool CoreLibrary::EnableFilterDownloads(uint64_t app, bool protects_scriptlets) {
  return enable_filter_downloads_ && due_filter_downloads_ && finish_filter_download_ &&
         enable_filter_downloads_(app, protects_scriptlets) == CREST_OK;
}

bool CoreLibrary::RegisterLoginVault(uint64_t app, const base::FilePath& profile) {
  const std::string path = profile.AsUTF8Unsafe();
  return register_login_vault_ &&
         register_login_vault_(app, reinterpret_cast<const uint8_t*>(path.data()), path.size()) == CREST_OK;
}

CoreReply CoreLibrary::DueFilterDownloads(uint64_t app) {
  crest_buffer_t output{};
  const crest_status_t status = due_filter_downloads_(app, &output);
  return {status, Take(output)};
}

CoreReply CoreLibrary::FinishFilterDownload(uint64_t app, const engine::Bytes& result) {
  crest_buffer_t output{};
  const crest_status_t status = finish_filter_download_(app, result.data(), result.size(), &output);
  return {status, Take(output)};
}

std::string CoreLibrary::BridgeSource(std::string_view name) {
  if (!bridge_source_) {
    return {};
  }
  crest_buffer_t source{};
  const crest_status_t status = bridge_source_(
      reinterpret_cast<const uint8_t*>(name.data()), name.size(), &source);
  auto bytes = Take(source);
  return status == CREST_OK ? std::string(bytes.begin(), bytes.end())
                            : std::string();
}

uint64_t CoreLibrary::OpenLogin(uint64_t app,
                                const engine::Guid& window,
                                const base::FilePath& profile) {
  if (!login_open_ || !login_report_ || (!login_choose_ && !login_choose_with_revision_) ||
      !login_confirm_fill_ || !login_lifecycle_) {
    return 0;
  }
  const std::string path = profile.AsUTF8Unsafe();
  uint64_t login = 0;
  const auto open = HasHttpAuthentication() ? login_open_with_http_auth_
                                : HasCards() ? login_open_with_cards_
                              : HasAddresses() ? login_open_with_addresses_ : login_open_;
  return open(app, window.data(),
                     reinterpret_cast<const uint8_t*>(path.data()), path.size(),
                     &login) == CREST_OK
             ? login
             : 0;
}

CoreReply CoreLibrary::ReportLogin(uint64_t login,
                                   const engine::Bytes& context,
                                   std::string_view body) {
  crest_buffer_t output{};
  const crest_status_t status = login_report_(
      login, context.data(), context.size(),
      reinterpret_cast<const uint8_t*>(body.data()), body.size(), &output);
  return {status, Take(output)};
}

crest_status_t CoreLibrary::ChooseLogin(uint64_t login,
                                       const engine::Bytes& context,
                                       const engine::Guid& choice,
                                       void* sink_context,
                                       LoginFillSink sink,
                                       AddressFillSink address_sink,
                                       bool card_verified) {
  if (HasCards()) {
    return login_choose_with_cards_(login, context.data(), context.size(), choice.data(),
                                    sink_context, sink, address_sink, card_verified ? 1 : 0);
  }
  if (HasAddresses()) {
    return login_choose_with_addresses_(login, context.data(), context.size(),
                                        choice.data(), sink_context, sink, address_sink);
  }
  if (login_choose_) {
    return login_choose_(login, context.data(), context.size(), choice.data(), sink_context, sink);
  }
  if (!login_choose_with_revision_ || !sink) return CREST_INVALID_STATE;
  struct Delivery {
    void* target;
    LoginFillSink receive;
  } delivery{sink_context, sink};
  return login_choose_with_revision_(
      login, context.data(), context.size(), choice.data(), &delivery,
      [](void* data, const uint8_t* form, size_t form_size, int32_t reading,
         int32_t user_index, const uint8_t* user, size_t user_size,
         int32_t secret_index, const uint8_t* secret, size_t secret_size,
         const int32_t* fields, size_t field_count, const uint8_t* id,
         const uint8_t* owner, int64_t revision) -> crest_status_t {
        auto& sink = *static_cast<Delivery*>(data);
        return sink.receive(sink.target, form, form_size, reading, user_index, user, user_size,
                            secret_index, secret, secret_size, fields, field_count, id, owner,
                            revision, /*fills_code=*/0);
      });
}

bool CoreLibrary::HasHttpAuthentication() const {
  return HasCards() && login_open_with_http_auth_ && http_auth_begin_ &&
      http_auth_submit_ && http_auth_finish_;
}

std::optional<std::string> CoreLibrary::BeginHttpAuthentication(
    uint64_t login, const engine::Bytes& challenge, void* target, HttpAuthSink receive) {
  crest_buffer_t saving_space{};
  const auto status = http_auth_begin_(login, challenge.data(), challenge.size(), &saving_space, target, receive);
  auto name = Take(saving_space);
  if (status != CREST_OK || name.empty()) return std::nullopt;
  return std::string(name.begin(), name.end());
}

void CoreLibrary::SubmitHttpAuthentication(uint64_t login, const engine::Guid& page,
                                           std::string_view username, std::string_view password) {
  http_auth_submit_(login, page.data(), reinterpret_cast<const uint8_t*>(username.data()),
                    username.size(), reinterpret_cast<const uint8_t*>(password.data()), password.size());
}

void CoreLibrary::FinishHttpAuthentication(uint64_t login, const engine::Guid& page, bool succeeded) {
  http_auth_finish_(login, page.data(), succeeded ? 1 : 0);
}

bool CoreLibrary::HasCards() const {
  return HasAddresses() && login_open_with_cards_ && login_choose_with_cards_ &&
         card_list_ && card_read_ && card_details_ && card_save_ && card_delete_;
}

crest_status_t CoreLibrary::ListCards(uint64_t login, std::string_view search,
                                      void* target, GeneratedPasswordSink receive) {
  return card_list_(login, reinterpret_cast<const uint8_t*>(search.data()), search.size(), target, receive);
}

crest_status_t CoreLibrary::ReadCard(uint64_t login, const engine::Guid& id, int64_t revision,
                                     void* target, GeneratedPasswordSink receive) {
  return card_read_(login, id.data(), revision, target, receive);
}

crest_status_t CoreLibrary::CardDetails(uint64_t login, std::string_view number,
                                        void* target, GeneratedPasswordSink receive) {
  return card_details_(login, reinterpret_cast<const uint8_t*>(number.data()), number.size(), target, receive);
}

crest_status_t CoreLibrary::SaveCard(uint64_t login, int64_t revision, std::string_view record) {
  return card_save_(login, revision, reinterpret_cast<const uint8_t*>(record.data()), record.size());
}

crest_status_t CoreLibrary::DeleteCard(uint64_t login, const engine::Guid& id, int64_t revision) {
  return card_delete_(login, id.data(), revision);
}

bool CoreLibrary::HasAddresses() const {
  return login_open_with_addresses_ && login_choose_with_addresses_ &&
         address_list_ && address_save_ && address_delete_;
}

crest_status_t CoreLibrary::ListAddresses(uint64_t login, std::string_view search,
                                         void* target, GeneratedPasswordSink receive) {
  return address_list_(login, reinterpret_cast<const uint8_t*>(search.data()), search.size(), target, receive);
}

crest_status_t CoreLibrary::SaveAddress(uint64_t login, int64_t revision, std::string_view record) {
  return address_save_(login, revision, reinterpret_cast<const uint8_t*>(record.data()), record.size());
}

crest_status_t CoreLibrary::DeleteAddress(uint64_t login, const engine::Guid& id, int64_t revision) {
  return address_delete_(login, id.data(), revision);
}

void CoreLibrary::ConfirmLoginFill(uint64_t login,
                                   const engine::Bytes& context,
                                   const LoginFillRevision& version) {
  login_confirm_fill_(login, context.data(), context.size(), version.id.data(),
                      version.owner.data(), version.revision);
}

bool CoreLibrary::HasLoginManagement() const {
  return login_list_ && login_read_ && login_save_ && login_remove_ && login_move_;
}

std::optional<std::string> CoreLibrary::LoginUnlockName(uint64_t login,
                                                       const engine::Guid& space,
                                                       const engine::Guid& request) {
  if (!login_unlock_name_) return std::nullopt;
  crest_buffer_t reply{};
  auto status = login_unlock_name_(login, space.data(), request.data(), &reply);
  auto name = Take(reply);
  if (status != CREST_OK) return std::nullopt;
  return std::string(name.begin(), name.end());
}

bool CoreLibrary::AttestLoginUnlock(uint64_t login, const engine::Guid& space,
                                    const engine::Guid& request) {
  return login_unlock_attest_ && login_unlock_attest_(login, space.data(), request.data()) == CREST_OK;
}

CoreReply CoreLibrary::ListLogins(uint64_t login, const engine::Guid& space,
                                 std::string_view filter) {
  crest_buffer_t reply{};
  auto status = login_list_(login, space.data(),
                           reinterpret_cast<const uint8_t*>(filter.data()),
                           filter.size(), &reply);
  return {status, Take(reply)};
}

crest_status_t CoreLibrary::GeneratePassword(uint64_t login, void* target, GeneratedPasswordSink sink) {
  return login_generate_ ? login_generate_(login, target, sink) : CREST_INVALID_STATE;
}

crest_status_t CoreLibrary::ReadLogin(uint64_t login, std::string_view selection,
                                     void* target, LoginRecordSink sink) {
  const auto* request = reinterpret_cast<const uint8_t*>(selection.data());
  if (login_read_with_capabilities_)
    return login_read_with_capabilities_(login, request, selection.size(), target, sink);
  if (!login_read_ || !sink) return CREST_INVALID_STATE;
  struct Delivery {
    void* target;
    LoginRecordSink receive;
  } delivery{target, sink};
  return login_read_(
      login, request, selection.size(), &delivery,
      [](void* data, const uint8_t* site, size_t site_size, const uint8_t* user, size_t user_size,
         const uint8_t* password, size_t password_size, const uint8_t* notes, size_t notes_size,
         const uint8_t* sites, size_t sites_size) -> crest_status_t {
        auto& sink = *static_cast<Delivery*>(data);
        return sink.receive(sink.target, site, site_size, user, user_size, password, password_size,
                            notes, notes_size, sites, sites_size, /*supports_codes=*/0);
      });
}

bool CoreLibrary::HasLoginCodes() const {
  return login_read_code_ && login_save_code_;
}

crest_status_t CoreLibrary::ReadLoginCode(uint64_t login, std::string_view selection,
                                         std::optional<std::string_view> preview,
                                         void* target, LoginCodeSink sink) {
  if (!HasLoginCodes()) return CREST_INVALID_STATE;
  return login_read_code_(login, reinterpret_cast<const uint8_t*>(selection.data()), selection.size(),
                          preview ? reinterpret_cast<const uint8_t*>(preview->data()) : nullptr,
                          preview ? preview->size() : 0, target, sink);
}

crest_status_t CoreLibrary::SaveLogin(uint64_t login, std::string_view selection,
                                     std::string_view site, std::string_view username,
                                     std::string_view password, std::string_view notes,
                                     std::string_view additional_sites,
                                     std::optional<std::string_view> code) {
  if (code) {
    if (!HasLoginCodes()) return CREST_INVALID_STATE;
    return login_save_code_(login, reinterpret_cast<const uint8_t*>(selection.data()),
                            selection.size(), reinterpret_cast<const uint8_t*>(site.data()),
                            site.size(), reinterpret_cast<const uint8_t*>(username.data()),
                            username.size(), reinterpret_cast<const uint8_t*>(password.data()),
                            password.size(), reinterpret_cast<const uint8_t*>(notes.data()), notes.size(),
                            reinterpret_cast<const uint8_t*>(additional_sites.data()), additional_sites.size(),
                            reinterpret_cast<const uint8_t*>(code->data()), code->size());
  }
  return login_save_(login, reinterpret_cast<const uint8_t*>(selection.data()),
                     selection.size(), reinterpret_cast<const uint8_t*>(site.data()),
                     site.size(), reinterpret_cast<const uint8_t*>(username.data()),
                     username.size(), reinterpret_cast<const uint8_t*>(password.data()),
                     password.size(), reinterpret_cast<const uint8_t*>(notes.data()), notes.size(),
                     reinterpret_cast<const uint8_t*>(additional_sites.data()), additional_sites.size());
}

crest_status_t CoreLibrary::RemoveLogins(uint64_t login, std::string_view selection) {
  return login_remove_(login, reinterpret_cast<const uint8_t*>(selection.data()),
                       selection.size());
}

crest_status_t CoreLibrary::MoveLogins(uint64_t login, std::string_view selection) {
  return login_move_(login, reinterpret_cast<const uint8_t*>(selection.data()),
                     selection.size());
}

void CoreLibrary::UpdateLogin(uint64_t login, LoginLifecycle change) {
  login_lifecycle_(login, static_cast<int32_t>(change));
}

bool CoreLibrary::HasLoginFiles() const {
  return login_file_space_ && login_export_ && login_import_preview_ &&
         login_import_commit_ && login_import_cancel_;
}

CoreReply CoreLibrary::LoginFileSpace(uint64_t login, const engine::Guid& space, bool importing) {
  crest_buffer_t buffer{};
  const auto status = login_file_space_(login, space.data(), importing, &buffer);
  return {status, Take(buffer)};
}

crest_status_t CoreLibrary::ExportLogins(uint64_t login, const engine::Guid& space,
                                         const engine::Guid& profile,
                                         std::string_view selection, void* target, GeneratedPasswordSink sink) {
  return login_export_(login, space.data(), profile.data(), reinterpret_cast<const uint8_t*>(selection.data()),
                       selection.size(), target, sink);
}

CoreReply CoreLibrary::PreviewLoginImport(uint64_t login, const engine::Guid& space,
                                          const engine::Guid& profile, std::string_view contents) {
  crest_buffer_t buffer{};
  const auto status = login_import_preview_(login, space.data(), profile.data(),
      reinterpret_cast<const uint8_t*>(contents.data()), contents.size(), &buffer);
  return {status, Take(buffer)};
}

crest_status_t CoreLibrary::CompareLoginImport(uint64_t login, const engine::Guid& review,
                                               int account_row, void* target, ImportPasswordSink sink) {
  return login_import_compare_ ? login_import_compare_(login, review.data(), account_row, target, sink)
                               : CREST_INVALID_STATE;
}

CoreReply CoreLibrary::CommitLoginImport(uint64_t login, const engine::Guid& review, std::string_view rows) {
  crest_buffer_t buffer{};
  const auto status = login_import_commit_(login, review.data(), reinterpret_cast<const uint8_t*>(rows.data()),
                                           rows.size(), &buffer);
  return {status, Take(buffer)};
}

void CoreLibrary::CancelLoginImport(uint64_t login) {
  login_import_cancel_(login);
}

CoreReply CoreLibrary::Drain(uint64_t app) {
  crest_buffer_t output{};
  CoreReply reply;
  reply.status = drain_(app, &output);
  reply.bytes = Take(output);
  return reply;
}

crest_status_t CoreLibrary::EndTurn(uint64_t app) {
  return end_turn_(app);
}

crest_status_t CoreLibrary::SetWake(uint64_t app, crest_wake_t wake, void* context) {
  return set_wake_(app, wake, context);
}

CoreReply CoreLibrary::RegisterEngine(uint64_t app, const std::vector<uint8_t>& fingerprint,
                                      const std::vector<uint8_t>& registration,
                                      const crest_engine_binding_t& binding, uint64_t* engine) {
  crest_buffer_t rejection{};
  CoreReply reply;
  reply.status = engine_register_(app, fingerprint.data(), fingerprint.size(), registration.data(),
                                  registration.size(), &binding, engine, &rejection);
  reply.bytes = Take(rejection);
  return reply;
}

CoreReply CoreLibrary::Restore(const std::vector<uint8_t>& fingerprint, const std::vector<uint8_t>& configuration) {
  if (!restore_) return {CREST_INTERNAL_ERROR, {}};
  crest_buffer_t rejection{};
  CoreReply reply;
  reply.status = restore_(fingerprint.data(), fingerprint.size(), configuration.data(), configuration.size(), &rejection);
  reply.bytes = Take(rejection);
  return reply;
}

crest_status_t CoreLibrary::Destroy(uint64_t app) {
  return destroy_ ? destroy_(app) : CREST_INTERNAL_ERROR;
}

}  // namespace crest
