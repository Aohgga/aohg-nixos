#include "app/app.h"

#include "app/decoration.h"
#include "app/deferred_call_poll_source.h"
#include "app/installer.h"
#include "app/main_loop.h"
#include "app/timer_poll_source.h"
#include "core/files/resource_paths.h"
#include "core/ui_phase.h"
#include "core/ui_strings.h"
#include "render/codecs/codecs.h"
#include "render/core/color.h"
#include "render/gl_shared_context.h"
#include "render/animation/motion_service.h"
#include "render/render_context.h"
#include "render/scene/tooltip_content.h"
#include "render/scene/input_dispatcher.h"
#include "render/text/system_font.h"
#include "ui/builders.h"
#include "ui/controls/button.h"
#include "ui/controls/flex.h"
#include "ui/controls/glyph.h"
#include "ui/controls/image.h"
#include "ui/controls/input.h"
#include "ui/controls/label.h"
#include "ui/controls/scroll_view.h"
#include "ui/controls/select_dropdown_popup.h"
#include "ui/controls/segmented.h"
#include "ui/controls/separator.h"
#include "ui/controls/slider.h"
#include "ui/controls/spacer.h"
#include "ui/controls/toggle.h"
#include "ui/palette.h"
#include "ui/style.h"
#include "wayland/toplevel_surface.h"
#include "wayland/wayland_connection.h"
#include "wayland/wayland_seat.h"

#include <fontconfig/fontconfig.h>
#include <glib.h>

#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <cstdlib>
#include <fstream>
#include <map>
#include <memory>
#include <optional>
#include <string>
#include <string_view>
#include <utility>
#include <vector>
#include <xkbcommon/xkbcommon-keysyms.h>

namespace aim {
namespace {

// Window chrome copied from luciole: a 48 px strip doubles as the drag handle, and the content
// plane below it is a rounded Surface sheet over the window background.
constexpr float kStripHeight = 40.0F;
constexpr float kToolbarHeight = 48.0F;
constexpr std::uint32_t kBtnLeft = 0x110;

Palette builtinDarkPalette() {
  return {
      .primary = hex("#f7e9a8"),
      .onPrimary = hex("#302c1e"),
      .primaryContainer = hex("#585552"),
      .onPrimaryContainer = hex("#f7e9a8"),
      .secondary = hex("#b3b8ed"),
      .onSecondary = hex("#252740"),
      .secondaryContainer = hex("#444667"),
      .onSecondaryContainer = hex("#b3b8ed"),
      .tertiary = hex("#a0ddc0"),
      .onTertiary = hex("#1d3029"),
      .tertiaryContainer = hex("#3e5159"),
      .onTertiaryContainer = hex("#a0ddc0"),
      .error = hex("#ed8296"),
      .onError = hex("#3b2029"),
      .errorContainer = hex("#55364d"),
      .onErrorContainer = hex("#f68b9e"),
      .surface = hex("#15162e"),
      .onSurface = hex("#ece9f4"),
      .onSurfaceVariant = hex("#a5a7c6"),
      .surfaceContainerLow = hex("#1a1b35"),
      .surfaceContainer = hex("#20213d"),
      .surfaceContainerHigh = hex("#27284a"),
      .surfaceContainerHighest = hex("#2e2f58"),
      .outlineVariant = hex("#3e4166"),
      .shadow = hex("#0b0c1b"),
      .scrim = hex("#000000"),
      .hover = hex("#a0ddc0"),
      .onHover = hex("#1d3029"),
  };
}

Palette builtinLightPalette() {
  return {
      .primary = hex("#5058b1"),
      .onPrimary = hex("#f0eff7"),
      .primaryContainer = hex("#b2b5d8"),
      .onPrimaryContainer = hex("#3b3f95"),
      .secondary = hex("#555e88"),
      .onSecondary = hex("#f0eff7"),
      .secondaryContainer = hex("#b3b6cc"),
      .onSecondaryContainer = hex("#3e466f"),
      .tertiary = hex("#3b4168"),
      .onTertiary = hex("#fff0bd"),
      .tertiaryContainer = hex("#abaec3"),
      .onTertiaryContainer = hex("#3b4067"),
      .error = hex("#a53c59"),
      .onError = hex("#f0eff7"),
      .errorContainer = hex("#cbacbe"),
      .onErrorContainer = hex("#861d3f"),
      .surface = hex("#dcddea"),
      .onSurface = hex("#292b45"),
      .onSurfaceVariant = hex("#414765"),
      .surfaceContainerLow = hex("#d5d7e7"),
      .surfaceContainer = hex("#cfd2e4"),
      .surfaceContainerHigh = hex("#c2c6dd"),
      .surfaceContainerHighest = hex("#b5bad5"),
      .outlineVariant = hex("#a4aac9"),
      .shadow = hex("#333652"),
      .scrim = hex("#000000"),
      .hover = hex("#3b4168"),
      .onHover = hex("#fff0bd"),
  };
}

std::vector<std::string> systemFontFamilies() {
  std::vector<std::string> families;
  FcConfig* config = FcInitLoadConfigAndFonts();
  if (config == nullptr) {
    return families;
  }
  FcPattern* pattern = FcPatternCreate();
  FcObjectSet* objects = FcObjectSetBuild(FC_FAMILY, nullptr);
  FcFontSet* fonts = FcFontList(config, pattern, objects);
  if (fonts != nullptr) {
    for (int index = 0; index < fonts->nfont; ++index) {
      FcChar8* family = nullptr;
      if (FcPatternGetString(fonts->fonts[index], FC_FAMILY, 0, &family) == FcResultMatch && family != nullptr) {
        families.emplace_back(reinterpret_cast<const char*>(family));
      }
    }
    FcFontSetDestroy(fonts);
  }
  if (objects != nullptr) {
    FcObjectSetDestroy(objects);
  }
  FcPatternDestroy(pattern);
  FcConfigDestroy(config);
  std::sort(families.begin(), families.end());
  families.erase(std::unique(families.begin(), families.end()), families.end());
  return families;
}

std::string trimText(std::string_view text) {
  const auto start = text.find_first_not_of(" \t\r");
  if (start == std::string_view::npos) {
    return {};
  }
  const auto end = text.find_last_not_of(" \t\r");
  return std::string(text.substr(start, end - start + 1));
}

std::filesystem::path configPath() {
  return std::filesystem::path(g_get_user_config_dir()) / "appimage-manager" / "config.toml";
}

std::filesystem::path colorsPath() {
  const std::filesystem::path config_home = g_get_user_config_dir();
  std::error_code error;
  const auto own = config_home / "appimage-manager" / "colors.toml";
  if (std::filesystem::exists(own, error)) {
    return own;
  }
  return config_home / "luciole" / "colors.toml";
}

std::filesystem::path defaultAppsDir() {
  return std::filesystem::path(g_get_home_dir()) / "Applications";
}

std::map<std::string, Color> readColorsSection(const std::filesystem::path& path, const std::string& section) {
  std::map<std::string, Color> colors;
  std::ifstream file(path);
  if (!file) {
    return colors;
  }
  bool active = false;
  const std::string wanted = "[" + section + "]";
  for (std::string line; std::getline(file, line);) {
    const std::string trimmed = trimText(line);
    if (trimmed.empty() || trimmed.front() == '#') {
      continue;
    }
    if (trimmed.front() == '[') {
      active = trimmed == wanted;
      continue;
    }
    if (!active) {
      continue;
    }
    const auto equals = trimmed.find('=');
    if (equals == std::string::npos) {
      continue;
    }
    const std::string key = trimText(trimmed.substr(0, equals));
    std::string value = trimText(trimmed.substr(equals + 1));
    if (value.size() >= 2 && value.front() == '"' && value.back() == '"') {
      value = value.substr(1, value.size() - 2);
    }
    Color color;
    if (tryParseHexColor(value, color)) {
      colors[key] = color;
    }
  }
  return colors;
}

Palette noctaliaPalette(int scheme) {
  Palette palette = builtinDarkPalette();
  static constexpr std::pair<std::string_view, Color Palette::*> kSlots[] = {
      {"primary", &Palette::primary},
      {"on_primary", &Palette::onPrimary},
      {"primary_container", &Palette::primaryContainer},
      {"on_primary_container", &Palette::onPrimaryContainer},
      {"secondary", &Palette::secondary},
      {"on_secondary", &Palette::onSecondary},
      {"secondary_container", &Palette::secondaryContainer},
      {"on_secondary_container", &Palette::onSecondaryContainer},
      {"tertiary", &Palette::tertiary},
      {"on_tertiary", &Palette::onTertiary},
      {"tertiary_container", &Palette::tertiaryContainer},
      {"on_tertiary_container", &Palette::onTertiaryContainer},
      {"error", &Palette::error},
      {"on_error", &Palette::onError},
      {"error_container", &Palette::errorContainer},
      {"on_error_container", &Palette::onErrorContainer},
      {"surface", &Palette::surface},
      {"on_surface", &Palette::onSurface},
      {"on_surface_variant", &Palette::onSurfaceVariant},
      {"surface_container_low", &Palette::surfaceContainerLow},
      {"surface_container", &Palette::surfaceContainer},
      {"surface_container_high", &Palette::surfaceContainerHigh},
      {"surface_container_highest", &Palette::surfaceContainerHighest},
      {"outline_variant", &Palette::outlineVariant},
      {"shadow", &Palette::shadow},
      {"scrim", &Palette::scrim},
      {"hover", &Palette::hover},
      {"on_hover", &Palette::onHover},
  };
  // Auto follows Noctalia's live [colors]; dark and light use their own section and
  // fall back to the built-in palettes, never to [colors] (which would make them no-ops).
  if (scheme == 2) {
    palette = builtinLightPalette();
  }
  const std::string section = scheme == 1 ? "dark" : scheme == 2 ? "light" : "colors";
  auto colors = readColorsSection(colorsPath(), section);
  for (const auto& [token, member] : kSlots) {
    if (const auto it = colors.find(std::string(token)); it != colors.end()) {
      palette.*member = it->second;
    }
  }
  return palette;
}

struct AppConfig {
  std::string installDir;
  bool autoRun = false;
  int layout = 0; // 0 list, 1 grid
  float listIconSize = 32.0F;
  float gridIconSize = 96.0F;
  float opacity = 1.0F;
  float cornerRadiusScale = 1.0F;
  float uiScale = 1.0F;
  bool reduceAnimations = false;
  bool showBorders = true;
  bool showMinimize = true;
  bool showMaximize = true;
  bool showClose = true;
  int scheme = 0; // 0 auto, 1 dark, 2 light
  bool useSSD = true; // let the compositor draw the window frame, like luciole's useSSD
  std::string fontFamily; // empty = the system GTK font
};

AppConfig loadConfig() {
  AppConfig config;
  config.installDir = defaultAppsDir().string();
  float legacyRadius = -1.0F;
  bool sawCornerScale = false;
  std::ifstream file(configPath());
  for (std::string line; std::getline(file, line);) {
    const std::string trimmed = trimText(line);
    if (trimmed.empty() || trimmed.front() == '#') {
      continue;
    }
    const auto equals = trimmed.find('=');
    if (equals == std::string::npos) {
      continue;
    }
    const std::string key = trimText(trimmed.substr(0, equals));
    std::string value = trimText(trimmed.substr(equals + 1));
    if (value.size() >= 2 && value.front() == '"' && value.back() == '"') {
      value = value.substr(1, value.size() - 2);
    }
    if (key == "install_dir" && !value.empty()) {
      config.installDir = value;
    } else if (key == "auto_run") {
      config.autoRun = value == "true";
    } else if (key == "layout") {
      config.layout = std::clamp(std::atoi(value.c_str()), 0, 1);
    } else if (key == "list_icon_size") {
      config.listIconSize = std::clamp(static_cast<float>(std::atof(value.c_str())), 24.0F, 64.0F);
    } else if (key == "grid_icon_size") {
      config.gridIconSize = std::clamp(static_cast<float>(std::atof(value.c_str())), 32.0F, 256.0F);
    } else if (key == "opacity") {
      config.opacity = std::clamp(static_cast<float>(std::atof(value.c_str())), 0.5F, 1.0F);
    } else if (key == "corner_radius_scale") {
      config.cornerRadiusScale = std::clamp(static_cast<float>(std::atof(value.c_str())), 0.0F, 2.0F);
      sawCornerScale = true;
    } else if (key == "ui_scale") {
      config.uiScale = std::clamp(static_cast<float>(std::atof(value.c_str())), 0.8F, 1.5F);
    } else if (key == "reduce_animations") {
      config.reduceAnimations = value == "true";
    } else if (key == "show_borders") {
      config.showBorders = value == "true";
    } else if (key == "show_minimize") {
      config.showMinimize = value == "true";
    } else if (key == "show_maximize") {
      config.showMaximize = value == "true";
    } else if (key == "show_close") {
      config.showClose = value == "true";
    } else if (key == "radius") {
      // Older configs stored the window radius in px at a 12px base.
      legacyRadius = static_cast<float>(std::atof(value.c_str()));
    } else if (key == "scheme") {
      config.scheme = std::clamp(std::atoi(value.c_str()), 0, 2);
    } else if (key == "use_ssd") {
      config.useSSD = value == "true";
    } else if (key == "font_family") {
      config.fontFamily = value;
    } else if (key == "decoration") {
      // Older configs stored 0 auto / 1 server / 2 client.
      config.useSSD = std::atoi(value.c_str()) != 2;
    }
  }
  if (!sawCornerScale && legacyRadius >= 0.0F) {
    config.cornerRadiusScale = std::clamp(legacyRadius / 12.0F, 0.0F, 2.0F);
  }
  return config;
}

void saveConfig(const AppConfig& config) {
  std::error_code error;
  std::filesystem::create_directories(configPath().parent_path(), error);
  std::ofstream file(configPath(), std::ios::trunc);
  file << "install_dir = \"" << config.installDir << "\"\n";
  file << "auto_run = " << (config.autoRun ? "true" : "false") << "\n";
  file << "layout = " << config.layout << "\n";
  file << "list_icon_size = " << config.listIconSize << "\n";
  file << "grid_icon_size = " << config.gridIconSize << "\n";
  file << "opacity = " << config.opacity << "\n";
  file << "corner_radius_scale = " << config.cornerRadiusScale << "\n";
  file << "ui_scale = " << config.uiScale << "\n";
  file << "reduce_animations = " << (config.reduceAnimations ? "true" : "false") << "\n";
  file << "show_borders = " << (config.showBorders ? "true" : "false") << "\n";
  file << "show_minimize = " << (config.showMinimize ? "true" : "false") << "\n";
  file << "show_maximize = " << (config.showMaximize ? "true" : "false") << "\n";
  file << "show_close = " << (config.showClose ? "true" : "false") << "\n";
  file << "scheme = " << config.scheme << "\n";
  file << "use_ssd = " << (config.useSSD ? "true" : "false") << "\n";
  file << "font_family = \"" << config.fontFamily << "\"\n";
}

std::string formatSize(std::uintmax_t bytes) {
  constexpr double kb = 1024.0;
  constexpr double mb = kb * 1024.0;
  constexpr double gb = mb * 1024.0;
  char buffer[64];
  if (static_cast<double>(bytes) >= gb) {
    std::snprintf(buffer, sizeof(buffer), "%.1f GB", static_cast<double>(bytes) / gb);
  } else if (static_cast<double>(bytes) >= mb) {
    std::snprintf(buffer, sizeof(buffer), "%.1f MB", static_cast<double>(bytes) / mb);
  } else {
    std::snprintf(buffer, sizeof(buffer), "%.0f KB", static_cast<double>(bytes) / kb);
  }
  return buffer;
}

std::vector<ui::SegmentedOption> layoutOptions() {
  return {
      {.label = "", .glyph = "list", .tooltip = "列表"},
      {.label = "", .glyph = "layout-grid", .tooltip = "网格"},
  };
}

// A grouped card in the settings page, matching luciole's card chrome:
// SurfaceContainerLow, OutlineVariant hairline, radiusXl, 8x12 padding.
std::unique_ptr<Flex> settingsCard(const std::string& title, std::unique_ptr<Node> body) {
  auto card = ui::column({.align = FlexAlign::Stretch, .gap = Style::spaceSm});
  card->setCardStyle();
  card->setFill(colorSpecFromRole(ColorRole::SurfaceContainerLow));
  card->setPadding(Style::spaceSm, Style::spaceMd);
  if (!title.empty()) {
    card->addChild(ui::label(
        {
            .text = title,
            .fontSize = Style::fontSizeTitle,
            .fontWeight = FontWeight::Bold,
            .color = colorSpecFromRole(ColorRole::OnSurface),
        }
    ));
  }
  card->addChild(std::move(body));
  return card;
}

// One settings row: title + description on the left, control on the right.
std::unique_ptr<Node> settingsRow(
    const std::string& title, const std::string& description, std::unique_ptr<Node> control
) {
  return ui::row(
      {
          .align = FlexAlign::Center,
          .gap = Style::spaceMd,
          .paddingV = 2.0F,
          .minHeight = Style::controlHeight,
          .fillWidth = true,
      },
      ui::column(
          {.align = FlexAlign::Start, .gap = Style::spaceXs, .flexGrow = 1.0F},
          ui::label(
              {
                  .text = title,
                  .fontSize = Style::fontSizeBody,
                  .fontWeight = FontWeight::SemiBold,
                  .color = colorSpecFromRole(ColorRole::OnSurface),
                  .maxLines = 2,
              }
          ),
          ui::label(
              {
                  .text = description,
                  .fontSize = Style::fontSizeCaption,
                  .color = colorSpecFromRole(ColorRole::OnSurfaceVariant),
                  .maxLines = 3,
              }
          )
      ),
      std::move(control)
  );
}

std::unique_ptr<Flex> sliderWithValue(std::unique_ptr<Slider> slider, Label** out, const std::string& text) {
  slider->setFlexGrow(1.0F);
  return ui::row(
      {.align = FlexAlign::Center, .gap = Style::spaceSm, .width = 180.0F},
      std::move(slider),
      ui::label(
          {
              .out = out,
              .text = text,
              .fontSize = Style::fontSizeCaption,
              .color = colorSpecFromRole(ColorRole::OnSurfaceVariant),
              .minWidth = 36.0F,
              .maxLines = 1,
              .textAlign = TextAlign::End,
          }
      )
  );
}


// InputArea is a pure hit-test wrapper with no layout, so a wrapped row keeps its
// content width instead of the slot width. This variant sizes and lays out its child
// exactly like the flex slot it was given.
class StretchArea : public InputArea {
public:
  float areaWidth = 0.0F;
  float areaHeight = 0.0F;

protected:
  LayoutSize doMeasure(Renderer& renderer, const LayoutConstraints& constraints) override {
    float width = areaWidth;
    float height = areaHeight;
    if (!children().empty()) {
      const auto& child = children().front();
      const auto measured = child->measure(renderer, LayoutConstraints::unconstrained());
      if (width <= 0.0F) {
        width = measured.width;
      }
      if (height <= 0.0F) {
        height = measured.height;
      }
    }
    return constraints.constrain(LayoutSize{.width = width, .height = height});
  }

