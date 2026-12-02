#pragma once

#include <cstdint>
#include <filesystem>
#include <optional>
#include <string>
#include <vector>

namespace aim {

enum class InstallMode { Install, Replace, KeepBoth };

struct AppImageInfo {
  std::filesystem::path path;
  std::string name;
  std::string slug;
  std::string version;
};

struct InstallResult {
  bool ok = false;
  std::string message;
  std::filesystem::path installedAppImage;
  std::filesystem::path installedDesktop;
};

struct InstalledApp {
  std::string name;
  std::string slug;
  std::string version;
  std::string description;
  std::uintmax_t size = 0;
  std::filesystem::path appimagePath;
  std::filesystem::path desktopPath;
};

class Installer {
public:
  Installer();
  Installer(const Installer&) = delete;
  Installer& operator=(const Installer&) = delete;

  // Reads the AppImage identity from its file name. No extraction: NixOS runs
  // AppImages through appimage-run, so the manager only has to place the file
  // and register a desktop entry.
  std::optional<AppImageInfo> inspect(const std::filesystem::path& appimage, std::string& error);

  bool isInstalled(const std::string& slug) const;

  // Copies the AppImage, exports the icon it bundles into the hicolor theme, and
  // writes a desktop entry from the .desktop file inside the image when it has one.
  InstallResult install(const AppImageInfo& info, InstallMode mode);

  // Scans the applications directory for AppImages and pairs them with their desktop entries.
  std::vector<InstalledApp> listInstalled() const;

  // Icon for an installed AppImage: the exported hicolor icon first, then a cache
  // extracted from the image. The cache is refreshed when the AppImage changes.
  std::optional<std::filesystem::path> iconFor(const InstalledApp& app);

  // Icon for an AppImage that is not installed yet, used by the install dialog.
  std::optional<std::filesystem::path> previewIcon(const AppImageInfo& info);

  void setAppsDir(std::filesystem::path dir);
  const std::filesystem::path& appsDir() const noexcept { return m_appsDir; }

  InstallResult uninstall(const InstalledApp& app);

  // Runs an installed AppImage through appimage-run (NixOS wrapper).
  bool launch(const InstalledApp& app) const;

  // Opens the applications directory in the user's file manager.
  bool openAppsDir() const;

private:
  std::filesystem::path m_appsDir;
  std::filesystem::path m_applicationsDir;
  std::filesystem::path m_iconsDir;
  std::filesystem::path m_themeIconsDir;
};

} // namespace aim
