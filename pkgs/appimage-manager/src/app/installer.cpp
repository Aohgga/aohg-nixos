#include "app/installer.h"

#include <gio/gio.h>
#include <glib.h>

#include <algorithm>
#include <array>
#include <cctype>
#include <cstdint>
#include <cstring>
#include <fstream>
#include <optional>
#include <string_view>
#include <system_error>
#include <vector>

namespace aim {
namespace {

std::string sanitizeName(std::string value) {
  for (auto& ch : value) {
    const auto byte = static_cast<unsigned char>(ch);
    if (std::isalnum(byte) || ch == '.' || ch == '_' || ch == '-') {
      continue;
    }
    ch = '-';
  }
  while (!value.empty() && value.front() == '-') {
    value.erase(value.begin());
  }
  while (!value.empty() && value.back() == '-') {
    value.pop_back();
  }
  if (value.empty()) {
    value = "appimage";
  }
  return value;
}

std::string displayName(std::string value) {
  for (auto& ch : value) {
    if (ch == '_') {
      ch = ' ';
    }
  }
  while (!value.empty() && value.front() == ' ') {
    value.erase(value.begin());
  }
  while (!value.empty() && value.back() == ' ') {
    value.pop_back();
  }
  return value.empty() ? "AppImage" : value;
}

// Desktop entry values are single lines; strip control characters that would split a field.
std::string cleanDesktopValue(std::string value) {
  for (auto& ch : value) {
    if (ch == '\n' || ch == '\r' || ch == '\t') {
      ch = ' ';
    }
  }
  while (!value.empty() && value.back() == ' ') {
    value.pop_back();
  }
  return value;
}

bool runProcess(const std::vector<std::string>& args) {
  std::vector<gchar*> argv;
  argv.reserve(args.size() + 1);
  for (const auto& arg : args) {
    argv.push_back(const_cast<gchar*>(arg.c_str()));
  }
  argv.push_back(nullptr);
  gchar* standard_output = nullptr;
  gchar* standard_error = nullptr;
  GError* error = nullptr;
  gint wait_status = 0;
  const gboolean spawned =
      g_spawn_sync(nullptr, argv.data(), nullptr, G_SPAWN_SEARCH_PATH, nullptr, nullptr, &standard_output,
                   &standard_error, &wait_status, &error);
  g_free(standard_output);
  g_free(standard_error);
  if (error != nullptr) {
    g_error_free(error);
    return false;
  }
  return spawned != FALSE && g_spawn_check_wait_status(wait_status, nullptr);
}

std::optional<std::filesystem::path> findExisting(const std::filesystem::path& dir, const std::string& filename) {
  std::error_code error;
  if (!std::filesystem::is_directory(dir, error)) {
    return std::nullopt;
  }
  for (const auto& entry : std::filesystem::directory_iterator(dir, error)) {
    if (error) {
      break;
    }
    const auto name = entry.path().filename().string();
    if (name.size() == filename.size() && g_ascii_strcasecmp(name.c_str(), filename.c_str()) == 0) {
      return entry.path();
    }
  }
  return std::nullopt;
}

std::string detectIconExtension(const std::filesystem::path& path) {
  std::ifstream file(path, std::ios::binary);
  if (!file) {
    return {};
  }
  std::array<unsigned char, 4> head{};
  file.read(reinterpret_cast<char*>(head.data()), head.size());
  const auto count = static_cast<std::size_t>(file.gcount());
  if (count >= 3 && head[0] == 0x89 && head[1] == 0x50 && head[2] == 0x4E) {
    return ".png";
  }
  if (count >= 4 && head[0] == 0x3C && (head[1] == 's' || head[1] == '?' || head[1] == '!')) {
    return ".svg";
  }
  return {};
}

std::optional<std::uint64_t> findSquashfsOffset(const std::filesystem::path& path) {
  std::ifstream file(path, std::ios::binary);
  if (!file) {
    return std::nullopt;
  }
  constexpr std::array<char, 4> magic{'h', 's', 'q', 's'};
  std::vector<char> buffer(1 << 20);
  std::uint64_t position = 0;
  while (file) {
    file.read(buffer.data(), static_cast<std::streamsize>(buffer.size()));
    const auto count = static_cast<std::size_t>(file.gcount());
    if (count < magic.size()) {
      break;
    }
    const std::string_view view(buffer.data(), count);
    for (std::size_t found = 0; (found = view.find(std::string_view(magic.data(), magic.size()), found)) !=
                                std::string_view::npos;
         ++found) {
      // A real superblock follows the magic with a valid block_size and squashfs 4.0 major/minor.
      const auto absolute = position + found;
      std::uint32_t block_size = 0;
      std::uint16_t major = 0;
      std::uint16_t minor = 0;
      if (found + 32 <= view.size()) {
        std::memcpy(&block_size, view.data() + found + 12, sizeof(block_size));
        std::memcpy(&major, view.data() + found + 28, sizeof(major));
        std::memcpy(&minor, view.data() + found + 30, sizeof(minor));
      } else {
        std::ifstream probe(path, std::ios::binary);
        probe.seekg(static_cast<std::streamoff>(absolute + 12));
        probe.read(reinterpret_cast<char*>(&block_size), sizeof(block_size));
        probe.seekg(static_cast<std::streamoff>(absolute + 28));
        probe.read(reinterpret_cast<char*>(&major), sizeof(major));
        probe.read(reinterpret_cast<char*>(&minor), sizeof(minor));
      }
      const bool known_block = block_size == 4096 || block_size == 8192 || block_size == 16384 ||
          block_size == 32768 || block_size == 65536 || block_size == 131072 || block_size == 262144;
      if (known_block && major == 4 && minor == 0) {
        return absolute;
      }
    }
    if (count < magic.size()) {
      break;
    }
    position += count - (magic.size() - 1);
    file.clear();
    file.seekg(static_cast<std::streamoff>(position));
  }
  return std::nullopt;
}

// Files the AppImage bundles describe it better than its file name does: the
// desktop entry carries the real display name and category, and the icon is what
// the launcher should show. Both are extracted with unsquashfs; a missing piece is
// fine and falls back to the generated values.
struct BundledEntry {
  std::string name;
  std::string comment;
  std::string categories;
  std::string keywords;
  std::string startup_wm_class;
  std::string version;
  std::filesystem::path icon;
  std::filesystem::path temp;
};

BundledEntry extractBundledEntry(const std::filesystem::path& appimage) {
  BundledEntry entry;
  const auto offset = findSquashfsOffset(appimage);
  if (!offset.has_value()) {
    return entry;
  }
  gchar* temp_dir = g_dir_make_tmp("appimage-manager-entry-XXXXXX", nullptr);
  if (temp_dir == nullptr) {
    return entry;
  }
  entry.temp = temp_dir;
  g_free(temp_dir);
  const std::string squashfs_offset = std::to_string(*offset);
  const auto unsquashfs = [&](std::initializer_list<std::string_view> paths) {
    std::vector<std::string> args = {"unsquashfs", "-no-progress", "-o", squashfs_offset, "-d", entry.temp.string(),
                                     appimage.string()};
    for (const auto path : paths) {
      args.emplace_back(path);
    }
    runProcess(args);
  };

  unsquashfs({"*.desktop"});
  std::error_code error;
  std::filesystem::path desktop_file;
  for (const auto& candidate : std::filesystem::directory_iterator(entry.temp, error)) {
    if (candidate.is_regular_file() && candidate.path().extension() == ".desktop") {
      desktop_file = candidate.path();
      break;
    }
  }
  std::string icon_name;
  if (!desktop_file.empty()) {
    GKeyFile* key_file = g_key_file_new();
    if (g_key_file_load_from_file(key_file, desktop_file.c_str(), G_KEY_FILE_NONE, nullptr)) {
      const auto read = [&](const char* key) -> std::string {
        gchar* value = g_key_file_get_string(key_file, "Desktop Entry", key, nullptr);
        std::string result = value != nullptr ? value : "";
        g_free(value);
        return cleanDesktopValue(result);
      };
      entry.name = read("Name");
      entry.comment = read("Comment");
      entry.categories = read("Categories");
      entry.keywords = read("Keywords");
      entry.startup_wm_class = read("StartupWMClass");
      entry.version = read("X-AppImage-Version");
      icon_name = read("Icon");
    }
    g_key_file_free(key_file);
  }

  // .DirIcon is the portable icon slot; fall back to the icon the desktop entry names.
  unsquashfs({".DirIcon"});
  std::filesystem::path icon_path = entry.temp / ".DirIcon";
  if (!std::filesystem::is_regular_file(icon_path, error)) {
    // .DirIcon is usually a chain of relative symlinks into the image; pull every target.
    std::string relative = ".DirIcon";
    for (int depth = 0; depth < 6; ++depth) {
      const auto local = entry.temp / relative;
      if (!std::filesystem::is_symlink(local, error)) {
        break;
      }
      const auto target = std::filesystem::read_symlink(local, error);
      if (error || target.empty()) {
        break;
      }
      std::string next = (std::filesystem::path(relative).parent_path() / target).lexically_normal().string();
      while (!next.empty() && next.front() == '/') {
        next.erase(next.begin());
      }
      relative = std::move(next);
      unsquashfs({relative});
    }
    icon_path = entry.temp / relative;
  }
  if (!std::filesystem::is_regular_file(icon_path, error) && !icon_name.empty()) {
    const std::string name = std::filesystem::path(icon_name).filename().string();
    unsquashfs(
        {"usr/share/icons/hicolor/256x256/apps/" + name + ".png",
         "usr/share/icons/hicolor/256x256/apps/" + name + ".svg",
         "usr/share/icons/hicolor/scalable/apps/" + name + ".svg",
         "usr/share/icons/hicolor/128x128/apps/" + name + ".png",
         "usr/share/icons/hicolor/apps/" + name + ".png"}
    );
    for (const auto& candidate :
         {entry.temp / "usr/share/icons/hicolor/256x256/apps" / (name + ".png"),
          entry.temp / "usr/share/icons/hicolor/256x256/apps" / (name + ".svg"),
          entry.temp / "usr/share/icons/hicolor/scalable/apps" / (name + ".svg"),
          entry.temp / "usr/share/icons/hicolor/128x128/apps" / (name + ".png"),
          entry.temp / "usr/share/icons/hicolor/apps" / (name + ".png")}) {
      if (std::filesystem::is_regular_file(candidate, error)) {
        icon_path = candidate;
        break;
      }
    }
  }
  if (std::filesystem::is_regular_file(icon_path, error) && !detectIconExtension(icon_path).empty()) {
    entry.icon = icon_path;
  }
  return entry;
}

void removeFileQuietly(const std::filesystem::path& path) {
  std::error_code error;
  std::filesystem::remove(path, error);
}

} // namespace

Installer::Installer()
    : m_appsDir(std::filesystem::path(g_get_home_dir()) / "Applications"),
      m_applicationsDir(std::filesystem::path(g_get_user_data_dir()) / "applications"),
      m_iconsDir(std::filesystem::path(g_get_user_cache_dir()) / "appimage-manager" / "icons"),
      m_themeIconsDir(std::filesystem::path(g_get_user_data_dir()) / "icons") {}

void Installer::setAppsDir(std::filesystem::path dir) {
  std::error_code error;
  if (dir.empty()) {
    return;
  }
  m_appsDir = std::move(dir);
  std::filesystem::create_directories(m_appsDir, error);
}

std::optional<AppImageInfo> Installer::inspect(const std::filesystem::path& appimage, std::string& error) {
  std::error_code fs_error;
  if (!std::filesystem::exists(appimage, fs_error)) {
    error = "文件不存在：" + appimage.string();
    return std::nullopt;
  }

  AppImageInfo info;
  info.path = std::filesystem::absolute(appimage, fs_error);
  if (fs_error) {
    info.path = appimage;
  }

  // Install as the app name without architecture/platform/version suffixes, e.g.
  // "ELYTerminal-0.2.8-linux-x86_64.AppImage" becomes "ELYTerminal.AppImage".
  std::string stem = appimage.stem().string();
  static constexpr std::string_view kSuffixes[] = {
      "-linux-x86_64", "-linux-amd64", "-linux-aarch64", "-linux-arm64", "-linux64",
      "-x86_64",       "-amd64",       "-aarch64",     "-arm64",       "-i686",
      "-i386",         "-linux",       "-musl",        "-glibc",       "-gnu",
  };
  bool changed = true;
  while (changed) {
    changed = false;
    for (const std::string_view suffix : kSuffixes) {
      if (stem.size() > suffix.size() && stem.ends_with(suffix)) {
        stem.resize(stem.size() - suffix.size());
        changed = true;
        break;
      }
    }
    if (changed) {
      continue;
    }
    if (const auto dash = stem.rfind('-'); dash != std::string::npos && dash + 1 < stem.size()) {
      const std::string tail = stem.substr(dash + 1);
      bool digits = tail.find_first_of("0123456789") != std::string::npos;
      bool version_like = true;
      for (const char ch : tail) {
        const auto byte = static_cast<unsigned char>(ch);
        if (!std::isdigit(byte) && ch != '.') {
          version_like = false;
          break;
        }
      }
      if (digits && version_like && dash > 0) {
        if (info.version.empty()) {
          info.version = tail;
        }
        stem.resize(dash);
        changed = true;
      }
    }
  }

  info.name = displayName(stem);
  info.slug = sanitizeName(stem);

  error.clear();
  return info;
}

bool Installer::isInstalled(const std::string& slug) const {
  return std::filesystem::exists(m_appsDir / (slug + ".AppImage"));
}

InstallResult Installer::install(const AppImageInfo& info, InstallMode mode) {
  InstallResult result;
  std::error_code error;
  std::filesystem::create_directories(m_appsDir, error);
  std::filesystem::create_directories(m_applicationsDir, error);

  const std::string slug = sanitizeName(info.slug);
  std::filesystem::path target = m_appsDir / (slug + ".AppImage");
  std::string suffix;
  if (mode == InstallMode::KeepBoth) {
    if (std::filesystem::exists(target, error)) {
      int index = 2;
      do {
        suffix = "-" + std::to_string(index++);
        target = m_appsDir / (slug + suffix + ".AppImage");
      } while (std::filesystem::exists(target, error));
    }
  } else if (const auto existing = findExisting(m_appsDir, slug + ".AppImage"); existing.has_value()) {
    target = *existing;
  }

  const auto source_path = std::filesystem::weakly_canonical(info.path, error);
  const auto target_path = std::filesystem::weakly_canonical(target, error);
  if (source_path == target_path) {
    // Re-installing the file that already lives in the applications directory.
  } else {
    std::filesystem::copy_file(info.path, target, std::filesystem::copy_options::overwrite_existing, error);
    if (error) {
      result.message = "无法写入 " + target.string() + "：" + error.message();
      return result;
    }
  }
  std::filesystem::permissions(
      target,
      std::filesystem::perms::owner_read | std::filesystem::perms::owner_write |
          std::filesystem::perms::owner_exec | std::filesystem::perms::group_read |
          std::filesystem::perms::group_exec | std::filesystem::perms::others_read |
          std::filesystem::perms::others_exec,
      std::filesystem::perm_options::replace, error
  );

  const std::string final_slug = target.stem().string();
  BundledEntry bundled = extractBundledEntry(target);

  // Export the bundled icon into the hicolor theme so launchers and panels resolve
  // "Icon=<slug>" to the app's own artwork instead of the generic manager icon.
  std::string icon_extension;
  if (!bundled.icon.empty()) {
    icon_extension = detectIconExtension(bundled.icon);
  }
  removeFileQuietly(m_themeIconsDir / "hicolor" / "scalable" / "apps" / (final_slug + ".svg"));
  removeFileQuietly(m_themeIconsDir / "hicolor" / "256x256" / "apps" / (final_slug + ".png"));
  removeFileQuietly(m_themeIconsDir / "hicolor" / "256x256" / "apps" / (final_slug + ".svg"));
  removeFileQuietly(m_iconsDir / (final_slug + ".png"));
  removeFileQuietly(m_iconsDir / (final_slug + ".svg"));
  if (!icon_extension.empty()) {
    const auto destination = icon_extension == ".svg"
        ? m_themeIconsDir / "hicolor" / "scalable" / "apps" / (final_slug + icon_extension)
        : m_themeIconsDir / "hicolor" / "256x256" / "apps" / (final_slug + icon_extension);
    std::filesystem::create_directories(destination.parent_path(), error);
    std::filesystem::copy_file(bundled.icon, destination, std::filesystem::copy_options::overwrite_existing, error);
    std::filesystem::permissions(
        destination,
        std::filesystem::perms::owner_read | std::filesystem::perms::owner_write |
            std::filesystem::perms::group_read | std::filesystem::perms::others_read,
        std::filesystem::perm_options::replace, error
    );
    // Cache the same icon so the list shows it without a second extraction.
    std::filesystem::create_directories(m_iconsDir, error);
    std::filesystem::copy_file(
        bundled.icon, m_iconsDir / (final_slug + icon_extension),
        std::filesystem::copy_options::overwrite_existing, error
    );
  }
  std::error_code cleanup_error;
  if (!bundled.temp.empty()) {
    std::filesystem::remove_all(bundled.temp, cleanup_error);
  }

  std::string name = bundled.name.empty() ? info.name : cleanDesktopValue(bundled.name);
  if (!suffix.empty() && name.size() > 1) {
    name += " " + suffix.substr(1);
  }
  const std::string version = bundled.version.empty() ? info.version : bundled.version;

  std::filesystem::path desktop_path = m_applicationsDir / (final_slug + ".desktop");
  if (const auto existing = findExisting(m_applicationsDir, final_slug + ".desktop"); existing.has_value()) {
    desktop_path = *existing;
  }

  std::string desktop = "[Desktop Entry]\n"
                        "Type=Application\n"
                        "Name=" + name + "\n";
  if (!bundled.comment.empty()) {
    desktop += "Comment=" + bundled.comment + "\n";
  }
  desktop += "Exec=appimage-run \"" + target.string() + "\" %U\n";
  desktop += "Icon=" + final_slug + "\n";
  desktop += "Terminal=false\n";
  desktop += "Categories=" + (bundled.categories.empty() ? "Utility;" : bundled.categories) + "\n";
  if (!bundled.keywords.empty()) {
    desktop += "Keywords=" + bundled.keywords + "\n";
  }
  if (!bundled.startup_wm_class.empty()) {
    desktop += "StartupWMClass=" + bundled.startup_wm_class + "\n";
  }
  if (!version.empty()) {
    desktop += "X-AppImage-Version=" + version + "\n";
  }

  GError* gerror = nullptr;
  if (!g_file_set_contents(desktop_path.c_str(), desktop.c_str(), static_cast<gssize>(desktop.size()), &gerror)) {
    result.message = gerror != nullptr ? gerror->message : "无法写入 desktop 文件";
    if (gerror != nullptr) {
      g_error_free(gerror);
    }
    return result;
  }

  std::filesystem::permissions(
      desktop_path,
      std::filesystem::perms::owner_read | std::filesystem::perms::owner_write |
          std::filesystem::perms::group_read | std::filesystem::perms::others_read,
      std::filesystem::perm_options::replace, error
  );

  runProcess({"update-desktop-database", m_applicationsDir.string()});

  result.ok = true;
  result.installedAppImage = target;
  result.installedDesktop = desktop_path;
  result.message = suffix.empty() ? "已安装" : "已作为另一个版本安装";
  return result;
}

std::vector<InstalledApp> Installer::listInstalled() const {
  std::vector<InstalledApp> apps;
  std::error_code error;
  if (!std::filesystem::is_directory(m_appsDir, error)) {
    return apps;
  }
  for (const auto& entry : std::filesystem::directory_iterator(m_appsDir, error)) {
    if (error) {
      break;
    }
    std::error_code file_error;
    if (!entry.is_regular_file(file_error) || entry.path().extension() != ".AppImage") {
      continue;
    }
    InstalledApp app;
    app.appimagePath = entry.path();
    app.slug = entry.path().stem().string();
    app.name = displayName(app.slug);
    app.size = std::filesystem::file_size(entry.path(), file_error);
    if (file_error) {
      app.size = 0;
    }
    if (const auto desktop = findExisting(m_applicationsDir, app.slug + ".desktop"); desktop.has_value()) {
      app.desktopPath = *desktop;
      GKeyFile* key_file = g_key_file_new();
      if (g_key_file_load_from_file(key_file, desktop->c_str(), G_KEY_FILE_NONE, nullptr)) {
        gchar* name = g_key_file_get_string(key_file, "Desktop Entry", "Name", nullptr);
        if (name != nullptr && name[0] != '\0') {
          app.name = name;
        }
        g_free(name);
        gchar* version = g_key_file_get_string(key_file, "Desktop Entry", "X-AppImage-Version", nullptr);
        if (version != nullptr) {
          app.version = version;
        }
        g_free(version);
        gchar* comment = g_key_file_get_string(key_file, "Desktop Entry", "Comment", nullptr);
        if (comment != nullptr) {
          app.description = comment;
        }
        g_free(comment);
      }
      g_key_file_free(key_file);
    }
    apps.push_back(std::move(app));
  }
  std::sort(apps.begin(), apps.end(), [](const InstalledApp& a, const InstalledApp& b) {
    return g_ascii_strcasecmp(a.name.c_str(), b.name.c_str()) < 0;
  });
  return apps;
}

std::optional<std::filesystem::path> Installer::previewIcon(const AppImageInfo& info) {
  InstalledApp app;
  app.name = info.name;
  app.slug = info.slug;
  app.appimagePath = info.path;
  return iconFor(app);
}

std::optional<std::filesystem::path> Installer::iconFor(const InstalledApp& app) {
  std::error_code error;
  const std::string slug = app.appimagePath.stem().string();

  // Icons exported at install time live in the hicolor theme.
  for (const auto& candidate :
       {m_themeIconsDir / "hicolor" / "scalable" / "apps" / (slug + ".svg"),
        m_themeIconsDir / "hicolor" / "256x256" / "apps" / (slug + ".png")}) {
    if (std::filesystem::is_regular_file(candidate, error)) {
      return candidate;
    }
  }

  // A cached extraction is only trusted while the AppImage has not changed since.
  const auto appimage_mtime = [&]() -> std::optional<std::filesystem::file_time_type> {
    std::error_code mtime_error;
    const auto mtime = std::filesystem::last_write_time(app.appimagePath, mtime_error);
    if (mtime_error) {
      return std::nullopt;
    }
    return mtime;
  }();
  for (const std::string_view extension : {".png", ".svg"}) {
    const auto cached = m_iconsDir / (slug + std::string(extension));
    std::error_code stat_error;
    if (!std::filesystem::is_regular_file(cached, stat_error)) {
      continue;
    }
    std::error_code mtime_error;
    const auto cached_mtime = std::filesystem::last_write_time(cached, mtime_error);
    if (appimage_mtime.has_value() && !mtime_error && cached_mtime >= *appimage_mtime) {
      return cached;
    }
  }

  BundledEntry bundled = extractBundledEntry(app.appimagePath);
  std::optional<std::filesystem::path> result;
  if (!bundled.icon.empty()) {
    const std::string extension = detectIconExtension(bundled.icon);
    if (!extension.empty()) {
      std::filesystem::create_directories(m_iconsDir, error);
      const auto destination = m_iconsDir / (slug + extension);
      std::filesystem::copy_file(bundled.icon, destination, std::filesystem::copy_options::overwrite_existing, error);
      if (!error) {
        result = destination;
      }
    }
  }
  if (!bundled.temp.empty()) {
    std::error_code cleanup_error;
    std::filesystem::remove_all(bundled.temp, cleanup_error);
  }
  return result;
}

namespace {

// Moves one file to the freedesktop trash so uninstall is undoable.
bool trashFile(const std::filesystem::path& path) {
  GFile* file = g_file_new_for_path(path.c_str());
  GError* error = nullptr;
  const gboolean trashed = g_file_trash(file, nullptr, &error);
  g_object_unref(file);
  if (error != nullptr) {
    g_error_free(error);
  }
  return trashed != FALSE;
}

} // namespace

InstallResult Installer::uninstall(const InstalledApp& app) {
  InstallResult result;
  std::error_code error;
  if (!trashFile(app.appimagePath)) {
    result.message = "无法移到回收站：" + app.appimagePath.string();
    return result;
  }
  if (!app.desktopPath.empty()) {
    trashFile(app.desktopPath);
  }
  const std::string slug = app.appimagePath.stem().string();
  // Binaries and icons are regenerated on the next install; remove the copies we own.
  removeFileQuietly(m_themeIconsDir / "hicolor" / "scalable" / "apps" / (slug + ".svg"));
  removeFileQuietly(m_themeIconsDir / "hicolor" / "256x256" / "apps" / (slug + ".png"));
  removeFileQuietly(m_themeIconsDir / "hicolor" / "256x256" / "apps" / (slug + ".svg"));
  removeFileQuietly(m_iconsDir / (slug + ".png"));
  removeFileQuietly(m_iconsDir / (slug + ".svg"));
  runProcess({"update-desktop-database", m_applicationsDir.string()});
  result.ok = true;
  result.message = "已移到回收站：" + app.name;
  return result;
}

bool Installer::launch(const InstalledApp& app) const {
  std::vector<std::string> args = {"appimage-run", app.appimagePath.string()};
  std::vector<gchar*> argv;
  argv.reserve(args.size() + 1);
  for (auto& arg : args) {
    argv.push_back(const_cast<gchar*>(arg.c_str()));
  }
  argv.push_back(nullptr);
  GError* error = nullptr;
  const gboolean spawned =
      g_spawn_async(nullptr, argv.data(), nullptr, G_SPAWN_SEARCH_PATH, nullptr, nullptr, nullptr, &error);
  if (error != nullptr) {
    g_error_free(error);
    return false;
  }
  return spawned != FALSE;
}

bool Installer::openAppsDir() const {
  GFile* dir = g_file_new_for_path(m_appsDir.c_str());
  gchar* uri = g_file_get_uri(dir);
  GError* error = nullptr;
  const gboolean launched = g_app_info_launch_default_for_uri(uri, nullptr, &error);
  if (error != nullptr) {
    g_error_free(error);
  }
  g_free(uri);
  g_object_unref(dir);
  return launched != FALSE;
}

} // namespace aim