  void doArrange(Renderer& renderer, const LayoutRect& rect) override {
    setPosition(rect.x, rect.y);
    setSize(rect.width, rect.height);
    for (const auto& child : children()) {
      if (child->visible()) {
        child->arrange(renderer, LayoutRect{.x = 0.0F, .y = 0.0F, .width = rect.width, .height = rect.height});
      }
    }
  }
};

class Application {
public:
  explicit Application(std::optional<std::string> path) : m_path(std::move(path)) {}

  int run() {
    const std::filesystem::path assets = AIM_ASSETSDIR;
    paths::setAssetRoots({.application = assets, .library = assets});
    setUiStrings({
        .keyName = [](std::string_view) -> std::string { return {}; },
        .selectPlaceholder = [] { return std::string("Select…"); },
    });
    m_config = loadConfig();
    Style::setCornerRadiusScale(m_config.cornerRadiusScale);
    Style::setCardBordersEnabled(m_config.showBorders);
    Style::setButtonBordersEnabled(m_config.showBorders);
    Style::setInputBordersEnabled(m_config.showBorders);
    Style::setPopupBordersEnabled(m_config.showBorders);
    MotionService::instance().setEnabled(!m_config.reduceAnimations);
    setPalette(noctaliaPalette(m_config.scheme));
    codecs::installImageDecoder();
    m_installer.setAppsDir(m_config.installDir);

    if (m_path.has_value()) {
      std::string error;
      m_info = m_installer.inspect(*m_path, error);
      if (!m_info) {
        std::fprintf(stderr, "appimage-manager: %s\n", error.c_str());
        return 1;
      }
      m_installed = m_installer.isInstalled(m_info->slug);
    }

    WaylandConnection connection;
    if (!connection.connect()) {
      std::fprintf(stderr, "appimage-manager: %s\n", connection.describeDisplayError().c_str());
      return 1;
    }

    GlSharedContext graphics;
    graphics.initialize(connection.display());
    RenderContext renderer;
    renderer.initialize(graphics);
    AsyncTextureCache textureCache;
    textureCache.initialize(&graphics);
    renderer.setAsyncTextureCache(&textureCache);
    text::refreshSystemFont();
    renderer.setTextFontFamily(
        m_config.fontFamily.empty() ? text::resolveFontFamily("") : m_config.fontFamily
    );
    renderer.setTextScale(text::currentSystemFont().textScale(Style::fontSizeBody) * m_config.uiScale);

    const bool manager = !m_path.has_value();
    m_renderer = &renderer;
    m_surface = std::make_unique<ToplevelSurface>(connection);
    m_surface->setRenderContext(&renderer);
    m_surface->setPrepareFrameCallback([this](bool, bool) { prepareFrame(); });
    m_surface->setConfigureCallback([this](std::uint32_t, std::uint32_t) { m_surface->requestLayout(); });
    if (!m_surface->initialize(
            nullptr,
            {
                .width = static_cast<std::uint32_t>(manager ? 920 : 560),
                .height = static_cast<std::uint32_t>(manager ? 640 : 320),
                .minWidth = static_cast<std::uint32_t>(manager ? 640 : 480),
                .minHeight = static_cast<std::uint32_t>(manager ? 480 : 280),
                .title = "AppImage",
                .appId = "dev.aohg.AppImageManager",
            }
        )) {
      std::fprintf(stderr, "appimage-manager: cannot create a Wayland window\n");
      return 1;
    }

    m_connection = &connection;
    m_dropdown = std::make_unique<SelectDropdownPopup>(connection, renderer);
    m_decoration.bind(connection.display());
    m_decoration.setModeChangedCallback([this] {
      m_pendingRefresh = true;
      if (m_surface != nullptr) {
        m_surface->requestLayout();
      }
    });
    m_surface->setOpaque(m_config.opacity >= 1.0F);
    // The install dialog keeps its own title row, so it always draws client-side.
    const bool install_window = m_path.has_value();
    m_decoration.apply(
        m_surface->xdgToplevel(),
        (!install_window && m_config.useSSD) ? DecorationManager::Mode::ServerSide
                                             : DecorationManager::Mode::ClientSide
    );
    // Commit once more so a compositor that waits for an initialized surface applies the mode.
    m_surface->requestRedraw();
    m_dispatcher = std::make_unique<InputDispatcher>();
    if (const char* view = std::getenv("AIM_VIEW"); view != nullptr && std::strcmp(view, "settings") == 0) {
      m_settingsView = true;
    }
    if (const char* page = std::getenv("AIM_SETTINGS_PAGE"); page != nullptr) {
      m_settingsPage = std::clamp(std::atoi(page), 0, 2);
    }
    rebuildUi();
    m_surface->setClosedCallback([this] { m_running = false; });
    connection.setPointerEventCallback([this](const PointerEvent& event) { pointerEvent(event); });
    connection.setKeyboardEventCallback([this](const KeyboardEvent& event) { keyboardEvent(event); });

    if (const char* auto_mode = std::getenv("AIM_AUTO_MODE"); auto_mode != nullptr) {
      if (std::strcmp(auto_mode, "replace") == 0) {
        install(InstallMode::Replace);
      } else if (std::strcmp(auto_mode, "keep") == 0) {
        install(InstallMode::KeepBoth);
      } else if (std::strcmp(auto_mode, "install") == 0) {
        install(InstallMode::Install);
      }
    }
    {
      std::error_code error;
      m_paletteMtime = std::filesystem::last_write_time(colorsPath(), error);
      m_appsDirMtime = std::filesystem::last_write_time(m_installer.appsDir(), error);
    }
    TimerPollSource timerSource;
    Timer paletteTimer;
    paletteTimer.startRepeating(std::chrono::seconds(1), [this] { pollPalette(); });
    Timer tooltipTimer;
    tooltipTimer.startRepeating(std::chrono::milliseconds(100), [this] {
      // Keep producing frames while the pointer is over the window: hover feedback and
      // the tooltip delay both need a frame to make progress.
      if (m_pointerInside && m_surface != nullptr) {
        m_surface->requestLayout();
        m_surface->requestRedraw();
      }
    });
    m_surface->requestRedraw();
    // DeferredCall drives context-menu / select activation; luciole wires the same source.
    DeferredCallPollSource deferredCalls;
    MainLoop loop(connection, {&textureCache, &timerSource, &deferredCalls}, [this] { return m_running; });
    loop.run();

    m_decoration.destroy();
    m_dropdown.reset();
    m_connection = nullptr;
    m_surface.reset();
    m_dispatcher.reset();
    return 0;
  }

private:
  void rebuildUi() {
    // Any open dropdown belongs to the scene being replaced.
    if (m_dropdown != nullptr && m_dropdown->isSelectDropdownOpen()) {
      m_dropdown->closeSelectDropdown();
    }
    // Release hover/focus pointers into the old scene before replacing it.
    if (m_dispatcher) {
      m_dispatcher->setSceneRoot(nullptr);
    }
    m_dragArea = nullptr;
    m_body = nullptr;
    m_tooltipNode = nullptr;
    m_tooltipLabel = nullptr;
    if (m_path.has_value()) {
      buildInstallUi();
    } else if (m_settingsView) {
      buildSettingsUi();
    } else {
      buildManagerUi();
    }
    m_rootFlex = static_cast<Flex*>(m_root.get());
    // The window outline keeps a fixed radius; the corner-radius setting scales control corners only.
    // A server-drawn frame already has square content corners.
    m_rootFlex->setRadius(m_decoration.serverSide() ? 0.0F : Style::radiusXl);
    if (m_dropdown != nullptr) {
      m_root->setPopupContext(m_dropdown.get());
      if (m_connection != nullptr) {
        m_dropdown->setParent(
            m_surface->xdgSurface(), m_surface->wlSurface(), m_connection->outputForSurface(m_surface->wlSurface())
        );
      }
    }
    auto tooltip = ui::column({.align = FlexAlign::Stretch, .paddingV = Style::spaceXs, .paddingH = Style::spaceSm});
    tooltip->setFill(colorSpecFromRole(ColorRole::Surface));
    tooltip->setBorder(colorSpecFromRole(ColorRole::OutlineVariant), Style::borderWidth);
    tooltip->setStyleRadius(Style::radiusMd);
    tooltip->setVisible(false);
    tooltip->setParticipatesInLayout(false);
    tooltip->setHitTestVisible(false);
    tooltip->setZIndex(100);
    tooltip->addChild(ui::label(
        {
            .out = &m_tooltipLabel,
            .text = "",
            .fontSize = Style::fontSizeCaption,
            .color = colorSpecFromRole(ColorRole::OnSurface),
            .maxLines = 8,
        }
    ));
    // luciole's tooltip table: key left in the secondary color, value right in monospace.
    auto table = ui::column(
        {
            .out = &m_tooltipTable,
            .align = FlexAlign::Stretch,
            .gap = Style::spaceXs,
            .width = 584.0F,
            .visible = false,
            .participatesInLayout = false,
        }
    );
    m_tooltipKeys.reserve(8);
    m_tooltipValues.reserve(8);
    m_tooltipRows.reserve(8);
    for (int index = 0; index < 8; ++index) {
      Label* key = nullptr;
      Label* value = nullptr;
      auto row = ui::row(
          {.align = FlexAlign::Center, .gap = Style::spaceMd, .fillWidth = true},
          ui::label(
              {
                  .out = &key,
                  .text = "",
                  .fontSize = Style::fontSizeCaption,
                  .color = colorSpecFromRole(ColorRole::Secondary),
                  .maxLines = 1,
              }
          ),
          ui::label(
              {
                  .out = &value,
                  .text = "",
                  .fontSize = Style::fontSizeCaption,
                  .fontFamily = "monospace",
                  .color = colorSpecFromRole(ColorRole::OnSurface),
                  .maxLines = 1,
                  .textAlign = TextAlign::End,
                  .ellipsize = TextEllipsize::End,
                  .flexGrow = 1.0F,
              }
          )
      );
      m_tooltipRows.push_back(row.get());
      table->addChild(std::move(row));
      m_tooltipKeys.push_back(key);
      m_tooltipValues.push_back(value);
    }
    tooltip->addChild(std::move(table));
    m_tooltipNode = tooltip.get();
    m_root->addChild(std::move(tooltip));
    m_surface->setSceneRoot(m_root.get());
    m_dispatcher->setSceneRoot(m_root.get());
    m_surface->requestLayout();
    m_surface->requestRedraw();
  }

  // The strip's draggable area: press inside it and the compositor takes over the move.
  std::unique_ptr<InputArea> dragArea(std::unique_ptr<Node> content, float height = kStripHeight) {
    auto area = ui::inputArea({.height = height, .flexGrow = 1.0F, .participatesInLayout = true});
    m_dragArea = area.get();
    area->addChild(std::move(content));
    return area;
  }

  std::unique_ptr<Node> windowTitle(const std::string& glyph, const std::string& title) {
    return ui::row(
        {.align = FlexAlign::Center, .gap = Style::spaceSm, .paddingH = Style::spaceXs,
         .height = Style::controlHeightSm, .flexGrow = 1.0F},
        ui::glyph({.glyph = glyph, .glyphSize = Style::baseGlyphSize, .color = colorSpecFromRole(ColorRole::Primary)}),
        ui::label(
            {
                .text = title,
                .fontSize = Style::fontSizeTitle,
                .fontWeight = FontWeight::SemiBold,
                .color = colorSpecFromRole(ColorRole::OnSurface),
                .configure = [](Label& label) { label.setHitTestVisible(false); },
            }
        )
    );
  }

  std::unique_ptr<Node> windowButtons(bool dialog) {
    auto buttons = ui::row({.align = FlexAlign::Center, .gap = Style::spaceXs});
    if (!dialog && m_config.showMinimize) {
      buttons->addChild(ui::button(
          {
              .glyph = "minus",
              .glyphSize = Style::baseGlyphSize,
              .controlHeight = Style::controlHeightSm,
              .variant = ButtonVariant::Ghost,
              .tooltip = "最小化",
              .width = Style::controlHeightSm,
              .onClick = [this] { m_surface->minimize(); },
          }
      ));
    }
    if (!dialog && m_config.showMaximize) {
      buttons->addChild(ui::button(
          {
              .glyph = "square",
              .glyphSize = Style::baseGlyphSize,
              .controlHeight = Style::controlHeightSm,
              .variant = ButtonVariant::Ghost,
              .tooltip = "最大化",
              .width = Style::controlHeightSm,
              .onClick = [this] { m_surface->toggleMaximized(); },
          }
      ));
    }
    if (m_config.showClose) {
      buttons->addChild(ui::button(
          {
              .glyph = "x",
            .glyphSize = Style::baseGlyphSize,
            .controlHeight = Style::controlHeightSm,
            .variant = ButtonVariant::Ghost,
              .tooltip = "关闭",
              .width = Style::controlHeightSm,
              .onClick = [this] { m_running = false; },
          }
      ));
    }
    return buttons;
  }

  std::unique_ptr<Node> windowStrip(std::unique_ptr<Node> prefix, std::unique_ptr<Node> title, bool dialog) {
    auto left = ui::row({.align = FlexAlign::Center, .gap = Style::spaceSm, .flexGrow = 1.0F});
    if (prefix != nullptr) {
      left->addChild(std::move(prefix));
    }
    left->addChild(dragArea(std::move(title), Style::controlHeightSm));
    return ui::row(
        {.align = FlexAlign::Center, .justify = FlexJustify::SpaceBetween, .fillWidth = true, .height = kStripHeight},
        std::move(left),
        windowButtons(dialog)
    );
  }

  std::unique_ptr<Flex> roundedBody() {
    auto body = ui::column(
        {
            .align = FlexAlign::Stretch,
            .fill = colorSpecFromRole(ColorRole::Surface, m_config.opacity),
            .fillWidth = true,
            .fillHeight = true,
            .clipChildren = true,
            .flexGrow = 1.0F,
        }
    );
    body->setStyleRadius(Style::radiusXl);
    m_body = body.get();
    return body;
  }

  std::unique_ptr<InputArea> hoverArea(
      std::unique_ptr<Node> content, Flex* surface, float height, bool selected = false, float width = 0.0F
  ) {
    if (selected) {
      surface->setFill(colorSpecFromRole(ColorRole::PrimaryContainer));
    }
    auto area = std::make_unique<StretchArea>();
    area->areaWidth = width;
    area->areaHeight = height;
    area->addChild(std::move(content));
    area->setOnEnter([this, surface, selected](const InputArea::PointerData&) {
      if (!selected) {
        surface->setFill(colorSpecFromRole(ColorRole::SurfaceContainerHigh));
      }
      m_surface->requestRedraw();
    });
    area->setOnLeave([this, surface, selected] {
      if (!selected) {
        surface->clearFill();
      }
      m_surface->requestRedraw();
    });
    return area;
  }

  // Single click selects, double click opens, like luciole's DoubleClick activation.
  void handleAppClick(const InstalledApp& app, std::uint32_t time) {
    const bool double_click = m_lastClickSlug == app.slug && time - m_lastClickTime < 400;
    m_lastClickSlug = app.slug;
    m_lastClickTime = time;
    if (double_click) {
      m_lastClickSlug.clear();
      launchApp(app);
      return;
    }
    m_selectedSlug = app.slug;
    m_pendingRefresh = true;
    m_surface->requestLayout();
  }

  std::unique_ptr<Node> appIcon(const InstalledApp& app, float size) {
    const auto icon_path = m_installer.iconFor(app);
    auto icon = ui::image({.fit = ImageFit::Contain, .width = size, .height = size});
    if (icon_path.has_value()) {
      auto& renderer = m_surface->renderTarget().renderer();
      icon->setSourceFile(renderer, icon_path->string());
      icon->setAsyncReadyCallback([this] { m_surface->requestRedraw(); });
    }
    return icon;
  }

  static std::vector<TooltipRow> appTooltipRows(const InstalledApp& app) {
    std::vector<TooltipRow> rows;
    rows.push_back({.key = "名称", .value = app.name});
    if (!app.version.empty()) {
      rows.push_back({.key = "版本", .value = app.version});
    }
    rows.push_back({.key = "大小", .value = formatSize(app.size)});
    rows.push_back({.key = "位置", .value = app.appimagePath.string()});
    if (!app.description.empty()) {
      rows.push_back({.key = "说明", .value = app.description});
    }
    return rows;
  }

  std::unique_ptr<Node> appRow(const InstalledApp& app) {
    const std::string detail =
        app.version.empty() ? formatSize(app.size) : app.version + " · " + formatSize(app.size);
    const float row_height = std::max(48.0F, m_config.listIconSize + 16.0F);
    const bool selected = m_selectedSlug == app.slug;
    auto row = ui::row(
        {
            .align = FlexAlign::Center,
            .gap = Style::spaceSm,
            .paddingH = Style::spaceSm,
            .minHeight = row_height,
            .fillWidth = true,
        }
    );
    row->setStyleRadius(Style::radiusMd);
    Flex* row_surface = row.get();
    row->addChild(appIcon(app, m_config.listIconSize));
    row->addChild(ui::column(
        {.align = FlexAlign::Start, .gap = 2.0F, .flexGrow = 1.0F},
        ui::label(
            {
                .text = app.name,
                .fontSize = Style::fontSizeBody,
                .fontWeight = FontWeight::Medium,
                .color = colorSpecFromRole(ColorRole::OnSurface),
                .maxLines = 1,
                .ellipsize = TextEllipsize::End,
            }
        ),
        ui::label(
            {
                .text = detail,
                .fontSize = Style::fontSizeCaption,
                .color = colorSpecFromRole(ColorRole::OnSurfaceVariant),
                .maxLines = 1,
                .ellipsize = TextEllipsize::End,
            }
        )
    ));
    row->addChild(ui::button(
        {
            .glyph = "player-play",
            .glyphSize = Style::baseGlyphSize,
            .controlHeight = Style::controlHeightSm,
            .variant = ButtonVariant::Ghost,
            .tooltip = "运行",
            .width = Style::controlHeightSm,
            .onClick = [this, app] { launchApp(app); },
        }
    ));
    row->addChild(ui::button(
        {
            .glyph = "trash",
            .glyphSize = Style::baseGlyphSize,
            .controlHeight = Style::controlHeightSm,
            .variant = ButtonVariant::Ghost,
            .tooltip = "移到回收站",
            .width = Style::controlHeightSm,
            .onClick = [this, app] { requestUninstall(app); },
        }
    ));
    auto area = hoverArea(std::move(row), row_surface, row_height, selected);
    area->setTooltip(appTooltipRows(app));
    area->setOnClick([this, app](const InputArea::PointerData& data) { handleAppClick(app, data.time); });
    return area;
  }

  std::unique_ptr<Node> appTile(const InstalledApp& app, float width, float height) {
    const bool selected = m_selectedSlug == app.slug;
    auto card = ui::column(
        {
            .align = FlexAlign::Center,
            .justify = FlexJustify::Center,
            .gap = Style::spaceXs,
            .padding = Style::spaceSm,
            .fillWidth = true,
            .fillHeight = true,
        }
    );
    card->setStyleRadius(Style::radiusLg);
    Flex* card_surface = card.get();
    card->addChild(appIcon(app, m_config.gridIconSize));
    card->addChild(ui::label(
        {
            .text = app.name,
            .fontSize = Style::fontSizeBody,
            .fontWeight = FontWeight::Medium,
            .color = colorSpecFromRole(ColorRole::OnSurface),
            .maxLines = 2,
            .textAlign = TextAlign::Center,
            .ellipsize = TextEllipsize::End,
        }
    ));
    card->addChild(ui::label(
        {
            .text = formatSize(app.size),
            .fontSize = Style::fontSizeCaption,
            .color = colorSpecFromRole(ColorRole::OnSurfaceVariant),
            .maxLines = 1,
        }
    ));
    auto area = hoverArea(std::move(card), card_surface, height, selected, width);
    area->setTooltip(appTooltipRows(app));
    area->setOnClick([this, app](const InputArea::PointerData& data) { handleAppClick(app, data.time); });
    return area;
  }

  std::unique_ptr<Node> buildListContent() {
    auto list = ui::column({.align = FlexAlign::Stretch, .gap = 2.0F, .fillWidth = true});
    for (const auto& app : m_apps) {
      list->addChild(appRow(app));
    }
    return list;
  }

  std::unique_ptr<Node> buildGridContent() {
    // luciole gridMetrics: cells are icon + 48 wide, 8 apart, packed left to right.
    const float gap = Style::spaceSm;
    const float width = static_cast<float>(m_surface->width()) - 2.0F * Style::spaceSm;
    const float min_cell = std::max(88.0F, m_config.gridIconSize + 24.0F);
    const auto columns = std::clamp(static_cast<int>((width + gap) / (min_cell + gap)), 2, 8);
    const float cell_width = (width - gap * static_cast<float>(columns - 1)) / static_cast<float>(columns);
    const float cell_height = m_config.gridIconSize + 64.0F;
    auto grid = ui::column({.align = FlexAlign::Stretch, .gap = gap, .fillWidth = true});
    auto row = ui::row({.align = FlexAlign::Start, .gap = gap, .fillWidth = true});
    int used = 0;
    for (const auto& app : m_apps) {
      row->addChild(appTile(app, cell_width, cell_height));
      if (++used == columns) {
        grid->addChild(std::move(row));
        row = ui::row({.align = FlexAlign::Start, .gap = gap, .fillWidth = true});
        used = 0;
      }
    }
    if (used > 0) {
      grid->addChild(std::move(row));
    }
    return grid;
  }

  // Noctalia applies font scale on the render target of the surface and rebuilds the scene.
  void applyTextScale() {
    const float scale = text::currentSystemFont().textScale(Style::fontSizeBody) * m_config.uiScale;
    if (m_surface != nullptr) {
      m_surface->renderTarget().setTextScale(scale);
    }
    if (m_dropdown != nullptr) {
      m_dropdown->setTextScale(scale);
    }
  }

  void refreshManager(const std::string& notice = {}) {
    m_notice = notice;
    m_noticeDeadline = notice.empty()
        ? std::chrono::steady_clock::time_point{}
        : std::chrono::steady_clock::now() + std::chrono::seconds(2);
    m_pendingRefresh = true;
    m_surface->requestLayout();
  }

  void openAppsDir() {
    refreshManager(m_installer.openAppsDir() ? "" : "无法打开安装目录");
  }

  void requestUninstall(const InstalledApp& app) {
    m_confirmUninstall = app;
    m_notice.clear();
    refreshManager();
  }

  void cancelUninstall() {
    m_confirmUninstall.reset();
    refreshManager();
  }

  void uninstallApp(const InstalledApp& app) {
    const auto result = m_installer.uninstall(app);
    m_notice = result.ok ? "已移到回收站：" + app.name : result.message;
    m_confirmUninstall.reset();
    refreshManager();
  }

  void buildManagerUi() {
    m_apps = m_installer.listInstalled();

    std::unique_ptr<Node> content;
    if (m_apps.empty()) {
      content = ui::column(
          {
              .align = FlexAlign::Center,
              .justify = FlexJustify::Center,
              .gap = Style::spaceSm,
              .paddingV = 48.0F,
              .paddingH = Style::spaceLg,
              .fillWidth = true,
          },
          ui::glyph(
              {.glyph = "package", .glyphSize = 48.0F, .color = colorSpecFromRole(ColorRole::OnSurfaceVariant)}
          ),
          ui::label(
              {
                  .text = "还没有安装任何 AppImage",
                  .fontSize = Style::fontSizeTitle,
                  .fontWeight = FontWeight::SemiBold,
                  .color = colorSpecFromRole(ColorRole::OnSurface),
                  .maxLines = 2,
                  .textAlign = TextAlign::Center,
              }
          ),
          ui::label(
              {
                  .text = "用 xdg-open 打开一个 AppImage 即可安装，或放进安装目录后刷新。",
                  .fontSize = Style::fontSizeCaption,
                  .color = colorSpecFromRole(ColorRole::OnSurfaceVariant),
                  .maxLines = 4,
                  .textAlign = TextAlign::Center,
              }
          ),
          ui::button(
              {
                  .text = "打开安装目录",
                  .glyph = "folder-open",
                  .glyphSize = Style::baseGlyphSize,
                  .variant = ButtonVariant::Default,
                  .onClick = [this] { openAppsDir(); },
              }
          )
      );
    } else if (m_config.layout == 0) {
      content = buildListContent();
    } else {
      content = buildGridContent();
    }

    auto scroll = ui::scrollView(
        {
            .orientation = ScrollOrientation::Vertical,
            .viewportPaddingH = Style::spaceSm,
            .viewportPaddingV = Style::spaceSm,
            .fillWidth = true,
            .fillHeight = true,
            .flexGrow = 1.0F,
        }
    );
    scroll->content()->setAlign(FlexAlign::Stretch);
    scroll->content()->addChild(std::move(content));

    auto toolbar = ui::row(
        {.align = FlexAlign::Center, .gap = Style::spaceSm, .paddingH = Style::spaceMd, .fillWidth = true,
         .height = kToolbarHeight},
        ui::label(
            {
                .out = &m_count,
                .text = m_notice.empty() ? std::to_string(m_apps.size()) + " 个已安装" : m_notice,
                .fontSize = Style::fontSizeCaption,
                .color = colorSpecFromRole(
                    m_notice.empty() ? ColorRole::OnSurfaceVariant : ColorRole::Error
                ),
                .maxLines = 1,
                .ellipsize = TextEllipsize::End,
            }
        ),
        ui::spacer(),
        ui::button(
            {
                .glyph = "refresh",
                .glyphSize = Style::baseGlyphSize,
                .controlHeight = Style::controlHeightSm,
                .variant = ButtonVariant::Ghost,
                .tooltip = "刷新列表",
                .width = Style::controlHeightSm,
                .onClick = [this] { refreshManager("列表已刷新"); },
            }
        ),
        ui::button(
            {
                .glyph = "folder-open",
                .glyphSize = Style::baseGlyphSize,
                .controlHeight = Style::controlHeightSm,
                .variant = ButtonVariant::Ghost,
                .tooltip = "打开安装目录",
                .width = Style::controlHeightSm,
                .onClick = [this] { openAppsDir(); },
            }
        ),
        ui::segmented(
            {
                .options = layoutOptions(),
                .selectedIndex = static_cast<std::size_t>(m_config.layout),
                .fontSize = Style::baseGlyphSize,
                .compact = true,
                .surfaceRole = ColorRole::SurfaceContainerHigh,
                .onChange = [this](std::size_t index) {
                  m_config.layout = static_cast<int>(index);
                  saveConfig(m_config);
                  m_pendingRefresh = true;
                  m_surface->requestLayout();
                },
            }
        ),
        ui::button(
            {
                .glyph = "settings",
                .glyphSize = Style::baseGlyphSize,
                .controlHeight = Style::controlHeightSm,
                .variant = ButtonVariant::Ghost,
                .tooltip = "设置",
                .width = Style::controlHeightSm,
                .onClick = [this] {
                  m_settingsView = true;
                  m_settingsPage = 0;
                  m_pendingRefresh = true;
                  m_surface->requestLayout();
                },
            }
        )
    );

    auto body = roundedBody();
    if (m_confirmUninstall.has_value()) {
      auto confirm = ui::row(
          {
              .align = FlexAlign::Center,
              .gap = Style::spaceSm,
              .paddingV = Style::spaceSm,
              .paddingH = Style::spaceMd,
              .fill = colorSpecFromRole(ColorRole::SurfaceContainer),
              .radius = Style::radiusMd,
              .fillWidth = true,
          },
          ui::label(
              {
                  .text = "将「" + m_confirmUninstall->name + "」移到回收站？",
                  .fontSize = Style::fontSizeBody,
                  .color = colorSpecFromRole(ColorRole::OnSurface),
                  .maxLines = 1,
                  .ellipsize = TextEllipsize::End,
                  .flexGrow = 1.0F,
              }
          ),
          ui::button(
              {
                  .text = "取消",
                  .controlHeight = Style::controlHeightSm,
                  .variant = ButtonVariant::Default,
                  .onClick = [this] { cancelUninstall(); },
              }
          ),
          ui::button(
              {
                  .text = "移到回收站",
                  .controlHeight = Style::controlHeightSm,
                  .variant = ButtonVariant::Destructive,
                  .onClick = [this] {
                    if (m_confirmUninstall.has_value()) {
                      uninstallApp(*m_confirmUninstall);
                    }
                  },
              }
          )
      );
      body->addChild(ui::column({.padding = Style::spaceSm, .fillWidth = true}, std::move(confirm)));
    }
    body->addChild(std::move(scroll));

    auto root = ui::column(
        {
            .align = FlexAlign::Stretch,
            .padding = Style::spaceSm,
            .fill = colorSpecFromRole(ColorRole::SurfaceContainerLow, m_config.opacity),
            .fillWidth = true,
            .clipChildren = true,
        }
    );
    if (!m_decoration.serverSide()) {
      root->addChild(windowStrip(nullptr, windowTitle("package", "AppImage"), false));
    }
    root->addChild(std::move(toolbar));
    root->addChild(std::move(body));
    m_root = std::move(root);
  }

  std::unique_ptr<Node> navButton(const std::string& text, const std::string& glyph, int page) {
    return ui::button(
        {
            .text = text,
            .glyph = glyph,
            .fontSize = Style::fontSizeCaption,
            .glyphSize = Style::baseGlyphSize,
            .controlHeight = Style::controlHeightSm,
            .selected = m_settingsPage == page,
            .contentAlign = ButtonContentAlign::Start,
            .variant = m_settingsPage == page ? ButtonVariant::TabActive : ButtonVariant::Tab,
            .paddingH = Style::spaceSm,
            .gap = Style::spaceSm,
            .width = 168.0F,
            .onClick = [this, page] {
              m_settingsPage = page;
              m_pendingRefresh = true;
              m_surface->requestLayout();
            },
        }
    );
  }

  std::vector<std::string> fontOptions() {
    if (m_fontFamilies.empty()) {
      m_fontFamilies = systemFontFamilies();
    }
    std::vector<std::string> options;
    options.emplace_back("系统默认");
    options.insert(options.end(), m_fontFamilies.begin(), m_fontFamilies.end());
    return options;
  }

  std::size_t fontSelection() const {
    for (std::size_t index = 0; index < m_fontFamilies.size(); ++index) {
      if (m_fontFamilies[index] == m_config.fontFamily) {
        return index + 1;
      }
    }
    return 0;
  }

  void buildSettingsUi() {
    if (m_installDirEdit.empty()) {
      m_installDirEdit = m_config.installDir;
    }

    auto nav = ui::column({.align = FlexAlign::Stretch, .gap = Style::spaceXs, .width = 168.0F});
    nav->addChild(navButton("外观", "palette", 0));
    nav->addChild(navButton("视图", "layout-grid", 1));
    nav->addChild(navButton("行为", "adjustments-horizontal", 2));

    std::unique_ptr<Node> page;
    if (m_settingsPage == 0) {
      char opacityText[16];
      std::snprintf(opacityText, sizeof(opacityText), "%.0f%%", m_config.opacity * 100.0);
      char radiusText[16];
      std::snprintf(radiusText, sizeof(radiusText), "%.0f%%", m_config.cornerRadiusScale * 100.0);
      char uiScaleText[16];
      std::snprintf(uiScaleText, sizeof(uiScaleText), "%.0f%%", m_config.uiScale * 100.0);

      page = ui::column(
          {.align = FlexAlign::Stretch, .gap = Style::spaceSm, .fillWidth = true},
          settingsCard(
              "文字",
              ui::column(
                  {.align = FlexAlign::Stretch, .gap = Style::spaceSm},
                  settingsRow(
                      "字体", "界面使用的字体，和 Noctalia 一样跟随系统字体列表",
                      ui::select(
                          {
                              .options = fontOptions(),
                              .selectedIndex = fontSelection(),
                              .width = 180.0F,
                              .onSelectionChanged = [this](std::size_t index, std::string_view) {
                                m_config.fontFamily = index == 0 ? std::string() : m_fontFamilies[index - 1];
                                saveConfig(m_config);
                                if (m_renderer != nullptr) {
                                  m_renderer->setTextFontFamily(
                                      m_config.fontFamily.empty() ? text::resolveFontFamily("") : m_config.fontFamily
                                  );
                                }
                                m_pendingRefresh = true;
                                m_surface->requestLayout();
                              },
                          }
                      )
                  ),
                  settingsRow(
                      "字体缩放", "缩放全部文字大小，界面布局随之调整",
                      sliderWithValue(
                          ui::slider(
                              {
                                  .minValue = 0.8,
                                  .maxValue = 1.5,
                                  .step = 0.05,
                                  .value = m_config.uiScale,
                                  .flexGrow = 1.0F,
                                  .onValueChanged = [this](double value) {
                                    m_config.uiScale = static_cast<float>(value);
                                    if (m_scaleValue != nullptr) {
                                      char text[16];
                                      std::snprintf(text, sizeof(text), "%.0f%%", m_config.uiScale * 100.0);
                                      m_scaleValue->setText(text);
                                    }
                                  },
                                  .onDragEnd = [this] {
                                    saveConfig(m_config);
                                    applyTextScale();
                                    m_pendingRefresh = true;
                                    m_surface->requestLayout();
                                  },
                              }
                          ),
                          &m_scaleValue, uiScaleText
                      )
                  )
              )
          ),
          settingsCard(
              "主题",
              ui::column(
                  {.align = FlexAlign::Stretch, .gap = Style::spaceSm},
                  settingsRow(
                      "配色方案", "自动跟随 Noctalia 当前主题，或固定深色/浅色",
                      ui::select(
                          {
                              .options = std::vector<std::string>{"自动", "深色", "浅色"},
                              .selectedIndex = static_cast<std::size_t>(m_config.scheme),
                              .width = 180.0F,
                              .onSelectionChanged = [this](std::size_t index, std::string_view) {
                                m_config.scheme = static_cast<int>(index);
                                saveConfig(m_config);
                                setPalette(noctaliaPalette(m_config.scheme));
                                m_pendingRefresh = true;
                                m_surface->requestLayout();
                              },
                          }
                      )
                  )
              )
          ),
          settingsCard(
              "窗口",
              ui::column(
                  {.align = FlexAlign::Stretch, .gap = Style::spaceSm},
                  settingsRow(
                      "系统标题栏和边框", "由合成器绘制窗口框，和 Noctalia 一样",
                      ui::row(
                          {.justify = FlexJustify::End, .width = 180.0F},
                          ui::toggle(
                              {
                                  .checked = m_config.useSSD,
                                  .onChange = [this](bool value) {
                                    m_config.useSSD = value;
                                    saveConfig(m_config);
                                    if (m_surface != nullptr) {
                                      m_decoration.apply(
                                          m_surface->xdgToplevel(),
                                          value ? DecorationManager::Mode::ServerSide
                                                : DecorationManager::Mode::ClientSide
                                      );
                                    }
                                    m_pendingRefresh = true;
                                    m_surface->requestLayout();
                                  },
                              }
                          )
                      )
                  ),
                  settingsRow(
                      "背景透明度", "只影响窗口背景颜色，内容保持不透明",
                      sliderWithValue(
                          ui::slider(
                              {
                                  .minValue = 0.5,
                                  .maxValue = 1.0,
                                  .step = 0.05,
                                  .value = m_config.opacity,
                                  .flexGrow = 1.0F,
                                  .onValueChanged = [this](double value) {
                                    m_config.opacity = static_cast<float>(value);
                                    if (m_rootFlex != nullptr) {
                                      m_rootFlex->setFill(colorSpecFromRole(
                                          m_settingsView ? ColorRole::Surface : ColorRole::SurfaceContainerLow,
                                          m_config.opacity
                                      ));
                                    }
                                    if (m_body != nullptr) {
                                      m_body->setFill(colorSpecFromRole(ColorRole::Surface, m_config.opacity));
                                    }
                                    m_surface->setOpaque(m_config.opacity >= 1.0F);
                                    if (m_opacityValue != nullptr) {
                                      char text[16];
                                      std::snprintf(text, sizeof(text), "%.0f%%", m_config.opacity * 100.0);
                                      m_opacityValue->setText(text);
                                    }
                                    m_surface->requestRedraw();
                                  },
                                  .onDragEnd = [this] { saveConfig(m_config); },
                              }
                          ),
                          &m_opacityValue, opacityText
                      )
                  ),
                  settingsRow(
                      "窗口圆角", "缩放所有控件的圆角，和 Noctalia 的设置一致",
                      sliderWithValue(
                          ui::slider(
                              {
                                  .minValue = 0.0,
                                  .maxValue = 2.0,
                                  .step = 0.1,
                                  .value = m_config.cornerRadiusScale,
                                  .flexGrow = 1.0F,
                                  .onValueChanged = [this](double value) {
                                    m_config.cornerRadiusScale = static_cast<float>(value);
                                    Style::setCornerRadiusScale(m_config.cornerRadiusScale);
                                    if (m_radiusValue != nullptr) {
                                      char text[16];
                                      std::snprintf(text, sizeof(text), "%.0f%%", m_config.cornerRadiusScale * 100.0);
                                      m_radiusValue->setText(text);
                                    }
                                    m_surface->requestRedraw();
                                  },
                                  .onDragEnd = [this] { saveConfig(m_config); },
                              }
                          ),
                          &m_radiusValue, radiusText
                      )
                  ),
                  settingsRow(
                      "显示边框", "给卡片、按钮和输入框描边",
                      ui::row(
                          {.justify = FlexJustify::End, .width = 180.0F},
                          ui::toggle(
                              {
                                  .checked = m_config.showBorders,
                                  .onChange = [this](bool value) {
                                    m_config.showBorders = value;
                                    saveConfig(m_config);
                                    Style::setCardBordersEnabled(value);
                                    Style::setButtonBordersEnabled(value);
                                    Style::setInputBordersEnabled(value);
                                    Style::setPopupBordersEnabled(value);
                                    m_pendingRefresh = true;
                                    m_surface->requestLayout();
                                  },
                              }
                          )
                      )
                  ),
                  settingsRow(
                      "显示最小化按钮", "客户端标题栏上的最小化按钮",
                      ui::row(
                          {.justify = FlexJustify::End, .width = 180.0F},
                          ui::toggle(
                              {
                                  .checked = m_config.showMinimize,
                                  .onChange = [this](bool value) {
                                    m_config.showMinimize = value;
                                    saveConfig(m_config);
                                    m_pendingRefresh = true;
                                    m_surface->requestLayout();
                                  },
                              }
                          )
                      )
                  ),
                  settingsRow(
                      "显示最大化按钮", "客户端标题栏上的最大化按钮",
                      ui::row(
                          {.justify = FlexJustify::End, .width = 180.0F},
                          ui::toggle(
                              {
                                  .checked = m_config.showMaximize,
                                  .onChange = [this](bool value) {
                                    m_config.showMaximize = value;
                                    saveConfig(m_config);
                                    m_pendingRefresh = true;
                                    m_surface->requestLayout();
                                  },
                              }
                          )
                      )
                  ),
                  settingsRow(
                      "显示关闭按钮", "客户端标题栏上的关闭按钮",
                      ui::row(
                          {.justify = FlexJustify::End, .width = 180.0F},
                          ui::toggle(
                              {
                                  .checked = m_config.showClose,
                                  .onChange = [this](bool value) {
                                    m_config.showClose = value;
                                    saveConfig(m_config);
                                    m_pendingRefresh = true;
                                    m_surface->requestLayout();
                                  },
                              }
                          )
                      )
                  )
              )
          )
      );
    } else if (m_settingsPage == 1) {
      page = ui::column(
          {.align = FlexAlign::Stretch, .gap = Style::spaceSm, .fillWidth = true},
          settingsCard(
              "列表视图",
              ui::column(
                  {.align = FlexAlign::Stretch, .gap = Style::spaceSm},
                  settingsRow(
                      "图标大小", "列表中每个应用的图标尺寸",
                      ui::stepper(
                          {
                              .minValue = 16,
                              .maxValue = 64,
                              .step = 4,
                              .value = static_cast<int>(std::lround(m_config.listIconSize)),
                              .valueSuffix = " px",
                              .onValueChanged = [this](int value) {
                                m_config.listIconSize = static_cast<float>(value);
                                saveConfig(m_config);
                                m_pendingRefresh = true;
                                m_surface->requestLayout();
                              },
                          }
                      )
                  )
              )
          ),
          settingsCard(
              "网格视图",
              ui::column(
                  {.align = FlexAlign::Stretch, .gap = Style::spaceSm},
                  settingsRow(
                      "图标大小", "网格中每个应用的图标尺寸",
                      ui::stepper(
                          {
                              .minValue = 32,
                              .maxValue = 256,
                              .step = 16,
                              .value = static_cast<int>(std::lround(m_config.gridIconSize)),
                              .valueSuffix = " px",
                              .onValueChanged = [this](int value) {
                                m_config.gridIconSize = static_cast<float>(value);
                                saveConfig(m_config);
                                m_pendingRefresh = true;
                                m_surface->requestLayout();
                              },
                          }
                      )
                  )
              )
          )
      );
    } else {
      page = ui::column(
          {.align = FlexAlign::Stretch, .gap = Style::spaceSm, .fillWidth = true},
          settingsCard(
              "安装",
              ui::column(
                  {.align = FlexAlign::Stretch, .gap = Style::spaceSm},
                  settingsRow(
                      "安装目录", "AppImage 安装与列表扫描的位置",
                      ui::input(
                          {
                              .value = m_installDirEdit,
                              .placeholder = defaultAppsDir().string(),
                              .width = 320.0F,
                              .onChange = [this](const std::string& value) { m_installDirEdit = value; },
                              .onFocusLoss = [this] {
                                if (!m_installDirEdit.empty()) {
                                  m_config.installDir = m_installDirEdit;
                                  saveConfig(m_config);
                                  m_installer.setAppsDir(m_config.installDir);
                                }
                              },
                          }
                      )
                  ),
                  settingsRow(
                      "安装后自动运行", "安装完成后立即启动该应用",
                      ui::row(
                          {.justify = FlexJustify::End, .width = 180.0F},
                          ui::toggle(
                              {
                                  .checked = m_config.autoRun,
                                  .onChange = [this](bool value) {
                                    m_config.autoRun = value;
                                    saveConfig(m_config);
                                  },
                              }
                          )
                      )
                  )
              )
          ),
          settingsCard(
              "动画",
              ui::column(
                  {.align = FlexAlign::Stretch, .gap = Style::spaceSm},
                  settingsRow(
                      "减少动画", "关闭控件过渡和滚动动画",
                      ui::row(
                          {.justify = FlexJustify::End, .width = 180.0F},
                          ui::toggle(
                              {
                                  .checked = m_config.reduceAnimations,
                                  .onChange = [this](bool value) {
                                    m_config.reduceAnimations = value;
                                    saveConfig(m_config);
                                    MotionService::instance().setEnabled(!value);
                                  },
                              }
                          )
                      )
                  )
              )
          ),
          settingsCard(
              "目录",
              ui::column(
                  {.align = FlexAlign::Stretch, .gap = Style::spaceSm},
                  settingsRow(
                      "安装目录", "在文件管理器中打开当前安装目录",
                      ui::button(
                          {
                              .text = "打开",
                              .glyph = "folder-open",
                              .glyphSize = Style::baseGlyphSize,
                              .variant = ButtonVariant::Default,
                              .onClick = [this] { openAppsDir(); },
                          }
                      )
                  )
              )
          )
      );
    }

    auto scroll = ui::scrollView(
        {
            .state = &m_settingsScrollState,
            .orientation = ScrollOrientation::Vertical,
            .viewportPaddingH = Style::spaceXs,
            .viewportPaddingV = Style::spaceXs,
            .fillWidth = true,
            .fillHeight = true,
            .flexGrow = 1.0F,
        }
    );
    scroll->content()->setAlign(FlexAlign::Stretch);
    scroll->content()->setGap(Style::spaceLg);
    scroll->content()->addChild(std::move(page));

    auto back = ui::button(
        {
            .glyph = "arrow-left",
            .glyphSize = Style::baseGlyphSize,
            .controlHeight = Style::controlHeightSm,
            .variant = ButtonVariant::Ghost,
            .tooltip = "返回",
            .width = Style::controlHeightSm,
            .onClick = [this] {
              m_settingsView = false;
              m_pendingRefresh = true;
              m_surface->requestLayout();
            },
        }
    );
    auto title = ui::row(
        {.align = FlexAlign::Center, .gap = Style::spaceSm, .height = Style::controlHeightSm},
        ui::label(
            {
                .text = "设置",
                .fontSize = Style::fontSizeTitle,
                .fontWeight = FontWeight::SemiBold,
                .color = colorSpecFromRole(ColorRole::OnSurface),
                .configure = [](Label& label) { label.setHitTestVisible(false); },
            }
        )
    );

    std::unique_ptr<Node> header;
    if (m_decoration.serverSide()) {
      header = ui::row(
          {.align = FlexAlign::Center, .gap = Style::spaceSm, .fillWidth = true, .height = kStripHeight},
          std::move(back),
          std::move(title)
      );
    } else {
      header = windowStrip(std::move(back), std::move(title), false);
    }
    m_root = ui::column(
        {
            .align = FlexAlign::Stretch,
            .gap = Style::spaceSm,
            .padding = Style::spaceSm,
            .fill = colorSpecFromRole(ColorRole::Surface, m_config.opacity),
            .fillWidth = true,
            .clipChildren = true,
        },
        std::move(header),
        ui::separator({}),
        ui::row(
            {.align = FlexAlign::Stretch, .gap = Style::spaceMd, .fillWidth = true, .flexGrow = 1.0F},
            std::move(nav),
            ui::box({.fill = colorSpecFromRole(ColorRole::OutlineVariant), .width = Style::borderWidth}),
            std::move(scroll)
        )
    );
  }

  void buildInstallUi() {
    const bool installed = m_installed;
    auto iconTile = ui::column(
        {.align = FlexAlign::Center, .justify = FlexJustify::Center,
         .fill = colorSpecFromRole(ColorRole::SurfaceContainer), .radius = Style::radiusLg,
         .width = 64.0F, .height = 64.0F}
    );
    if (const auto icon_path = m_installer.previewIcon(*m_info); icon_path.has_value()) {
      auto icon = ui::image({.fit = ImageFit::Contain, .width = 48.0F, .height = 48.0F});
      auto& renderer = m_surface->renderTarget().renderer();
      icon->setSourceFile(renderer, icon_path->string());
      icon->setAsyncReadyCallback([this] { m_surface->requestRedraw(); });
      iconTile->addChild(std::move(icon));
    } else {
      iconTile->addChild(
          ui::glyph({.glyph = "package", .glyphSize = 32.0F, .color = colorSpecFromRole(ColorRole::Primary)})
      );
    }

    auto content = ui::row(
        {.align = FlexAlign::Center, .gap = Style::spaceMd, .fillWidth = true, .flexGrow = 1.0F},
        std::move(iconTile),
        ui::column(
            {.align = FlexAlign::Start, .gap = Style::spaceXs, .flexGrow = 1.0F},
            ui::label(
                {
                    .text = m_info->name,
                    .fontSize = Style::fontSizeBody,
                    .fontWeight = FontWeight::SemiBold,
                    .color = colorSpecFromRole(ColorRole::OnSurface),
                    .maxLines = 1,
                    .ellipsize = TextEllipsize::End,
                }
            ),
            ui::label(
                {
                    .text = m_path.value_or(""),
                    .fontSize = Style::fontSizeCaption,
                    .color = colorSpecFromRole(ColorRole::OnSurfaceVariant),
                    .maxLines = 1,
                    .ellipsize = TextEllipsize::End,
                }
            ),
            ui::label(
                {
                    .out = &m_status,
                    .text = installed ? "已安装。可替换现有版本，或保留两个版本同时存在。"
                                      : "将复制到 " + m_config.installDir +
                                            "，导出图标并创建带真实名称的桌面条目。",
                    .fontSize = Style::fontSizeCaption,
                    .color = colorSpecFromRole(ColorRole::OnSurfaceVariant),
                    .maxLines = 3,
                }
            )
        )
    );

    m_root = ui::column(
        {
            .align = FlexAlign::Stretch,
            .gap = Style::spaceMd,
            .padding = Style::spaceMd,
            .fill = colorSpecFromRole(ColorRole::Surface, m_config.opacity),
            .fillWidth = true,
            .clipChildren = true,
        },
        ui::row(
            {.align = FlexAlign::Center, .gap = Style::spaceSm, .fillWidth = true, .height = 24.0F},
            dragArea(
                ui::row(
                    {.align = FlexAlign::Center, .gap = Style::spaceSm, .height = 24.0F,
                     .flexGrow = 1.0F},
                    ui::glyph({.glyph = "download", .glyphSize = Style::baseGlyphSize,
                               .color = colorSpecFromRole(ColorRole::Primary)}),
                    ui::label(
                        {
                            .text = "安装 AppImage",
                            .fontSize = Style::fontSizeTitle,
                            .fontWeight = FontWeight::SemiBold,
                            .color = colorSpecFromRole(ColorRole::OnSurface),
                            .flexGrow = 1.0F,
                            .configure = [](Label& label) { label.setHitTestVisible(false); },
                        }
                    )
                ),
                24.0F
            ),
            ui::button(
                {
                    .glyph = "x",
                    .glyphSize = Style::baseGlyphSize,
                    .controlHeight = 24.0F,
                    .variant = ButtonVariant::Ghost,
                    .tooltip = "关闭",
                    .padding = Style::spaceXs,
                    .width = 24.0F,
                    .onClick = [this] { m_running = false; },
                }
            )
        ),
        ui::separator({}),
        std::move(content),
        ui::row(
            {.justify = FlexJustify::End, .gap = Style::spaceSm, .fillWidth = true},
            ui::button(
                {
                    .out = &m_cancel,
                    .text = "取消",
                    .variant = ButtonVariant::Default,
                    .minWidth = 88.0F,
                    .onClick = [this] { m_running = false; },
                }
            ),
            ui::button(
                {
                    .out = &m_keep,
                    .text = "同时保留",
                    .customPalette =
                        Button::ButtonPalette{
                            .borderWidth = 0.0F,
                            .normal =
                                {.bg = colorSpecFromRole(ColorRole::Secondary),
                                 .border = clearColorSpec(),
                                 .label = colorSpecFromRole(ColorRole::OnSecondary)},
                            .hover =
                                {.bg = colorSpecFromRole(ColorRole::Hover),
                                 .border = clearColorSpec(),
                                 .label = colorSpecFromRole(ColorRole::OnHover)},
                            .pressed =
                                {.bg = colorSpecFromRole(ColorRole::Primary),
                                 .border = clearColorSpec(),
                                 .label = colorSpecFromRole(ColorRole::OnPrimary)},
                            .disabled =
                                {.bg = colorSpecFromRole(ColorRole::Secondary, Style::disabledAlpha),
                                 .border = clearColorSpec(),
                                 .label = colorSpecFromRole(ColorRole::OnSecondary)},
                            .selected = std::nullopt,
                        },
                    .minWidth = 96.0F,
                    .onClick = [this] { install(InstallMode::KeepBoth); },
                }
            ),
            ui::button(
                {
                    .out = &m_install,
                    .text = installed ? "替换" : "安装",
                    .variant = ButtonVariant::Primary,
                    .minWidth = 96.0F,
                    .onClick = [this] { install(m_installed ? InstallMode::Replace : InstallMode::Install); },
                }
            ),
            ui::button(
                {
                    .out = &m_run,
                    .text = "运行",
                    .variant = ButtonVariant::Primary,
                    .minWidth = 96.0F,
                    .visible = false,
                    .onClick = [this] {
                      if (!m_installedApp.has_value()) {
                        return;
                      }
                      if (!m_installer.launch(*m_installedApp)) {
                        m_status->setText("启动失败");
                        return;
                      }
                      m_running = false;
                    },
                }
            )
        )
    );
    if (!installed) {
      m_keep->setVisible(false);
    }
  }

  void prepareFrame() {
    if (m_renderer == nullptr || m_surface == nullptr || m_root == nullptr) {
      return;
    }
    if (!m_renderer->makeCurrent(m_surface->renderTarget())) {
      return;
    }
    UiPhaseScope phase(UiPhase::Layout);
    if (m_pendingRefresh) {
      m_pendingRefresh = false;
      rebuildUi();
    }
    auto& renderer = m_surface->renderTarget().renderer();
    m_root->arrange(
        renderer, {0.0F, 0.0F, static_cast<float>(m_surface->width()), static_cast<float>(m_surface->height())}
    );
    updateTooltip(renderer);
  }

  void updateTooltip(Renderer& renderer) {
    if (m_tooltipNode == nullptr || m_root == nullptr) {
      return;
    }
    // luciole finds the tooltip owner by hit-testing the pointer every frame, so it
    // does not depend on hover state having been updated.
    InputArea* area = nullptr;
    for (Node* node = Node::hitTest(m_root.get(), m_pointerX, m_pointerY); node != nullptr; node = node->parent()) {
      if (auto* input = dynamic_cast<InputArea*>(node); input != nullptr && input->hasTooltip()) {
        area = input;
        break;
      }
      // Buttons keep their tooltip on an internal InputArea that is a sibling of the
      // hit label/glyph, so resolve it through the button when the hit chain reaches one.
      if (auto* button = dynamic_cast<Button*>(node);
          button != nullptr && button->inputArea() != nullptr && button->inputArea()->hasTooltip()) {
        area = button->inputArea();
        break;
      }
    }
    std::string text;
    std::vector<TooltipRow> rows;
    if (area != nullptr) {
      const auto content = area->tooltipContent();
      if (const auto* value = std::get_if<std::string>(&content); value != nullptr) {
        text = *value;
      } else if (const auto* row_list = std::get_if<std::vector<TooltipRow>>(&content); row_list != nullptr) {
        rows = *row_list;
      }
    }
    if (text.empty() && rows.empty()) {
      m_tooltipTarget = nullptr;
      m_tooltipVisible = false;
      m_tooltipNode->setVisible(false);
      return;
    }
    const auto now = std::chrono::steady_clock::now();
    if (area != m_tooltipTarget) {
      m_tooltipTarget = area;
      m_tooltipSince = now;
      m_tooltipVisible = false;
      m_tooltipNode->setVisible(false);
      return;
    }
    if (now - m_tooltipSince < std::chrono::milliseconds(500)) {
      m_tooltipVisible = false;
      m_tooltipNode->setVisible(false);
      return;
    }
    constexpr float kMaxTooltipWidth = 600.0F;
    const bool table_mode = !rows.empty();
    if (m_tooltipLabel != nullptr) {
      m_tooltipLabel->setVisible(!table_mode);
      m_tooltipLabel->setParticipatesInLayout(!table_mode);
      if (!table_mode) {
        m_tooltipLabel->setText(text);
        // Wrap inside the tooltip frame; without this the text measures and paints at its
        // natural width and spills out of the background box.
        m_tooltipLabel->setMaxWidth(kMaxTooltipWidth - 2.0F * Style::spaceSm);
      }
    }
    if (m_tooltipTable != nullptr) {
      m_tooltipTable->setVisible(table_mode);
      m_tooltipTable->setParticipatesInLayout(table_mode);
      if (table_mode) {
        m_tooltipTable->setMinWidth(kMaxTooltipWidth - 2.0F * Style::spaceSm);
        m_tooltipTable->setMaxWidth(kMaxTooltipWidth - 2.0F * Style::spaceSm);
        float key_width = 0.0F;
        for (const auto& row : rows) {
          key_width = std::max(
              key_width, renderer.measureText(row.key, Style::fontSizeCaption).width
          );
        }
        key_width = std::min(key_width, 120.0F);
        for (std::size_t index = 0; index < m_tooltipKeys.size(); ++index) {
          const bool visible = index < rows.size();
          // Hide the whole row, otherwise empty rows still contribute the table gap.
          m_tooltipRows[index]->setVisible(visible);
          m_tooltipRows[index]->setParticipatesInLayout(visible);
          m_tooltipKeys[index]->setVisible(visible);
          m_tooltipKeys[index]->setParticipatesInLayout(visible);
          m_tooltipValues[index]->setVisible(visible);
          m_tooltipValues[index]->setParticipatesInLayout(visible);
          if (visible) {
            m_tooltipKeys[index]->setText(rows[index].key);
            m_tooltipKeys[index]->setMinWidth(key_width);
            m_tooltipKeys[index]->setMaxWidth(key_width);
            m_tooltipValues[index]->setText(rows[index].value);
            m_tooltipValues[index]->setEllipsize(rows[index].valueEllipsize);
          }
        }
      }
    }
    const auto measured = m_tooltipNode->measure(
        renderer, LayoutConstraints{.maxWidth = kMaxTooltipWidth, .hasMaxWidth = true}
    );
    const float width = std::min(measured.width, kMaxTooltipWidth);
    const float height = measured.height;
    float anchor_x = 0.0F;
    float anchor_y = 0.0F;
    Node::absolutePosition(area, anchor_x, anchor_y);
    float root_x = 0.0F;
    float root_y = 0.0F;
    Node::absolutePosition(m_root.get(), root_x, root_y);
    anchor_x -= root_x;
    anchor_y -= root_y;
    const auto surface_width = static_cast<float>(m_surface->width());
    const auto surface_height = static_cast<float>(m_surface->height());
    float x = anchor_x + (area->width() - width) * 0.5F;
    float y = anchor_y + area->height() + 2.0F;
    if (y + height > surface_height - Style::spaceSm) {
      y = anchor_y - height - 2.0F;
    }
    x = std::clamp(x, Style::spaceSm, std::max(Style::spaceSm, surface_width - width - Style::spaceSm));
    y = std::clamp(y, Style::spaceSm, std::max(Style::spaceSm, surface_height - height - Style::spaceSm));
    m_tooltipNode->setPosition(x, y);
    m_tooltipNode->arrange(renderer, {x, y, width, height});
    m_tooltipNode->setVisible(true);
    m_tooltipVisible = true;
  }

  void pollPalette() {
    if (!m_notice.empty() && m_noticeDeadline != std::chrono::steady_clock::time_point{} &&
        std::chrono::steady_clock::now() >= m_noticeDeadline) {
      m_notice.clear();
      m_noticeDeadline = {};
      m_pendingRefresh = true;
      m_surface->requestRedraw();
    }

    // The applications directory can change behind the window (installs, removals
    // from a file manager); refresh the list when it does.
    std::error_code dir_error;
    const auto apps_mtime = std::filesystem::last_write_time(m_installer.appsDir(), dir_error);
    if (!dir_error) {
      if (m_appsDirMtime != std::filesystem::file_time_type{} && apps_mtime != m_appsDirMtime) {
        m_pendingRefresh = true;
        m_surface->requestRedraw();
      }
      m_appsDirMtime = apps_mtime;
    }

    std::error_code error;
    const auto mtime = std::filesystem::last_write_time(colorsPath(), error);
    if (error) {
      return;
    }
    if (m_paletteMtime == std::filesystem::file_time_type{} || mtime == m_paletteMtime) {
      m_paletteMtime = mtime;
      return;
    }
    m_paletteMtime = mtime;
    setPalette(noctaliaPalette(m_config.scheme));
    m_pendingRefresh = true;
    m_surface->requestLayout();
    m_surface->requestRedraw();
  }

  bool insideDragArea(const InputArea* area) const {
    for (const Node* node = area; node != nullptr; node = node->parent()) {
      if (node == m_dragArea) {
        return true;
      }
    }
    return false;
  }

  void keyboardEvent(const KeyboardEvent& event) {
    if (m_dropdown != nullptr && m_dropdown->isSelectDropdownOpen()) {
      m_dropdown->onKeyboardEvent(event);
      m_surface->requestRedraw();
      return;
    }
    if (event.pressed && !event.preedit && event.sym == XKB_KEY_Escape) {
      m_running = false;
      return;
    }
    if (m_dispatcher) {
      m_dispatcher->keyEvent(event.sym, event.utf32, event.modifiers, event.pressed, event.preedit);
    }
    if (m_surface) {
      m_surface->requestRedraw();
    }
  }

  void pointerEvent(const PointerEvent& event) {
    if (!m_surface || !m_dispatcher) {
      return;
    }
    if (m_dropdown != nullptr && m_dropdown->isSelectDropdownOpen()) {
      if (m_dropdown->onPointerEvent(event)) {
        m_surface->requestRedraw();
        return;
      }
      if (event.type == PointerEvent::Type::Button && event.pressed) {
        // Like a native select: a press outside only closes the dropdown.
        m_dropdown->closeSelectDropdown();
        m_surface->requestRedraw();
      }
      return;
    }
    if (event.surface != m_surface->wlSurface()) {
      return;
    }
    const auto x = static_cast<float>(event.sx);
    const auto y = static_cast<float>(event.sy);
    m_pointerX = x;
    m_pointerY = y;
    m_pointerInside = event.type != PointerEvent::Type::Leave;
    // The strip is the window's drag handle; a double press on empty strip space maximises.
    if (event.type == PointerEvent::Type::Button && event.pressed && event.button == kBtnLeft &&
        y < kStripHeight && insideDragArea(m_dispatcher->hoveredArea())) {
      if (m_lastStripPress != 0 && event.time - m_lastStripPress < 400) {
        m_lastStripPress = 0;
        m_surface->toggleMaximized();
      } else {
        m_lastStripPress = event.time;
        m_surface->beginMove(event.serial);
      }
      return;
    }
    switch (event.type) {
    case PointerEvent::Type::Enter:
      m_dispatcher->pointerEnter(x, y, event.serial);
      break;
    case PointerEvent::Type::Leave:
      m_dispatcher->pointerLeave();
      break;
    case PointerEvent::Type::Motion:
      m_dispatcher->pointerMotion(x, y, event.serial);
      break;
    case PointerEvent::Type::Button:
      m_dispatcher->pointerButton(x, y, event.button, event.pressed, event.serial, event.time, event.touch);
      break;
    case PointerEvent::Type::Axis:
      m_dispatcher->pointerAxis(
          x, y, event.axis, event.axisSource, event.axisValue, event.axisDiscrete, event.axisValue120, event.axisLines,
          event.axisGestureSerial
      );
      break;
    }
    m_surface->requestRedraw();
  }

  void install(InstallMode mode) {
    const auto result = m_installer.install(*m_info, mode);
    if (result.ok) {
      InstalledApp app;
      app.name = m_info->name;
      app.slug = result.installedAppImage.stem().string();
      app.appimagePath = result.installedAppImage;
      app.desktopPath = result.installedDesktop;
      m_installedApp = app;
      m_status->setText(
          "已安装：" + result.installedAppImage.filename().string() + "\n桌面条目：" +
          result.installedDesktop.filename().string()
      );
      m_install->setVisible(false);
      m_keep->setVisible(false);
      m_cancel->setText("关闭");
      if (m_run != nullptr) {
        m_run->setVisible(true);
      }
      if (m_config.autoRun) {
        m_installer.launch(app);
      }
    } else {
      m_status->setText("安装失败：" + result.message);
    }
    m_surface->requestLayout();
    m_surface->requestRedraw();
  }

  void launchApp(const InstalledApp& app) {
    if (!m_installer.launch(app) && m_count != nullptr) {
      m_count->setText("启动失败");
      m_surface->requestRedraw();
    }
  }

  std::optional<std::string> m_path;
  AppConfig m_config;
  Installer m_installer;
  std::optional<AppImageInfo> m_info;
  std::vector<InstalledApp> m_apps;
  bool m_installed = false;
  bool m_pendingRefresh = false;
  bool m_settingsView = false;
  std::optional<InstalledApp> m_confirmUninstall;
  std::string m_selectedSlug;
  std::string m_lastClickSlug;
  std::uint32_t m_lastClickTime = 0;
  std::string m_notice;
  std::chrono::steady_clock::time_point m_noticeDeadline{};
  bool m_running = true;
  int m_settingsPage = 0;
  std::uint32_t m_lastStripPress = 0;
  std::string m_installDirEdit;
  RenderContext* m_renderer = nullptr;
  DecorationManager m_decoration;
  WaylandConnection* m_connection = nullptr;
  std::unique_ptr<SelectDropdownPopup> m_dropdown;
  Node* m_tooltipNode = nullptr;
  Label* m_tooltipLabel = nullptr;
  const InputArea* m_tooltipTarget = nullptr;
  bool m_tooltipVisible = false;
  bool m_pointerInside = false;
  Flex* m_tooltipTable = nullptr;
  std::vector<Flex*> m_tooltipRows;
  std::vector<Label*> m_tooltipKeys;
  std::vector<Label*> m_tooltipValues;
  std::chrono::steady_clock::time_point m_tooltipSince{};
  ScrollViewState m_settingsScrollState{};
  std::vector<std::string> m_fontFamilies;
  float m_pointerX = 0.0F;
  float m_pointerY = 0.0F;
  Flex* m_rootFlex = nullptr;
  Flex* m_body = nullptr;
  InputArea* m_dragArea = nullptr;
  std::unique_ptr<ToplevelSurface> m_surface;
  std::unique_ptr<InputDispatcher> m_dispatcher;
  std::unique_ptr<Node> m_root;
  Label* m_status = nullptr;
  Button* m_install = nullptr;
  Button* m_keep = nullptr;
  Button* m_cancel = nullptr;
  Button* m_run = nullptr;
  std::optional<InstalledApp> m_installedApp;
  Label* m_count = nullptr;
  Label* m_opacityValue = nullptr;
  Label* m_radiusValue = nullptr;
  Label* m_scaleValue = nullptr;
  std::filesystem::file_time_type m_paletteMtime{};
  std::filesystem::file_time_type m_appsDirMtime{};
};

} // namespace

int runApplication(const std::optional<std::string>& appimagePath) {
  Application application(appimagePath);
  return application.run();
}

} // namespace aim
