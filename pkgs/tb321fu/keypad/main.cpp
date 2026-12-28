#include <wayland-client.h>
// wlr-layer-shell's generated C header uses `namespace` as a parameter name.
#define namespace namespace_
#include "wlr-layer-shell-unstable-v1-client-protocol.h"
#undef namespace
#include <gio/gio.h>
#include <json-glib/json-glib.h>
#include <cairo.h>
#include <pango/pangocairo.h>
#include <pango/pango-fontmap.h>
#include <fontconfig/fontconfig.h>
#include <ft2build.h>
#include FT_FREETYPE_H

#include <linux/input-event-codes.h>
#include <linux/uinput.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <fcntl.h>
#include <unistd.h>

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cctype>
#include <cstring>
#include <fstream>
#include <limits>
#include <map>
#include <optional>
#include <sstream>
#include <string>
#include <string_view>
#include <unordered_map>
#include <vector>

namespace {

  constexpr double kGap = 5.0;
  constexpr double kRootGap = 4.0;
  constexpr double kKeyHeight = 48.0;
  constexpr double kPadding = 14.0;
  constexpr double kPanelHeight = 336.0;
  constexpr double kLayerMargin = 8.0;
  constexpr double kReserveZone = 336.0;
  constexpr double kPanelRadius = 13.0;
  constexpr double kKeyRadius = 8.0;
  constexpr double kKeyboardBackgroundOpacity = 1.0;
  constexpr double kKeyOpacity = 1.0;
  constexpr double kPanelBorderWidth = 1.0;
  constexpr double kKeyBorderWidth = 1.0;
  constexpr double kFontSize = 14.0;
  constexpr double kIconSize = 22.0;

  struct Rgba {
    double r = 0.0;
    double g = 0.0;
    double b = 0.0;
    double a = 1.0;
  };

  struct Palette {
    Rgba surface;
    Rgba surfaceVariant;
    Rgba onSurface;
    Rgba primary;
    Rgba onPrimary;
  };

  struct Settings {
    std::string transparencyMode = "glass";
    bool panelBorders = true;
    double panelBorderWidth = 1.0;
    std::string panelBorderColor = "outline_variant";
    double cornerRadiusScale = 1.0;
    std::string fontFamily = "Sans";
    std::string barPosition = "left";
    double barThickness = 49.0;
    bool barReserveSpace = true;
    double barMarginEdge = 8.0;
    double barMarginOpposite = 0.0;
    bool animationEnabled = true;
    double animationSpeed = 1.0;
  };

  enum class Action {
    None,
    Shift,
    Caps,
    Ctrl,
    Alt,
    Super,
    Page,
    Ime,
    Hide,
    Reserve,
  };

  enum class Page {
    Letters,
    Digits,
    Symbols,
  };

  struct KeyDef {
    std::string label;
    std::string shiftLabel;
    std::string icon;
    int code = -1;
    double grow = 1.0;
    bool alpha = false;
    bool useShift = false;
    bool shift = false;
    bool nav = false;
    bool control = false;
    bool function = false;
    Action action = Action::None;
    Page target = Page::Letters;
  };

  struct Rows {
    std::vector<KeyDef> function;
    std::vector<std::vector<KeyDef>> letters;
    std::vector<std::vector<KeyDef>> digits;
    std::vector<std::vector<KeyDef>> symbols;
  };

  struct KeyRect {
    const KeyDef* key = nullptr;
    double x = 0.0;
    double y = 0.0;
    double w = 0.0;
    double h = 0.0;

    bool contains(double px, double py) const {
      return px >= x && px <= x + w && py >= y && py <= y + h;
    }
  };

  struct HeldKey {
    int code = 0;
    std::vector<int> modifiers;
  };

  struct ShmBuffer {
    wl_buffer* buffer = nullptr;
    void* data = nullptr;
    size_t size = 0;
    int width = 0;
    int height = 0;
    int stride = 0;
    int scale = 0;
    bool busy = false;
  };

  struct KeyStyle {
    Rgba background;
    Rgba normalFill;
    Rgba normalText;
    Rgba normalPressedFill;
    Rgba functionFill;
    Rgba functionText;
    Rgba functionPressedFill;
    Rgba normalPressedText;
    Rgba functionPressedText;
    Rgba selectedFill;
    Rgba selectedText;
    Rgba panelBorder;
    Rgba keyBorder;
    double panelBorderWidth = 1.0;
    double keyBorderWidth = 0.0;
    double keyboardOpacity = 1.0;
    double keyOpacity = 1.0;
    double panelRadius = 12.0;
    double keyRadius = 8.0;
    double fontSize = 14.0;
    double iconSize = 22.0;
    std::string fontFamily = "Sans";
    bool bitmapFont = false;
    bool bitmapIcons = false;
    int fontWeight = 400;
  };

  struct KeyColorOverride {
    std::optional<Rgba> background;
    std::optional<Rgba> text;
    std::optional<Rgba> pressedBackground;
    std::optional<Rgba> pressedText;
    std::optional<Rgba> selectedBackground;
    std::optional<Rgba> selectedText;
    std::optional<Rgba> borderColor;
    std::optional<double> borderWidth;
  };

  struct State {
    GApplication* app = nullptr;
    wl_display* display = nullptr;
    wl_registry* registry = nullptr;
    wl_compositor* compositor = nullptr;
    wl_shm* shm = nullptr;
    zwlr_layer_shell_v1* layerShell = nullptr;
    wl_seat* seat = nullptr;
    wl_pointer* pointer = nullptr;
    wl_touch* touch = nullptr;
    wl_output* output = nullptr;
    wl_surface* surface = nullptr;
    zwlr_layer_surface_v1* layerSurface = nullptr;
    guint waylandWatchId = 0;
    int outputScale = 2;
    int surfaceWidth = 0;
    int surfaceHeight = 0;
    ShmBuffer buffers[2];
    bool buffersCreated = false;
    bool visible = false;
    bool pendingRedraw = false;
    bool pointerDown = false;
    double pointerX = 0.0;
    double pointerY = 0.0;
    int activeTouchId = -1;
    double touchX = 0.0;
    double touchY = 0.0;

    GFileMonitor* colorsMonitor = nullptr;
    GFileMonitor* settingsMonitor = nullptr;
    GFileMonitor* styleMonitor = nullptr;
    guint reloadSource = 0;

    Page page = Page::Letters;
    bool shift = false;
    bool caps = false;
    bool ctrl = false;
    bool alt = false;
    bool super = false;
    bool reserve = true;

    const KeyDef* pressedKey = nullptr;
    std::optional<HeldKey> held;
    int uinputFd = -1;
    bool uinputTried = false;

    bool hasOverlay = false;
    bool overlayKnown = false;
    bool hasFullscreen = false;
    bool fullscreenKnown = false;
    double animProgress = 1.0;

    GSubprocess* layerSubprocess = nullptr;
    GDataInputStream* layerStream = nullptr;
    guint layerRetrySource = 0;
  };

  State gState;
  Settings gSettings;
  Palette gPalette;
  KeyStyle gKeyStyle;
  std::unordered_map<std::string, KeyColorOverride> gKeyOverrides;
  std::map<std::string, std::string> gToml;
  Rows gRows;

  struct CachedText {
    PangoLayout* layout = nullptr;
    int width = 0;
    int height = 0;
  };

  struct CachedBitmap {
    cairo_surface_t* mask = nullptr;
    int width = 0;
    int height = 0;
  };
  PangoContext* gPangoContext = nullptr;
  PangoContext* gBitmapContext = nullptr;
  std::unordered_map<std::string, CachedText> gTextCache;
  std::unordered_map<std::string, CachedText> gIconCache;
  std::unordered_map<std::string, CachedBitmap> gBitmapCache;
  std::vector<int> gBitmapStrikes;
  std::string gBitmapStrikeFamily;
  bool gBitmapBoldAvailable = false;
  bool gIconFontLoaded = false;
  bool gIconFontLoadAttempted = false;
  std::vector<KeyRect> gCachedRects;
  double gCachedRectsWidth = -1.0;
  Page gCachedRectsPage = Page::Letters;

  // ---------------------------------------------------------------------------
  // Small helpers
  // ---------------------------------------------------------------------------

  std::string trim(const std::string& value) {
    const auto first = value.find_first_not_of(" \t\r\n");
    if (first == std::string::npos) {
      return {};
    }
    const auto last = value.find_last_not_of(" \t\r\n");
    return value.substr(first, last - first + 1);
  }

  std::string upperAscii(std::string value) {
    for (char& c : value) {
      if (c >= 'a' && c <= 'z') {
        c = static_cast<char>(c - 'a' + 'A');
      }
    }
    return value;
  }

  double clampValue(double value, double low, double high) {
    return std::max(low, std::min(high, value));
  }

  double srgbChannelToLinear(double channel) {
    if (channel <= 0.04045) {
      return channel / 12.92;
    }
    return std::pow((channel + 0.055) / 1.055, 2.4);
  }

  double luminance(const Rgba& color) {
    return 0.2126 * srgbChannelToLinear(color.r) + 0.7152 * srgbChannelToLinear(color.g)
        + 0.0722 * srgbChannelToLinear(color.b);
  }


  Rgba mixColor(const Rgba& a, const Rgba& b, double t) {
    t = clampValue(t, 0.0, 1.0);
    return Rgba{
        a.r + (b.r - a.r) * t,
        a.g + (b.g - a.g) * t,
        a.b + (b.b - a.b) * t,
        a.a + (b.a - a.a) * t,
    };
  }

  bool parseCsvColor(const std::string& value, Rgba& out) {
    int r = 0;
    int g = 0;
    int b = 0;
    if (std::sscanf(value.c_str(), " %d , %d , %d", &r, &g, &b) != 3) {
      return false;
    }
    out = Rgba{r / 255.0, g / 255.0, b / 255.0, 1.0};
    return true;
  }


  std::string dataHome() {
    const char* env = g_getenv("XDG_DATA_HOME");
    if (env != nullptr && *env != '\0') {
      return env;
    }
    return std::string(g_get_home_dir()) + "/.local/share";
  }

  std::string stateHome() {
    const char* env = g_getenv("XDG_STATE_HOME");
    if (env != nullptr && *env != '\0') {
      return env;
    }
    return std::string(g_get_home_dir()) + "/.local/state";
  }

  std::string configHome() {
    const char* env = g_getenv("XDG_CONFIG_HOME");
    if (env != nullptr && *env != '\0') {
      return env;
    }
    return std::string(g_get_home_dir()) + "/.config";
  }

  std::string colorsPath() {
    return dataHome() + "/color-schemes/noctalia.colors";
  }

  std::string settingsPath() {
    return stateHome() + "/noctalia/settings.toml";
  }

  std::string reservePath() {
    return stateHome() + "/noctalia/tb321fu-keypad-reserve";
  }

  std::string stylePath() {
    return configHome() + "/tb321fu-keypad/style.css";
  }

  std::string readTextFile(const std::string& path) {
    gchar* data = nullptr;
    gsize length = 0;
    if (!g_file_get_contents(path.c_str(), &data, &length, nullptr)) {
      return {};
    }
    std::string content(data, length);
    g_free(data);
    return content;
  }

  // ---------------------------------------------------------------------------
  // Settings and palette loading
  // ---------------------------------------------------------------------------

  void loadColorScheme() {
    Palette palette{
        Rgba{19.0 / 255.0, 19.0 / 255.0, 20.0 / 255.0},
        Rgba{42.0 / 255.0, 42.0 / 255.0, 43.0 / 255.0},
        Rgba{229.0 / 255.0, 226.0 / 255.0, 226.0 / 255.0},
        Rgba{195.0 / 255.0, 198.0 / 255.0, 212.0 / 255.0},
        Rgba{44.0 / 255.0, 48.0 / 255.0, 59.0 / 255.0},
    };

    const std::string content = readTextFile(colorsPath());
    if (content.empty()) {
      gPalette = palette;
      return;
    }

    std::map<std::string, std::string> values;
    std::istringstream stream(content);
    std::string line;
    std::string section;
    while (std::getline(stream, line)) {
      line = trim(line);
      if (line.empty() || line[0] == '#') {
        continue;
      }
      if (line.front() == '[') {
        const auto end = line.find(']');
        if (end != std::string::npos) {
          section = trim(line.substr(1, end - 1));
        }
        continue;
      }
      const auto equals = line.find('=');
      if (equals == std::string::npos) {
        continue;
      }
      values[section + "." + trim(line.substr(0, equals))] = trim(line.substr(equals + 1));
    }

    auto apply = [&](const char* section, const char* key, Rgba& target) {
      const auto it = values.find(std::string(section) + "." + key);
      if (it == values.end()) {
        return;
      }
      Rgba parsed;
      if (parseCsvColor(it->second, parsed)) {
        target = parsed;
      }
    };

    apply("Colors:View", "BackgroundNormal", palette.surface);
    apply("Colors:Button", "BackgroundNormal", palette.surfaceVariant);
    apply("Colors:Window", "ForegroundNormal", palette.onSurface);
    apply("Colors:Selection", "BackgroundNormal", palette.primary);
    apply("Colors:Selection", "ForegroundNormal", palette.onPrimary);
    gPalette = palette;
  }

  void parseSettingsToml() {
    gToml.clear();
    const std::string content = readTextFile(settingsPath());
    if (content.empty()) {
      return;
    }

    std::istringstream stream(content);
    std::string line;
    std::string section;
    while (std::getline(stream, line)) {
      line = trim(line);
      if (line.empty() || line[0] == '#') {
        continue;
      }
      if (line.front() == '[') {
        const auto end = line.find(']');
        if (end != std::string::npos) {
          std::string name = line.substr(1, end - 1);
          if (!name.empty() && name.front() == '[') {
            name.erase(name.begin());
          }
          section = trim(name);
        }
        continue;
      }
      const auto equals = line.find('=');
      if (equals == std::string::npos) {
        continue;
      }
      std::string key = trim(line.substr(0, equals));
      std::string value = trim(line.substr(equals + 1));
      if (key.empty()) {
        continue;
      }
      // The keys this program reads never carry an inline comment. Strip one
      // outside quotes for values such as `mode = "glass" # comment`.
      bool inSingle = false;
      bool inDouble = false;
      for (std::size_t i = 0; i < value.size(); ++i) {
        const char c = value[i];
        if (c == '\'' && !inDouble) {
          inSingle = !inSingle;
        } else if (c == '"' && !inSingle) {
          inDouble = !inDouble;
        } else if (c == '#' && !inSingle && !inDouble) {
          value = trim(value.substr(0, i));
          break;
        }
      }
      gToml[section + "." + key] = value;
    }
  }

  std::string settingString(const std::string& key, const std::string& fallback) {
    const auto it = gToml.find(key);
    if (it == gToml.end()) {
      return fallback;
    }
    std::string value = trim(it->second);
    if (value.size() >= 2 && ((value.front() == '"' && value.back() == '"')
                              || (value.front() == '\'' && value.back() == '\''))) {
      value = value.substr(1, value.size() - 2);
    }
    return value;
  }

  bool settingBool(const std::string& key, bool fallback) {
    const auto it = gToml.find(key);
    if (it == gToml.end()) {
      return fallback;
    }
    const std::string value = trim(it->second);
    if (value == "true") {
      return true;
    }
    if (value == "false") {
      return false;
    }
    return fallback;
  }

  double settingDouble(const std::string& key, double fallback) {
    const auto it = gToml.find(key);
    if (it == gToml.end()) {
      return fallback;
    }
    const std::string value = trim(it->second);
    char* end = nullptr;
    const double parsed = g_ascii_strtod(value.c_str(), &end);
    if (end == nullptr || end == value.c_str() || *end != '\0') {
      return fallback;
    }
    return parsed;
  }

  void loadSettings() {
    parseSettingsToml();
    gSettings.transparencyMode = settingString("shell.panel.transparency_mode", "glass");
    gSettings.panelBorders = settingBool("shell.panel.borders", true);
    gSettings.panelBorderWidth = settingDouble("shell.panel.border_width", 1.0);
    gSettings.panelBorderColor = settingString("shell.panel.border_color", "outline_variant");
    gSettings.cornerRadiusScale = settingDouble("shell.corner_radius_scale", 1.0);
    gSettings.fontFamily = settingString("shell.font_family", "Sans");
    gSettings.barPosition = settingString("bar.default.position", "left");
    gSettings.barThickness = settingDouble("bar.default.thickness", 49.0);
    gSettings.barReserveSpace = settingBool("bar.default.reserve_space", true);
    gSettings.barMarginEdge = settingDouble("bar.default.margin_edge", 8.0);
    gSettings.barMarginOpposite = settingDouble("bar.default.margin_opposite_edge", 0.0);
    // Open/close is handled by UMBRIEL's [animation.layers] so the compositor
    // fades an unchanging surface instead of the client redrawing every frame.
    gSettings.animationEnabled = false;
    gSettings.animationSpeed = settingDouble("shell.animation.speed", 1.0);
    if (gSettings.animationSpeed <= 0.05) {
      gSettings.animationSpeed = 1.0;
    }
    if (gSettings.fontFamily.empty()) {
      gSettings.fontFamily = "Sans";
    }
  }


  void deriveKeyStyle() {
    gKeyOverrides.clear();
    // Match the old Noctalia keyboard plugin's button style:
    //   panel   = surface, panel transparency mode, outline_variant border
    //   keys    = surface + outline_variant outline (outline button variant)
    //   pressed/selected = primary / onPrimary
    // Keys intentionally share one fill; the outline separates them from the
    // panel and from each other, instead of the old two-fill Gboard scheme.
    const bool dark = luminance(gPalette.surface) < 0.5;
    const Rgba outlineVariant = mixColor(gPalette.surface, gPalette.onSurface, dark ? 0.28 : 0.28);
    const double panelAlpha = gSettings.transparencyMode == "glass" ? 0.55
        : (gSettings.transparencyMode == "soft" ? 0.80 : 1.0);

    // In dark themes this raises key brightness above the panel; in light
    // themes the same mix with onSurface lowers it, keeping contrast.
    const Rgba keySurface = mixColor(gPalette.surface, gPalette.onSurface, 0.14);
    gKeyStyle.background = gPalette.surface;
    gKeyStyle.background.a = kKeyboardBackgroundOpacity;
    gKeyStyle.normalFill = keySurface;
    gKeyStyle.functionFill = keySurface;
    gKeyStyle.normalText = gPalette.onSurface;
    gKeyStyle.functionText = gPalette.onSurface;
    gKeyStyle.normalPressedFill = gPalette.primary;
    gKeyStyle.functionPressedFill = gPalette.primary;

    gKeyStyle.selectedFill = gPalette.primary;
    gKeyStyle.selectedText = gPalette.onPrimary;
    gKeyStyle.normalPressedText = gKeyStyle.selectedText;
    gKeyStyle.functionPressedText = gKeyStyle.selectedText;

    gKeyStyle.panelBorderWidth = kPanelBorderWidth;
    gKeyStyle.panelBorder = outlineVariant;
    gKeyStyle.panelBorder.a = panelAlpha;
    gKeyStyle.keyBorderWidth = kKeyBorderWidth;
    gKeyStyle.keyBorder = outlineVariant;
    gKeyStyle.keyboardOpacity = 1.0;
    gKeyStyle.keyOpacity = kKeyOpacity;
    gKeyStyle.panelRadius = clampValue(kPanelRadius, 0.0, 64.0);
    gKeyStyle.keyRadius = kKeyRadius;
    gKeyStyle.fontSize = kFontSize;
    gKeyStyle.iconSize = kIconSize;
    gKeyStyle.fontFamily = gSettings.fontFamily;
    gKeyStyle.bitmapFont = false;
    gKeyStyle.bitmapIcons = false;
    gKeyStyle.fontWeight = 400;
  }

  bool parseCssColor(const std::string& raw, Rgba& out) {
    std::string value = trim(raw);
    if (value.empty()) {
      return false;
    }
    std::string lower = value;
    std::transform(lower.begin(), lower.end(), lower.begin(), [](unsigned char c) { return std::tolower(c); });

    auto role = [&](const std::string& name, Rgba& color) -> bool {
      if (name == "transparent" || name == "none") {
        color = Rgba{0.0, 0.0, 0.0, 0.0};
        return true;
      }
      if (name == "background" || name == "keyboard-background" || name == "surface-container") {
        color = gKeyStyle.background;
        return true;
      }
      if (name == "surface") {
        color = gPalette.surface;
        return true;
      }
      if (name == "surface-bright" || name == "key-background") {
        color = gKeyStyle.normalFill;
        return true;
      }
      if (name == "key-text" || name == "on-surface") {
        color = gPalette.onSurface;
        return true;
      }
      if (name == "key-pressed-background") {
        color = gKeyStyle.normalPressedFill;
        return true;
      }
      if (name == "key-function-background" || name == "secondary-container") {
        color = gKeyStyle.functionFill;
        return true;
      }
      if (name == "key-function-text" || name == "on-secondary-container") {
        color = gKeyStyle.functionText;
        return true;
      }
      if (name == "key-function-pressed-background") {
        color = gKeyStyle.functionPressedFill;
        return true;
      }
      if (name == "key-selected-background" || name == "primary") {
        color = gPalette.primary;
        return true;
      }
      if (name == "key-selected-text" || name == "on-primary") {
        color = gPalette.onPrimary;
        return true;
      }
      if (name == "outline") {
        color = mixColor(gPalette.surface, gPalette.onSurface, 0.28);
        return true;
      }
      return false;
    };

    if (role(lower, out)) {
      return true;
    }

    if (value[0] == '#') {
      std::string hex = value.substr(1);
      for (char& c : hex) {
        if (!std::isxdigit(static_cast<unsigned char>(c))) {
          return false;
        }
      }
      auto nibble = [](char c) -> double {
        if (c >= '0' && c <= '9') {
          return c - '0';
        }
        if (c >= 'a' && c <= 'f') {
          return c - 'a' + 10;
        }
        return c - 'A' + 10;
      };
      auto byte = [&](std::size_t index) -> double { return (nibble(hex[index]) * 16.0 + nibble(hex[index + 1])) / 255.0; };
      if (hex.size() == 3 || hex.size() == 4) {
        out = Rgba{nibble(hex[0]) * 17.0 / 255.0, nibble(hex[1]) * 17.0 / 255.0, nibble(hex[2]) * 17.0 / 255.0,
                   hex.size() == 4 ? nibble(hex[3]) * 17.0 / 255.0 : 1.0};
        return true;
      }
      if (hex.size() == 6 || hex.size() == 8) {
        out = Rgba{byte(0), byte(2), byte(4), hex.size() == 8 ? byte(6) : 1.0};
        return true;
      }
      return false;
    }

    if ((lower.rfind("rgb(", 0) == 0) || (lower.rfind("rgba(", 0) == 0)) {
      const auto open = value.find('(');
      const auto close = value.rfind(')');
      if (open == std::string::npos || close == std::string::npos || close <= open) {
        return false;
      }
      std::string inner = value.substr(open + 1, close - open - 1);
      double r = 0.0;
      double g = 0.0;
      double b = 0.0;
      double a = 1.0;
      const int count = std::sscanf(inner.c_str(), " %lf , %lf , %lf , %lf", &r, &g, &b, &a);
      if (count < 3) {
        return false;
      }
      out = Rgba{clampValue(r / 255.0, 0.0, 1.0), clampValue(g / 255.0, 0.0, 1.0), clampValue(b / 255.0, 0.0, 1.0),
                 clampValue(a, 0.0, 1.0)};
      return true;
    }

    return false;
  }

  double parseCssNumber(const std::string& raw, double fallback) {
    std::string value = trim(raw);
    if (value.empty()) {
      return fallback;
    }
    bool percent = false;
    if (value.back() == '%') {
      percent = true;
      value.pop_back();
    }
    char* end = nullptr;
    const double parsed = g_ascii_strtod(value.c_str(), &end);
    if (end == value.c_str()) {
      return fallback;
    }
    if (percent) {
      return parsed / 100.0;
    }
    return parsed;
  }

  void applyCssStyle(const std::string& content) {
    std::string text = content;
    while (true) {
      const auto start = text.find("/*");
      if (start == std::string::npos) {
        break;
      }
      const auto end = text.find("*/", start + 2);
      if (end == std::string::npos) {
        text.erase(start);
        break;
      }
      text.erase(start, end + 2 - start);
    }

    std::size_t pos = 0;
    while (true) {
      const auto nameMarker = text.find("--", pos);
      if (nameMarker == std::string::npos) {
        break;
      }
      const auto nameStart = nameMarker + 2;
      std::size_t nameEnd = nameStart;
      while (nameEnd < text.size()) {
        const unsigned char c = static_cast<unsigned char>(text[nameEnd]);
        if (!(std::isalnum(c) || c == '-' || c == '_')) {
          break;
        }
        ++nameEnd;
      }
      if (nameEnd == nameStart) {
        pos = nameEnd;
        continue;
      }
      const auto colon = text.find(':', nameEnd);
      if (colon == std::string::npos) {
        break;
      }
      if (!trim(text.substr(nameEnd, colon - nameEnd)).empty()) {
        pos = nameEnd;
        continue;
      }
      const auto valueEnd = text.find_first_of(";}", colon + 1);
      const auto end = valueEnd == std::string::npos ? text.size() : valueEnd;
      const std::string name = text.substr(nameStart, nameEnd - nameStart);
      const std::string value = trim(text.substr(colon + 1, end - colon - 1));
      pos = end == text.size() ? end : end + 1;

      Rgba color;
      if (name == "keyboard-background") {
        if (parseCssColor(value, color)) gKeyStyle.background = color;
      } else if (name == "keyboard-opacity") {
        gKeyStyle.keyboardOpacity = clampValue(parseCssNumber(value, gKeyStyle.keyboardOpacity), 0.0, 1.0);
      } else if (name == "keyboard-background-opacity") {
        gKeyStyle.background.a = clampValue(parseCssNumber(value, gKeyStyle.background.a), 0.0, 1.0);
      } else if (name == "key-opacity") {
        gKeyStyle.keyOpacity = clampValue(parseCssNumber(value, gKeyStyle.keyOpacity), 0.0, 1.0);
      } else if (name == "keyboard-radius") {
        gKeyStyle.panelRadius = std::max(0.0, parseCssNumber(value, gKeyStyle.panelRadius));
      } else if (name == "keyboard-border-width") {
        gKeyStyle.panelBorderWidth = std::max(0.0, parseCssNumber(value, gKeyStyle.panelBorderWidth));
      } else if (name == "keyboard-border-color") {
        if (parseCssColor(value, color)) gKeyStyle.panelBorder = color;
      } else if (name == "key-radius") {
        gKeyStyle.keyRadius = std::max(0.0, parseCssNumber(value, gKeyStyle.keyRadius));
      } else if (name == "key-border-width") {
        gKeyStyle.keyBorderWidth = std::max(0.0, parseCssNumber(value, gKeyStyle.keyBorderWidth));
      } else if (name == "key-border-color") {
        if (parseCssColor(value, color)) gKeyStyle.keyBorder = color;
      } else if (name == "key-background") {
        if (parseCssColor(value, color)) gKeyStyle.normalFill = color;
      } else if (name == "key-text") {
        if (parseCssColor(value, color)) gKeyStyle.normalText = color;
      } else if (name == "key-pressed-background") {
        if (parseCssColor(value, color)) gKeyStyle.normalPressedFill = color;
      } else if (name == "key-function-background") {
        if (parseCssColor(value, color)) gKeyStyle.functionFill = color;
      } else if (name == "key-function-text") {
        if (parseCssColor(value, color)) gKeyStyle.functionText = color;
      } else if (name == "key-function-pressed-background") {
        if (parseCssColor(value, color)) gKeyStyle.functionPressedFill = color;
      } else if (name == "key-pressed-text") {
        if (parseCssColor(value, color)) gKeyStyle.normalPressedText = color;
      } else if (name == "key-function-pressed-text") {
        if (parseCssColor(value, color)) gKeyStyle.functionPressedText = color;
      } else if (name == "key-selected-background") {
        if (parseCssColor(value, color)) gKeyStyle.selectedFill = color;
      } else if (name == "key-selected-text") {
        if (parseCssColor(value, color)) gKeyStyle.selectedText = color;
      } else if (name == "font-family") {
        std::string family = value;
        if (family.size() >= 2 && ((family.front() == '"' && family.back() == '"')
                                   || (family.front() == '\'' && family.back() == '\''))) {
          family = family.substr(1, family.size() - 2);
        }
        if (!family.empty()) gKeyStyle.fontFamily = family;
      } else if (name == "font-size") {
        gKeyStyle.fontSize = clampValue(parseCssNumber(value, gKeyStyle.fontSize), 6.0, 48.0);
      } else if (name == "font-rendering") {
        std::string lower = value;
        std::transform(lower.begin(), lower.end(), lower.begin(), [](unsigned char c) { return std::tolower(c); });
        gKeyStyle.bitmapFont = lower == "bitmap" || lower == "pixel" || lower == "pixelated";
      } else if (name == "icon-size") {
        gKeyStyle.iconSize = clampValue(parseCssNumber(value, gKeyStyle.iconSize), 6.0, 48.0);
      } else if (name == "icon-rendering") {
        std::string lower = value;
        std::transform(lower.begin(), lower.end(), lower.begin(), [](unsigned char c) { return std::tolower(c); });
        gKeyStyle.bitmapIcons = lower == "bitmap" || lower == "font" || lower == "pixel";
      } else if (name == "font-weight") {
        std::string lower = value;
        std::transform(lower.begin(), lower.end(), lower.begin(), [](unsigned char c) { return std::tolower(c); });
        if (lower == "bold") {
          gKeyStyle.fontWeight = PANGO_WEIGHT_BOLD;
        } else if (lower == "normal") {
          gKeyStyle.fontWeight = PANGO_WEIGHT_NORMAL;
        } else {
          gKeyStyle.fontWeight = static_cast<int>(
              clampValue(std::lround(parseCssNumber(value, gKeyStyle.fontWeight)), 100.0, 900.0));
        }
      } else if (name.rfind("key-", 0) == 0) {
        // Per-key overrides: --key-<id>-background / -text / -pressed-background /
        // -selected-background / -selected-text / -border-color.
        std::string rest = name.substr(4);
        std::string id;
        enum class Field { None, Background, Text, PressedBackground, PressedText, SelectedBackground, SelectedText, BorderColor, BorderWidth };
        Field field = Field::None;
        auto matchSuffix = [&](const char* suffix, Field candidate) {
          const std::string_view view(suffix);
          if (rest.size() > view.size() && rest.ends_with(view)) {
            id = rest.substr(0, rest.size() - view.size());
            field = candidate;
            return true;
          }
          return false;
        };
        if (!matchSuffix("-pressed-background", Field::PressedBackground)
            && !matchSuffix("-pressed-text", Field::PressedText)
            && !matchSuffix("-selected-background", Field::SelectedBackground)
            && !matchSuffix("-selected-text", Field::SelectedText)
            && !matchSuffix("-background", Field::Background)
            && !matchSuffix("-text", Field::Text)
            && !matchSuffix("-border-color", Field::BorderColor)
            && !matchSuffix("-border-width", Field::BorderWidth)) {
          field = Field::None;
        }
        Rgba color;
        if (field != Field::None && !id.empty()) {
          std::string keyId = id;
          std::transform(keyId.begin(), keyId.end(), keyId.begin(),
                         [](unsigned char c) { return std::tolower(c); });
          KeyColorOverride& override = gKeyOverrides[keyId];
          if (field == Field::BorderWidth) {
            override.borderWidth = std::max(0.0, parseCssNumber(value, 0.0));
          } else if (parseCssColor(value, color)) {
            switch (field) {
            case Field::Background:
              override.background = color;
              break;
            case Field::Text:
              override.text = color;
              break;
            case Field::PressedBackground:
              override.pressedBackground = color;
              break;
            case Field::PressedText:
              override.pressedText = color;
              break;
            case Field::SelectedBackground:
              override.selectedBackground = color;
              break;
            case Field::SelectedText:
              override.selectedText = color;
              break;
            case Field::BorderColor:
              override.borderColor = color;
              break;
            case Field::BorderWidth:
            case Field::None:
              break;
            }
          }
        }
      }
    }
  }

  void loadCssStyle() {
    applyCssStyle(readTextFile(stylePath()));
    const std::string theme = luminance(gPalette.surface) < 0.5 ? "dark" : "light";
    applyCssStyle(readTextFile(configHome() + "/tb321fu-keypad/style-" + theme + ".css"));
  }

  void clearTextCache() {
    for (auto& [text, cached] : gTextCache) {
      if (cached.layout != nullptr) {
        g_object_unref(cached.layout);
      }
    }
    gTextCache.clear();
    for (auto& [icon, cached] : gIconCache) {
      if (cached.layout != nullptr) {
        g_object_unref(cached.layout);
      }
    }
    gIconCache.clear();
    for (auto& [text, cached] : gBitmapCache) {
      if (cached.mask != nullptr) {
        cairo_surface_destroy(cached.mask);
      }
    }
    gBitmapCache.clear();
    gBitmapStrikes.clear();
    gBitmapStrikeFamily.clear();
    gBitmapBoldAvailable = false;
    if (gPangoContext != nullptr) {
      g_object_unref(gPangoContext);
      gPangoContext = nullptr;
    }
    if (gBitmapContext != nullptr) {
      g_object_unref(gBitmapContext);
      gBitmapContext = nullptr;
    }
  }

  void loadThemeData() {
    loadSettings();
    loadColorScheme();
    deriveKeyStyle();
    loadCssStyle();
    clearTextCache();
  }

  // ---------------------------------------------------------------------------
  // Key definitions and layout
  // ---------------------------------------------------------------------------

  KeyDef alphaKey(const std::string& label, int code) {
    KeyDef key;
    key.label = label;
    key.shiftLabel = upperAscii(label);
    key.code = code;
    key.alpha = true;
    return key;
  }

  KeyDef digitKey(const std::string& label, const std::string& shiftLabel, int code, double grow = 1.0) {
    KeyDef key;
    key.label = label;
    key.shiftLabel = shiftLabel;
    key.code = code;
    key.useShift = true;
    key.grow = grow;
    return key;
  }

  KeyDef fixedKey(const std::string& label, int code, bool shifted = false) {
    KeyDef key;
    key.label = label;
    key.code = code;
    key.shift = shifted;
    return key;
  }

  KeyDef specialKey(const std::string& label, int code, double grow = 1.0) {
    KeyDef key;
    key.label = label;
    key.code = code;
    key.grow = grow;
    // Gboard draws the space bar like a letter key, not like a function key.
    key.function = code != 57;
    return key;
  }

  KeyDef navKey(const std::string& label, int code) {
    KeyDef key;
    key.label = label;
    key.code = code;
    key.nav = true;
    key.function = true;
    return key;
  }

  KeyDef actionKey(const std::string& label, Action action, double grow = 1.0, Page target = Page::Letters) {
    KeyDef key;
    key.label = label;
    key.action = action;
    key.grow = grow;
    key.target = target;
    key.function = true;
    return key;
  }

  KeyDef withIcon(KeyDef key, const char* icon) {
    key.icon = icon;
    return key;
  }

  KeyDef reserveKey() {
    KeyDef key;
    key.label = "Reserve";
    key.icon = "layout-bottombar";
    key.action = Action::Reserve;
    key.control = true;
    key.function = true;
    return key;
  }

  Rows buildRows() {
    Rows rows;

    rows.function = {
        specialKey("Esc", 1),
        specialKey("F1", 59),
        specialKey("F2", 60),
        specialKey("F3", 61),
        specialKey("F4", 62),
        specialKey("F5", 63),
        specialKey("F6", 64),
        specialKey("F7", 65),
        specialKey("F8", 66),
        specialKey("F9", 67),
        specialKey("F10", 68),
        specialKey("F11", 87),
        specialKey("F12", 88),
        withIcon(navKey("Capture", 99), "screenshot"),
        navKey("Del", 111),
        reserveKey(),
    };

    rows.letters = {
        {
            digitKey("`", "~", 41),
            digitKey("1", "!", 2),
            digitKey("2", "@", 3),
            digitKey("3", "#", 4),
            digitKey("4", "$", 5),
            digitKey("5", "%", 6),
            digitKey("6", "^", 7),
            digitKey("7", "&", 8),
            digitKey("8", "*", 9),
            digitKey("9", "(", 10),
            digitKey("0", ")", 11),
            digitKey("-", "_", 12),
            digitKey("=", "+", 13),
            withIcon(specialKey("Backspace", 14, 2.0), "backspace"),
            navKey("PgUp", 104),
        },
        {
            specialKey("Tab", 15, 1.5),
            alphaKey("q", 16),
            alphaKey("w", 17),
            alphaKey("e", 18),
            alphaKey("r", 19),
            alphaKey("t", 20),
            alphaKey("y", 21),
            alphaKey("u", 22),
            alphaKey("i", 23),
            alphaKey("o", 24),
            alphaKey("p", 25),
            digitKey("[", "{", 26),
            digitKey("]", "}", 27),
            digitKey("\\", "|", 43, 1.5),
            navKey("PgDn", 109),
        },
        {
            actionKey("Caps", Action::Caps, 1.75),
            alphaKey("a", 30),
            alphaKey("s", 31),
            alphaKey("d", 32),
            alphaKey("f", 33),
            alphaKey("g", 34),
            alphaKey("h", 35),
            alphaKey("j", 36),
            alphaKey("k", 37),
            alphaKey("l", 38),
            digitKey(";", ":", 39),
            digitKey("'", "\"", 40),
            withIcon(specialKey("Enter", 28, 2.25), "corner-down-left"),
            navKey("Home", 102),
        },
        {
            withIcon(actionKey("Shift", Action::Shift, 2.25), "arrow-big-up"),
            alphaKey("z", 44),
            alphaKey("x", 45),
            alphaKey("c", 46),
            alphaKey("v", 47),
            alphaKey("b", 48),
            alphaKey("n", 49),
            alphaKey("m", 50),
            digitKey(",", "<", 51),
            digitKey(".", ">", 52),
            digitKey("/", "?", 53),
            withIcon(actionKey("Shift", Action::Shift, 1.75), "arrow-big-up"),
            navKey("↑", 103),
            navKey("End", 107),
        },
        {
            actionKey("Ctrl", Action::Ctrl),
            withIcon(actionKey("Super", Action::Super), "brand-windows"),
            actionKey("Alt", Action::Alt),
            specialKey("Space", 57, 7.0),
            actionKey("Alt", Action::Alt),
            withIcon(actionKey("Hide", Action::Hide), "keyboard-hide"),
            actionKey("Ctrl", Action::Ctrl),
            navKey("←", 105),
            navKey("↓", 108),
            navKey("→", 106),
        },
    };

    rows.digits = {
        {
            fixedKey("7", 8),
            fixedKey("8", 9),
            fixedKey("9", 10),
            withIcon(specialKey("Backspace", 14), "backspace"),
        },
        {
            fixedKey("4", 5),
            fixedKey("5", 6),
            fixedKey("6", 7),
            navKey("Del", 111),
        },
        {
            fixedKey("1", 2),
            fixedKey("2", 3),
            fixedKey("3", 4),
            withIcon(specialKey("Enter", 28, 2.25), "corner-down-left"),
        },
        {
            fixedKey("0", 11),
            fixedKey(".", 52),
            fixedKey("-", 12),
            fixedKey("+", 13, true),
        },
        {
            actionKey("ABC", Action::Page, 1.0, Page::Letters),
            actionKey("Symbols", Action::Page, 1.0, Page::Symbols),
            specialKey("Space", 57, 5.0),
            withIcon(actionKey("IME", Action::Ime), "language"),
            specialKey("←", 105),
            specialKey("↑", 103),
            specialKey("↓", 108),
            specialKey("→", 106),
        },
    };

    rows.symbols = {
        {
            fixedKey("!", 2, true),
            fixedKey("@", 3, true),
            fixedKey("#", 4, true),
            fixedKey("$", 5, true),
            fixedKey("%", 6, true),
            fixedKey("^", 7, true),
            fixedKey("&", 8, true),
            fixedKey("*", 9, true),
            fixedKey("(", 10, true),
            fixedKey(")", 11, true),
            withIcon(specialKey("Backspace", 14), "backspace"),
        },
        {
            fixedKey("_", 12, true),
            fixedKey("+", 13, true),
            fixedKey("{", 26, true),
            fixedKey("}", 27, true),
            fixedKey("|", 43, true),
            fixedKey(":", 39, true),
            fixedKey("\"", 40, true),
            fixedKey("<", 51, true),
            fixedKey(">", 52, true),
            fixedKey("?", 53, true),
            navKey("Del", 111),
        },
        {
            fixedKey("~", 41, true),
            fixedKey("`", 41),
            fixedKey("[", 26),
            fixedKey("]", 27),
            fixedKey("\\", 43),
            fixedKey(";", 39),
            fixedKey("'", 40),
            fixedKey(",", 51),
            fixedKey(".", 52),
            fixedKey("-", 12),
            fixedKey("=", 13),
        },
        {
            specialKey("Esc", 1),
            specialKey("Tab", 15, 1.5),
            specialKey("Space", 57, 5.0),
            withIcon(specialKey("Enter", 28, 2.25), "corner-down-left"),
        },
        {
            actionKey("ABC", Action::Page, 1.0, Page::Letters),
            actionKey("123", Action::Page, 1.0, Page::Digits),
            withIcon(actionKey("IME", Action::Ime), "language"),
            specialKey("←", 105),
            specialKey("↑", 103),
            specialKey("↓", 108),
            specialKey("→", 106),
        },
    };

    return rows;
  }

  const std::vector<std::vector<KeyDef>>& pageRows(Page page) {
    if (page == Page::Digits) {
      return gRows.digits;
    }
    if (page == Page::Symbols) {
      return gRows.symbols;
    }
    return gRows.letters;
  }



  bool effectiveReserve() {
    return !gState.hasOverlay && !gState.hasFullscreen && gState.reserve;
  }

  std::vector<KeyRect> computeLayout(double width) {
    std::vector<KeyRect> rects;
    if (width <= 0.0) {
      return rects;
    }

    const double contentWidth = width - kPadding * 2.0;
    const double navWidth = std::max(48.0, (contentWidth - 15.0 * kGap) / 16.0);

    auto addRow = [&](const std::vector<KeyDef>& row, double y, bool flexible) {
      if (row.empty()) {
        return;
      }
      double x = kPadding;
      if (flexible) {
        double mainUnits = 0.0;
        int navCount = 0;
        for (const KeyDef& key : row) {
          if (key.nav) {
            ++navCount;
          } else {
            mainUnits += key.grow;
          }
        }
        const double available = contentWidth - navCount * navWidth - (row.size() - 1) * kGap;
        const double unit = mainUnits > 0.0 ? available / mainUnits : 0.0;
        for (const KeyDef& key : row) {
          const double keyWidth = key.nav ? navWidth : unit * key.grow;
          rects.push_back(KeyRect{&key, x, y, keyWidth, kKeyHeight});
          x += keyWidth + kGap;
        }
      } else {
        for (const KeyDef& key : row) {
          const double keyWidth = key.grow * navWidth + (key.grow - 1.0) * kGap;
          rects.push_back(KeyRect{&key, x, y, keyWidth, kKeyHeight});
          x += keyWidth + kGap;
        }
      }
    };

    double y = kPadding;
    addRow(gRows.function, y, false);
    y += kKeyHeight + kRootGap;
    const auto& rows = pageRows(gState.page);
    const bool flexible = gState.page != Page::Letters;
    for (const auto& row : rows) {
      addRow(row, y, flexible);
      y += kKeyHeight + kRootGap;
    }
    return rects;
  }

  const std::vector<KeyRect>& layoutKeys(double width) {
    if (width != gCachedRectsWidth || gState.page != gCachedRectsPage || gCachedRects.empty()) {
      gCachedRects = computeLayout(width);
      gCachedRectsWidth = width;
      gCachedRectsPage = gState.page;
    }
    return gCachedRects;
  }

  const KeyDef* hitKey(const std::vector<KeyRect>& rects, double x, double y) {
    for (const auto& rect : rects) {
      if (rect.contains(x, y)) {
        return rect.key;
      }
    }
    return nullptr;
  }

  bool keySelected(const KeyDef& key) {
    switch (key.action) {
    case Action::Shift:
      return gState.shift;
    case Action::Caps:
      return gState.caps;
    case Action::Ctrl:
      return gState.ctrl;
    case Action::Alt:
      return gState.alt;
    case Action::Super:
      return gState.super;
    case Action::Page:
      return gState.page == key.target;
    case Action::Reserve:
      return effectiveReserve();
    default:
      return false;
    }
  }

  std::string displayedLabel(const KeyDef& key) {
    if (key.alpha) {
      return (gState.shift != gState.caps) && !key.shiftLabel.empty() ? key.shiftLabel : key.label;
    }
    if (key.useShift) {
      return gState.shift && !key.shiftLabel.empty() ? key.shiftLabel : key.label;
    }
    return key.label;
  }

  bool isCodeKey(const KeyDef& key) {
    return key.code >= 0 && key.action == Action::None;
  }

  std::string keyIdentifier(const KeyDef& key) {
    static const std::unordered_map<std::string, std::string> aliases = {
        {"`", "grave"}, {"~", "tilde"}, {"!", "exclam"}, {"@", "at"}, {"#", "hash"},
        {"$", "dollar"}, {"%", "percent"}, {"^", "caret"}, {"&", "ampersand"},
        {"*", "asterisk"}, {"(", "paren-left"}, {")", "paren-right"}, {"_", "underscore"},
        {"+", "plus"}, {"{", "brace-left"}, {"}", "brace-right"}, {"|", "pipe"},
        {":", "colon"}, {"\"", "quotedbl"}, {"<", "less"}, {">", "greater"},
        {"?", "question"}, {"[", "bracket-left"}, {"]", "bracket-right"},
        {"\\", "backslash"}, {";", "semicolon"}, {"'", "apostrophe"},
        {",", "comma"}, {".", "period"}, {"/", "slash"}, {"-", "minus"}, {"=", "equal"},
        {"←", "left"}, {"↑", "up"}, {"↓", "down"}, {"→", "right"},
    };
    const auto alias = aliases.find(key.label);
    if (alias != aliases.end()) {
      return alias->second;
    }
    std::string id;
    for (const unsigned char c : key.label) {
      if (c < 128 && std::isalnum(c)) {
        id.push_back(static_cast<char>(std::tolower(c)));
      }
    }
    return id;
  }

  const KeyColorOverride* keyColorOverride(const KeyDef& key) {
    const std::string id = keyIdentifier(key);
    if (id.empty()) {
      return nullptr;
    }
    const auto it = gKeyOverrides.find(id);
    return it == gKeyOverrides.end() ? nullptr : &it->second;
  }

  // ---------------------------------------------------------------------------
  // uinput keyboard backend
  // ---------------------------------------------------------------------------

  bool ensureUinput() {
    if (gState.uinputTried) {
      return gState.uinputFd >= 0;
    }
    gState.uinputTried = true;

    const int fd = open("/dev/uinput", O_WRONLY | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) {
      g_warning("tb321fu-keypad: cannot open /dev/uinput: %s", g_strerror(errno));
      return false;
    }

    if (ioctl(fd, UI_SET_EVBIT, EV_KEY) < 0 || ioctl(fd, UI_SET_EVBIT, EV_SYN) < 0) {
      g_warning("tb321fu-keypad: cannot configure uinput event bits: %s", g_strerror(errno));
      close(fd);
      return false;
    }
    for (int code = 0; code <= 255; ++code) {
      if (ioctl(fd, UI_SET_KEYBIT, code) < 0) {
        g_warning("tb321fu-keypad: cannot enable key code %d: %s", code, g_strerror(errno));
        close(fd);
        return false;
      }
    }

    struct uinput_setup setup {};
    std::snprintf(setup.name, UINPUT_MAX_NAME_SIZE, "tb321fu-keypad");
    setup.id.bustype = BUS_USB;
    setup.id.vendor = 0x1;
    setup.id.product = 0x1;
    setup.id.version = 1;

    if (ioctl(fd, UI_DEV_SETUP, &setup) < 0 || ioctl(fd, UI_DEV_CREATE) < 0) {
      g_warning("tb321fu-keypad: cannot create uinput device: %s", g_strerror(errno));
      close(fd);
      return false;
    }

    gState.uinputFd = fd;
    // Let udev/libinput/UMBRIEL notice the new keyboard before the first key.
    g_usleep(50 * 1000);
    return true;
  }

  bool writeInputEvent(int type, int code, int value) {
    if (gState.uinputFd < 0) {
      return false;
    }
    struct input_event event {};
    event.type = static_cast<__u16>(type);
    event.code = static_cast<__u16>(code);
    event.value = value;
    const ssize_t written = write(gState.uinputFd, &event, sizeof(event));
    return written == static_cast<ssize_t>(sizeof(event));
  }

  void syncInput() {
    writeInputEvent(EV_SYN, SYN_REPORT, 0);
  }

  void sendKey(int code, bool pressed) {
    writeInputEvent(EV_KEY, code, pressed ? 1 : 0);
  }

  void releaseHeld() {
    if (!gState.held) {
      return;
    }
    HeldKey held = *gState.held;
    gState.held.reset();

    if (gState.uinputFd >= 0) {
      sendKey(held.code, false);
      for (auto it = held.modifiers.rbegin(); it != held.modifiers.rend(); ++it) {
        sendKey(*it, false);
      }
      syncInput();
    }

    if (gState.ctrl || gState.alt || gState.super) {
      gState.ctrl = false;
      gState.alt = false;
      gState.super = false;
    }
  }

  void pressCode(const KeyDef& key) {
    if (gState.held) {
      releaseHeld();
    }

    bool needShift = false;
    if (key.alpha) {
      needShift = gState.shift != gState.caps;
    } else if (key.useShift) {
      needShift = gState.shift;
    } else if (key.shift) {
      needShift = true;
    }

    std::vector<int> modifiers;
    if (gState.ctrl) {
      modifiers.push_back(29);
    }
    if (gState.alt) {
      modifiers.push_back(56);
    }
    if (gState.super) {
      modifiers.push_back(125);
    }
    if (needShift) {
      modifiers.push_back(42);
    }

    gState.held = HeldKey{key.code, modifiers};
    if (ensureUinput()) {
      for (int modifier : modifiers) {
        sendKey(modifier, true);
      }
      sendKey(key.code, true);
      syncInput();
    }
  }

  // ---------------------------------------------------------------------------
  // Keyboard visibility, reserve state, and layer geometry
  // ---------------------------------------------------------------------------

  void renderAndCommit();

  void queueRedraw() {
    if (!gState.visible) {
      gState.pendingRedraw = true;
      return;
    }
    renderAndCommit();
  }

  void applyLayerGeometry() {
    if (gState.layerSurface == nullptr) {
      return;
    }
    const bool overlay = gState.hasOverlay || gState.hasFullscreen;
    const bool reserve = effectiveReserve();
    zwlr_layer_surface_v1_set_layer(
        gState.layerSurface,
        overlay ? ZWLR_LAYER_SHELL_V1_LAYER_OVERLAY : ZWLR_LAYER_SHELL_V1_LAYER_TOP);
    zwlr_layer_surface_v1_set_exclusive_zone(
        gState.layerSurface, reserve ? static_cast<int32_t>(kReserveZone) : 0);
    zwlr_layer_surface_v1_set_margin(
        gState.layerSurface, 0, static_cast<int32_t>(kLayerMargin), static_cast<int32_t>(kLayerMargin),
        static_cast<int32_t>(kLayerMargin));
    if (gState.surface != nullptr) {
      wl_surface_commit(gState.surface);
      wl_display_flush(gState.display);
    }
  }

  void loadReserve() {
    const std::string content = trim(readTextFile(reservePath()));
    if (content == "1") {
      gState.reserve = true;
    } else if (content == "0") {
      gState.reserve = false;
    } else {
      gState.reserve = true;
    }
  }

  void saveReserve() {
    const std::string path = reservePath();
    const auto slash = path.find_last_of('/');
    if (slash != std::string::npos) {
      g_mkdir_with_parents(path.substr(0, slash).c_str(), 0755);
    }
    GError* error = nullptr;
    g_file_set_contents(path.c_str(), gState.reserve ? "1" : "0", 1, &error);
    if (error != nullptr) {
      g_warning("tb321fu-keypad: cannot save reserve state: %s", error->message);
      g_error_free(error);
    }
  }

  void resetKeyboardState() {
    releaseHeld();
    gState.page = Page::Letters;
    gState.shift = false;
    gState.caps = false;
    gState.ctrl = false;
    gState.alt = false;
    gState.super = false;
    gState.pressedKey = nullptr;
  }

  void beginHide();

  gboolean hideKeyboardIdle(gpointer) {
    beginHide();
    return G_SOURCE_REMOVE;
  }

  void beginHide() {
    if (!gState.visible || gState.surface == nullptr) {
      return;
    }
    releaseHeld();
    gState.pressedKey = nullptr;
    gState.visible = false;
    gState.pendingRedraw = false;
    gState.pointerDown = false;
    gState.activeTouchId = -1;
    resetKeyboardState();
    // The compositor snapshots this last buffer and plays the layer fade.
    wl_surface_attach(gState.surface, nullptr, 0, 0);
    wl_surface_commit(gState.surface);
    wl_display_flush(gState.display);
  }

  CachedText& textLayout(const std::string& label) {
    const auto existing = gTextCache.find(label);
    if (existing != gTextCache.end()) {
      return existing->second;
    }
    if (gPangoContext == nullptr) {
      gPangoContext = pango_font_map_create_context(pango_cairo_font_map_get_default());
    }
    PangoLayout* layout = pango_layout_new(gPangoContext);
    PangoFontDescription* description = pango_font_description_new();
    pango_font_description_set_family(description, gKeyStyle.fontFamily.c_str());
    pango_font_description_set_absolute_size(description, gKeyStyle.fontSize * PANGO_SCALE);
    pango_font_description_set_weight(description, static_cast<PangoWeight>(gKeyStyle.fontWeight));
    pango_layout_set_font_description(layout, description);
    pango_font_description_free(description);
    pango_layout_set_text(layout, label.c_str(), -1);
    CachedText cached;
    cached.layout = layout;
    pango_layout_get_pixel_size(layout, &cached.width, &cached.height);
    const auto inserted = gTextCache.emplace(label, cached);
    return inserted.first->second;
  }

  std::string iconFontPath() {
    char exe[4096];
    const ssize_t length = readlink("/proc/self/exe", exe, sizeof(exe) - 1);
    if (length <= 0) {
      return {};
    }
    exe[length] = '\0';
    std::string path(exe);
    const auto slash = path.find_last_of('/');
    if (slash == std::string::npos) {
      return {};
    }
    path.resize(slash);
    path += "/../share/tb321fu-keypad/noctalia-tabler.ttf";
    return path;
  }

  bool loadIconFont() {
    if (gIconFontLoaded) {
      return true;
    }
    if (gIconFontLoadAttempted) {
      return false;
    }
    gIconFontLoadAttempted = true;
    const std::string path = iconFontPath();
    if (path.empty()) {
      return false;
    }
    GError* error = nullptr;
    if (!pango_font_map_add_font_file(pango_cairo_font_map_get_default(), path.c_str(), &error)) {
      if (error != nullptr) {
        g_warning("tb321fu-keypad: cannot load Noctalia icon font: %s", error->message);
        g_error_free(error);
      }
      return false;
    }
    gIconFontLoaded = true;
    return true;
  }

  std::optional<gunichar> iconCodepoint(std::string_view name) {
    if (name == "brand-windows") return static_cast<gunichar>(0xECD8);
    if (name == "layout-bottombar") return static_cast<gunichar>(0xEAD3);
    if (name == "screenshot") return static_cast<gunichar>(0xF201);
    if (name == "keyboard-hide") return static_cast<gunichar>(0xEC7E);
    if (name == "backspace") return static_cast<gunichar>(0xEA2D);
    if (name == "corner-down-left") return static_cast<gunichar>(0xEA7C);
    if (name == "arrow-big-up") return static_cast<gunichar>(0xEDDD);
    if (name == "language") return static_cast<gunichar>(0xEBBE);
    return std::nullopt;
  }

  CachedText& iconLayout(const std::string& name) {
    const auto existing = gIconCache.find(name);
    if (existing != gIconCache.end()) {
      return existing->second;
    }
    const auto codepoint = iconCodepoint(name);
    if (!codepoint || !loadIconFont()) {
      return gIconCache[name];
    }
    if (gPangoContext == nullptr) {
      gPangoContext = pango_font_map_create_context(pango_cairo_font_map_get_default());
    }
    PangoLayout* layout = pango_layout_new(gPangoContext);
    PangoFontDescription* description = pango_font_description_new();
    pango_font_description_set_family(description, "noctalia-tabler-icons");
    pango_font_description_set_absolute_size(description, gKeyStyle.iconSize * PANGO_SCALE);
    pango_layout_set_font_description(layout, description);
    pango_font_description_free(description);
    gchar utf8[8];
    const int bytes = g_unichar_to_utf8(*codepoint, utf8);
    pango_layout_set_text(layout, utf8, bytes);
    CachedText cached;
    cached.layout = layout;
    pango_layout_get_pixel_size(layout, &cached.width, &cached.height);
    const auto inserted = gIconCache.emplace(name, cached);
    return inserted.first->second;
  }

  bool familyMatches(FcPattern* pattern, const std::string& family) {
    for (int i = 0;; ++i) {
      FcChar8* name = nullptr;
      if (FcPatternGetString(pattern, FC_FAMILY, i, &name) != FcResultMatch || name == nullptr) {
        break;
      }
      if (g_ascii_strcasecmp(reinterpret_cast<const char*>(name), family.c_str()) == 0) {
        return true;
      }
    }
    return false;
  }

  std::vector<int> queryBitmapStrikes(const std::string& family, bool& hasBold) {
    std::vector<int> strikes;
    FcPattern* pattern = FcPatternCreate();
    if (pattern == nullptr) {
      return strikes;
    }
    FcPatternAddString(pattern, FC_FAMILY, reinterpret_cast<const FcChar8*>(family.c_str()));
    FcConfigSubstitute(nullptr, pattern, FcMatchPattern);
    FcDefaultSubstitute(pattern);
    FcResult result;
    FcFontSet* set = FcFontSort(nullptr, pattern, FcTrue, nullptr, &result);
    if (set != nullptr) {
      FT_Library library = nullptr;
      if (FT_Init_FreeType(&library) == 0) {
        for (int i = 0; i < set->nfont; ++i) {
          FcPattern* font = set->fonts[i];
          if (font == nullptr || !familyMatches(font, family)) {
            continue;
          }
          FcChar8* file = nullptr;
          if (FcPatternGetString(font, FC_FILE, 0, &file) != FcResultMatch || file == nullptr) {
            continue;
          }
          int index = 0;
          FcPatternGetInteger(font, FC_INDEX, 0, &index);
          FT_Face face = nullptr;
          if (FT_New_Face(library, reinterpret_cast<const char*>(file), index, &face) == 0) {
            int weight = 0;
            if (face->num_fixed_sizes > 0
                && FcPatternGetInteger(font, FC_WEIGHT, 0, &weight) == FcResultMatch
                && weight >= FC_WEIGHT_SEMIBOLD) {
              hasBold = true;
            }
            for (int j = 0; j < face->num_fixed_sizes; ++j) {
              const int pixelSize = face->available_sizes[j].y_ppem > 0
                  ? static_cast<int>(face->available_sizes[j].y_ppem >> 6)
                  : static_cast<int>(face->available_sizes[j].height);
              if (pixelSize > 0) {
                strikes.push_back(pixelSize);
              }
            }
            FT_Done_Face(face);
          }
        }
        FT_Done_FreeType(library);
      }
      FcFontSetDestroy(set);
    }
    FcPatternDestroy(pattern);
    std::sort(strikes.begin(), strikes.end());
    strikes.erase(std::unique(strikes.begin(), strikes.end()), strikes.end());
    return strikes;
  }

  void ensureBitmapStrikes() {
    if (gBitmapStrikeFamily == gKeyStyle.fontFamily) {
      return;
    }
    gBitmapStrikeFamily = gKeyStyle.fontFamily;
    gBitmapBoldAvailable = false;
    gBitmapStrikes = queryBitmapStrikes(gKeyStyle.fontFamily, gBitmapBoldAvailable);
    if (gBitmapStrikes.empty()) {
      g_debug("tb321fu-keypad: no bitmap strikes for font '%s'", gKeyStyle.fontFamily.c_str());
    }
  }

  bool chooseBitmapStrike(int desiredLogical, int& strike, int& factor) {
    if (gBitmapStrikes.empty()) {
      return false;
    }
    int bestError = std::numeric_limits<int>::max();
    for (const int candidate : gBitmapStrikes) {
      if (candidate <= 0) {
        continue;
      }
      const int error = std::abs(candidate - desiredLogical);
      if (error < bestError || (error == bestError && candidate > strike)) {
        bestError = error;
        strike = candidate;
      }
    }
    factor = std::max(1, gState.outputScale);
    return strike > 0;
  }

  std::optional<gunichar> bitmapIconGlyph(std::string_view name) {
    // Geometric symbols available in WenQuanYi/WQY bitmap fonts and most
    // traditional bitmap faces. They keep the icon pixel-aligned with labels.
    if (name == "layout-bottombar") return static_cast<gunichar>(0x2584);   // lower half block
    if (name == "screenshot") return static_cast<gunichar>(0x25A3);         // white square containing black small square
    if (name == "keyboard-hide") return static_cast<gunichar>(0x25BD);      // white down-pointing triangle
    return std::nullopt;
  }

  std::string utf8ForCodepoint(gunichar codepoint) {
    gchar buffer[8] = {};
    const int length = g_unichar_to_utf8(codepoint, buffer);
    return std::string(buffer, static_cast<std::size_t>(std::max(0, length)));
  }

  void drawBitmapMask(cairo_t* cr, cairo_surface_t* mask, int width, int height,
                      const Rgba& color, const KeyRect& rect) {
    cairo_save(cr);
    cairo_identity_matrix(cr);
    const double deviceScale = gState.outputScale;
    const double x = std::floor(rect.x * deviceScale + (rect.w * deviceScale - width) / 2.0);
    const double y = std::floor(rect.y * deviceScale + (rect.h * deviceScale - height) / 2.0);
    cairo_set_source_rgba(cr, color.r, color.g, color.b, color.a);
    cairo_mask_surface(cr, mask, x, y);
    cairo_restore(cr);
  }

  CachedBitmap& bitmapTextLayout(const std::string& label) {
    const auto existing = gBitmapCache.find(label);
    if (existing != gBitmapCache.end()) {
      return existing->second;
    }
    ensureBitmapStrikes();
    int strike = 0;
    int factor = 0;
    const int desired = std::max(1, static_cast<int>(std::lround(gKeyStyle.fontSize)));
    if (gBitmapStrikes.empty() || !chooseBitmapStrike(desired, strike, factor)) {
      return gBitmapCache[label];
    }
    cairo_font_options_t* options = cairo_font_options_create();
    cairo_font_options_set_antialias(options, CAIRO_ANTIALIAS_NONE);
    cairo_font_options_set_hint_style(options, CAIRO_HINT_STYLE_FULL);
    cairo_font_options_set_hint_metrics(options, CAIRO_HINT_METRICS_ON);
    if (gBitmapContext == nullptr) {
      gBitmapContext = pango_font_map_create_context(pango_cairo_font_map_get_default());
    }
    pango_cairo_context_set_font_options(gBitmapContext, options);
    PangoLayout* layout = pango_layout_new(gBitmapContext);
    PangoFontDescription* description = pango_font_description_new();
    pango_font_description_set_family(description, gKeyStyle.fontFamily.c_str());
    pango_font_description_set_absolute_size(description, strike * PANGO_SCALE);
    const bool wantBold = gKeyStyle.fontWeight >= 600;
    const bool useRealBold = wantBold && gBitmapBoldAvailable;
    pango_font_description_set_weight(description, useRealBold ? PANGO_WEIGHT_BOLD : PANGO_WEIGHT_NORMAL);
    pango_layout_set_font_description(layout, description);
    pango_font_description_free(description);
    pango_layout_set_text(layout, label.c_str(), -1);
    int nativeWidth = 0;
    int nativeHeight = 0;
    pango_layout_get_pixel_size(layout, &nativeWidth, &nativeHeight);
    if (nativeWidth <= 0 || nativeHeight <= 0) {
      cairo_font_options_destroy(options);
      g_object_unref(layout);
      return gBitmapCache[label];
    }

    cairo_surface_t* native = cairo_image_surface_create(CAIRO_FORMAT_A8, nativeWidth, nativeHeight);
    if (cairo_surface_status(native) == CAIRO_STATUS_SUCCESS) {
      cairo_t* nativeCr = cairo_create(native);
      cairo_set_font_options(nativeCr, options);
      cairo_set_antialias(nativeCr, CAIRO_ANTIALIAS_NONE);
      cairo_set_source_rgba(nativeCr, 1.0, 1.0, 1.0, 1.0);
      cairo_move_to(nativeCr, 0.0, 0.0);
      pango_cairo_show_layout(nativeCr, layout);
      cairo_destroy(nativeCr);
      cairo_surface_flush(native);

      const int bold = wantBold && !useRealBold ? 1 : 0;
      const int finalWidth = (nativeWidth + bold) * factor;
      const int finalHeight = nativeHeight * factor;
      cairo_surface_t* mask = cairo_image_surface_create(CAIRO_FORMAT_A8, finalWidth, finalHeight);
      if (cairo_surface_status(mask) == CAIRO_STATUS_SUCCESS) {
        cairo_t* maskCr = cairo_create(mask);
        cairo_scale(maskCr, factor, factor);
        cairo_set_source_surface(maskCr, native, 0, 0);
        cairo_pattern_set_filter(cairo_get_source(maskCr), CAIRO_FILTER_NEAREST);
        cairo_paint(maskCr);
        if (bold != 0) {
          cairo_set_source_surface(maskCr, native, 1, 0);
          cairo_pattern_set_filter(cairo_get_source(maskCr), CAIRO_FILTER_NEAREST);
          cairo_paint(maskCr);
        }
        cairo_destroy(maskCr);
        cairo_surface_flush(mask);
        CachedBitmap cached;
        cached.mask = mask;
        cached.width = finalWidth;
        cached.height = finalHeight;
        const auto inserted = gBitmapCache.emplace(label, cached);
        cairo_font_options_destroy(options);
        cairo_surface_destroy(native);
        g_object_unref(layout);
        return inserted.first->second;
      }
      cairo_surface_destroy(mask);
    }
    cairo_font_options_destroy(options);
    cairo_surface_destroy(native);
    g_object_unref(layout);
    return gBitmapCache[label];
  }

  void warmupTextCache() {
    const bool oldShift = gState.shift;
    const bool oldCaps = gState.caps;
    auto warmKeys = [&](const std::vector<KeyDef>& keys) {
      for (const auto& key : keys) {
        const std::string label = displayedLabel(key);
        if (!label.empty()) {
          if (gKeyStyle.bitmapFont) {
            bitmapTextLayout(label);
          } else {
            textLayout(label);
          }
        }
      }
    };
    for (int combo = 0; combo < 4; ++combo) {
      gState.shift = (combo & 1) != 0;
      gState.caps = (combo & 2) != 0;
      warmKeys(gRows.function);
      for (const auto& row : gRows.letters) warmKeys(row);
      for (const auto& row : gRows.digits) warmKeys(row);
      for (const auto& row : gRows.symbols) warmKeys(row);
    }
    gState.shift = oldShift;
    gState.caps = oldCaps;
  }

  // ---------------------------------------------------------------------------
  // Drawing
  // ---------------------------------------------------------------------------

  void roundedRect(cairo_t* cr, double x, double y, double width, double height, double radius) {
    radius = std::max(0.0, std::min({radius, width / 2.0, height / 2.0}));
    cairo_new_sub_path(cr);
    cairo_arc(cr, x + width - radius, y + radius, radius, -G_PI / 2.0, 0.0);
    cairo_arc(cr, x + width - radius, y + height - radius, radius, 0.0, G_PI / 2.0);
    cairo_arc(cr, x + radius, y + height - radius, radius, G_PI / 2.0, G_PI);
    cairo_arc(cr, x + radius, y + radius, radius, G_PI, 3.0 * G_PI / 2.0);
    cairo_close_path(cr);
  }


  void drawKeyboard(cairo_t* cr, int width, int height) {
    if (width <= 0 || height <= 0) {
      return;
    }

    cairo_set_operator(cr, CAIRO_OPERATOR_SOURCE);
    cairo_set_source_rgba(cr, 0.0, 0.0, 0.0, 0.0);
    cairo_paint(cr);
    cairo_set_operator(cr, CAIRO_OPERATOR_OVER);
    cairo_set_antialias(cr, CAIRO_ANTIALIAS_BEST);

    const double opacity = gKeyStyle.keyboardOpacity;
    if (opacity <= 0.0) {
      return;
    }

    const bool useGroup = gKeyStyle.keyboardOpacity < 0.999;
    auto drawContent = [&]() {
      const double radius = clampValue(gKeyStyle.panelRadius, 0.0, std::min(width, height) / 2.0);
      roundedRect(cr, 0.0, 0.0, width, height, radius);
      cairo_set_source_rgba(cr, gKeyStyle.background.r, gKeyStyle.background.g, gKeyStyle.background.b,
                            gKeyStyle.background.a);
      cairo_fill(cr);
      if (gKeyStyle.panelBorderWidth > 0.0) {
        // Inset the stroke by half its width: the old path sat on the surface
        // edge, so the outer half was clipped and the rounded corners looked
        // chipped. A fully inside stroke matches the smooth hairline outline
        // of libadwaita widgets.
        const double half = gKeyStyle.panelBorderWidth / 2.0;
        const double innerRadius = std::max(0.0, radius - half);
        roundedRect(cr, half, half, width - gKeyStyle.panelBorderWidth,
                    height - gKeyStyle.panelBorderWidth, innerRadius);
        cairo_set_source_rgba(cr, gKeyStyle.panelBorder.r, gKeyStyle.panelBorder.g, gKeyStyle.panelBorder.b,
                              gKeyStyle.panelBorder.a);
        cairo_set_line_width(cr, gKeyStyle.panelBorderWidth);
        cairo_set_line_join(cr, CAIRO_LINE_JOIN_ROUND);
        cairo_stroke(cr);
      }

      const auto& rects = layoutKeys(width);
      for (const auto& rect : rects) {
        const KeyDef& key = *rect.key;
        const bool selected = keySelected(key);
        const bool pressed = gState.pressedKey == &key;
        const KeyColorOverride* colorOverride = keyColorOverride(key);
        Rgba fill;
        Rgba textColor;
        if (selected) {
          fill = colorOverride != nullptr && colorOverride->selectedBackground.has_value()
              ? *colorOverride->selectedBackground
              : gKeyStyle.selectedFill;
          textColor = colorOverride != nullptr && colorOverride->selectedText.has_value()
              ? *colorOverride->selectedText
              : gKeyStyle.selectedText;
        } else {
          textColor = colorOverride != nullptr && colorOverride->text.has_value()
              ? *colorOverride->text
              : (key.function ? gKeyStyle.functionText : gKeyStyle.normalText);
          if (colorOverride != nullptr && colorOverride->background.has_value()) {
            fill = *colorOverride->background;
          } else {
            fill = key.function ? gKeyStyle.functionFill : gKeyStyle.normalFill;
          }
          if (pressed) {
            if (colorOverride != nullptr && colorOverride->pressedBackground.has_value()) {
              fill = *colorOverride->pressedBackground;
            } else if (colorOverride != nullptr && colorOverride->background.has_value()) {
              fill = mixColor(fill, textColor, 0.10);
            } else {
              fill = key.function ? gKeyStyle.functionPressedFill : gKeyStyle.normalPressedFill;
            }
            // The plugin's outline button uses primary/onPrimary while pressed.
            textColor = colorOverride != nullptr && colorOverride->pressedText.has_value()
                ? *colorOverride->pressedText
                : (key.function ? gKeyStyle.functionPressedText : gKeyStyle.normalPressedText);
          }
        }
        const Rgba keyBorder = colorOverride != nullptr && colorOverride->borderColor.has_value()
            ? *colorOverride->borderColor
            : ((selected || pressed) ? gKeyStyle.selectedFill : gKeyStyle.keyBorder);
        const double keyBorderWidth = colorOverride != nullptr && colorOverride->borderWidth.has_value()
            ? *colorOverride->borderWidth
            : gKeyStyle.keyBorderWidth;

        roundedRect(cr, rect.x, rect.y, rect.w, rect.h, gKeyStyle.keyRadius);
        cairo_set_source_rgba(cr, fill.r, fill.g, fill.b, fill.a * gKeyStyle.keyOpacity);
        cairo_fill(cr);
        if (keyBorderWidth > 0.0) {
          const double half = keyBorderWidth / 2.0;
          roundedRect(cr, rect.x + half, rect.y + half, rect.w - keyBorderWidth,
                      rect.h - keyBorderWidth,
                      std::max(0.0, gKeyStyle.keyRadius - half));
          cairo_set_source_rgba(cr, keyBorder.r, keyBorder.g, keyBorder.b, keyBorder.a);
          cairo_set_line_width(cr, keyBorderWidth);
          cairo_set_line_join(cr, CAIRO_LINE_JOIN_ROUND);
          cairo_stroke(cr);
        }

        bool drewIcon = false;
        if (!key.icon.empty() && gKeyStyle.bitmapIcons) {
          const auto glyph = bitmapIconGlyph(key.icon);
          if (glyph) {
            const std::string glyphText = utf8ForCodepoint(*glyph);
            CachedBitmap& cached = bitmapTextLayout(glyphText);
            if (cached.mask != nullptr) {
              drawBitmapMask(cr, cached.mask, cached.width, cached.height, textColor, rect);
              drewIcon = true;
            }
          }
        }
        if (!drewIcon && !key.icon.empty() && loadIconFont()) {
          CachedText& cached = iconLayout(key.icon);
          if (cached.layout != nullptr) {
            cairo_set_source_rgba(cr, textColor.r, textColor.g, textColor.b, textColor.a);
            cairo_move_to(cr, rect.x + (rect.w - cached.width) / 2.0,
                          rect.y + (rect.h - cached.height) / 2.0);
            pango_cairo_show_layout(cr, cached.layout);
            drewIcon = true;
          }
        }
        if (!drewIcon) {
          const std::string label = displayedLabel(key);
          if (!label.empty()) {
            bool drewBitmap = false;
            if (gKeyStyle.bitmapFont) {
              CachedBitmap& cached = bitmapTextLayout(label);
              if (cached.mask != nullptr) {
                drawBitmapMask(cr, cached.mask, cached.width, cached.height, textColor, rect);
                drewBitmap = true;
              }
            }
            if (!drewBitmap) {
              CachedText& cached = textLayout(label);
              cairo_set_source_rgba(cr, textColor.r, textColor.g, textColor.b, textColor.a);
              cairo_move_to(cr, rect.x + (rect.w - cached.width) / 2.0,
                            rect.y + (rect.h - cached.height) / 2.0);
              pango_cairo_show_layout(cr, cached.layout);
            }
          }
        }
      }
    };

    if (useGroup) {
      cairo_push_group(cr);
      drawContent();
      cairo_pop_group_to_source(cr);
      cairo_paint_with_alpha(cr, opacity);
    } else {
      drawContent();
    }
  }

  // ---------------------------------------------------------------------------
  // Actions and input events
  // ---------------------------------------------------------------------------

  void handleAction(const KeyDef& key) {
    switch (key.action) {
    case Action::Shift:
      gState.shift = !gState.shift;
      queueRedraw();
      break;
    case Action::Caps:
      gState.caps = !gState.caps;
      queueRedraw();
      break;
    case Action::Ctrl:
      gState.ctrl = !gState.ctrl;
      queueRedraw();
      break;
    case Action::Alt:
      gState.alt = !gState.alt;
      queueRedraw();
      break;
    case Action::Super:
      gState.super = !gState.super;
      queueRedraw();
      break;
    case Action::Page:
      gState.page = key.target;
      queueRedraw();
      break;
    case Action::Ime:
      if (!g_spawn_command_line_async("fcitx5-remote -t", nullptr)) {
        g_warning("tb321fu-keypad: cannot toggle input method with fcitx5-remote");
      }
      break;
    case Action::Hide:
      g_idle_add(hideKeyboardIdle, nullptr);
      break;
    case Action::Reserve:
      gState.reserve = !gState.reserve;
      saveReserve();
      applyLayerGeometry();
      queueRedraw();
      break;
    case Action::None:
      break;
    }
  }

  void onPressedAt(double x, double y) {
    if (!gState.visible) {
      return;
    }
    if (gState.pressedKey != nullptr) {
      releaseHeld();
      gState.pressedKey = nullptr;
    }
    const auto& rects = layoutKeys(gState.surfaceWidth);
    const KeyDef* key = hitKey(rects, x, y);
    if (key == nullptr) {
      queueRedraw();
      return;
    }

    gState.pressedKey = key;
    if (isCodeKey(*key)) {
      pressCode(*key);
    }
    queueRedraw();
  }

  void onReleasedAt(double x, double y) {
    if (!gState.visible) {
      return;
    }
    const KeyDef* pressed = gState.pressedKey;
    if (pressed == nullptr) {
      return;
    }

    const auto& rects = layoutKeys(gState.surfaceWidth);
    const KeyDef* released = hitKey(rects, x, y);
    gState.pressedKey = nullptr;

    if (isCodeKey(*pressed)) {
      releaseHeld();
      queueRedraw();
      return;
    }

    if (released == pressed) {
      handleAction(*pressed);
    }
    queueRedraw();
  }

  void onCancelledInput() {
    if (gState.pressedKey != nullptr) {
      releaseHeld();
      gState.pressedKey = nullptr;
      queueRedraw();
    }
  }

  void scheduleReload() {
    if (gState.reloadSource == 0) {
      gState.reloadSource = g_timeout_add(300, [](gpointer) -> gboolean {
        gState.reloadSource = 0;
        loadThemeData();
        applyLayerGeometry();
        queueRedraw();
        return G_SOURCE_REMOVE;
      }, nullptr);
    }
  }

  void onFileChanged(GFileMonitor*, GFile*, GFile*, GFileMonitorEvent, gpointer) {
    scheduleReload();
  }

  void watchDirectory(const std::string& path, GFileMonitor** slot) {
    GFile* file = g_file_new_for_path(path.c_str());
    GError* error = nullptr;
    GFileMonitor* monitor = g_file_monitor_directory(file, G_FILE_MONITOR_WATCH_MOVES, nullptr, &error);
    g_object_unref(file);
    if (monitor == nullptr) {
      if (error != nullptr) {
        g_message("tb321fu-keypad: cannot watch %s: %s", path.c_str(), error->message);
        g_error_free(error);
      }
      return;
    }
    *slot = monitor;
    g_signal_connect(monitor, "changed", G_CALLBACK(onFileChanged), nullptr);
  }

  // ---------------------------------------------------------------------------
  // UMBRIEL overlay detection
  // ---------------------------------------------------------------------------

  std::string umbrielProgram() {
    gchar* found = g_find_program_in_path("umbriel");
    if (found != nullptr) {
      std::string result(found);
      g_free(found);
      return result;
    }
    if (g_file_test("/run/current-system/sw/bin/umbriel", G_FILE_TEST_IS_EXECUTABLE)) {
      return "/run/current-system/sw/bin/umbriel";
    }
    return {};
  }

  bool requiresOverlayKeyboard(std::string_view name) {
    // Only real shell panels/launchers should take the keyboard into the
    // non-reserve overlay mode. OSDs, notifications, tooltips and input-method
    // surfaces appear transiently (for example on input-method or workspace
    // switches) and must not make the reserve key flip back and forth.
    return name == "noctalia-panel" || name == "noctalia-attached-panel" || name == "vicinae";
  }

  bool parseWindowsSnapshot(const std::string& line) {
    JsonParser* parser = json_parser_new();
    GError* error = nullptr;
    if (!json_parser_load_from_data(parser, line.c_str(), -1, &error)) {
      if (error != nullptr) {
        g_debug("tb321fu-keypad: invalid UMBRIEL window event: %s", error->message);
        g_error_free(error);
      }
      g_object_unref(parser);
      return false;
    }

    JsonNode* root = json_parser_get_root(parser);
    JsonNode* arrayNode = nullptr;
    if (root != nullptr && JSON_NODE_HOLDS_ARRAY(root)) {
      arrayNode = root;
    } else if (root != nullptr && JSON_NODE_HOLDS_OBJECT(root)) {
      JsonObject* object = json_node_get_object(root);
      const char* event = json_object_has_member(object, "event") ? json_object_get_string_member(object, "event") : nullptr;
      if (event != nullptr && std::string_view(event) != "windows") {
        g_object_unref(parser);
        return false;
      }
      for (const char* member : {"data", "ok"}) {
        if (json_object_has_member(object, member)) {
          JsonNode* candidate = json_object_get_member(object, member);
          if (candidate != nullptr && JSON_NODE_HOLDS_ARRAY(candidate)) {
            arrayNode = candidate;
            break;
          }
        }
      }
    }

    if (arrayNode == nullptr) {
      g_object_unref(parser);
      return false;
    }

    bool fullscreen = false;
    JsonArray* array = json_node_get_array(arrayNode);
    const guint length = json_array_get_length(array);
    for (guint i = 0; i < length; ++i) {
      JsonNode* entryNode = json_array_get_element(array, i);
      if (entryNode == nullptr || !JSON_NODE_HOLDS_OBJECT(entryNode)) {
        continue;
      }
      JsonObject* entry = json_node_get_object(entryNode);
      const bool visible = json_object_has_member(entry, "visible")
          && json_object_get_boolean_member(entry, "visible");
      const bool isFullscreen = json_object_has_member(entry, "fullscreen")
          && json_object_get_boolean_member(entry, "fullscreen");
      if (visible && isFullscreen) {
        fullscreen = true;
        break;
      }
    }

    g_object_unref(parser);
    gState.fullscreenKnown = true;
    if (gState.hasFullscreen != fullscreen) {
      gState.hasFullscreen = fullscreen;
      applyLayerGeometry();
    }
    return true;
  }

  void refreshFullscreenStateSync() {
    const std::string program = umbrielProgram();
    if (program.empty()) {
      return;
    }
    gchar* argv[] = {
        const_cast<gchar*>(program.c_str()),
        const_cast<gchar*>("windows"),
        const_cast<gchar*>("--json"),
        nullptr,
    };
    gchar* output = nullptr;
    GError* error = nullptr;
    gint status = 0;
    if (!g_spawn_sync(nullptr, argv, nullptr, G_SPAWN_SEARCH_PATH, nullptr, nullptr, &output, nullptr, &status, &error)) {
      if (error != nullptr) {
        g_debug("tb321fu-keypad: cannot query UMBRIEL windows: %s", error->message);
        g_error_free(error);
      }
      g_free(output);
      return;
    }
    if (status == 0 && output != nullptr) {
      parseWindowsSnapshot(output);
    }
    g_free(output);
  }

  bool parseLayersSnapshot(const std::string& line) {
    JsonParser* parser = json_parser_new();
    GError* error = nullptr;
    if (!json_parser_load_from_data(parser, line.c_str(), -1, &error)) {
      if (error != nullptr) {
        g_debug("tb321fu-keypad: invalid UMBRIEL layer event: %s", error->message);
        g_error_free(error);
      }
      g_object_unref(parser);
      return false;
    }

    JsonNode* root = json_parser_get_root(parser);
    JsonNode* arrayNode = nullptr;
    if (root != nullptr && JSON_NODE_HOLDS_ARRAY(root)) {
      arrayNode = root;
    } else if (root != nullptr && JSON_NODE_HOLDS_OBJECT(root)) {
      JsonObject* object = json_node_get_object(root);
      const char* event = json_object_has_member(object, "event") ? json_object_get_string_member(object, "event") : nullptr;
      if (event != nullptr && std::string_view(event) == "windows") {
        g_object_unref(parser);
        return parseWindowsSnapshot(line);
      }
      if (event != nullptr && std::string_view(event) != "layers") {
        g_object_unref(parser);
        return false;
      }
      for (const char* member : {"data", "ok"}) {
        if (json_object_has_member(object, member)) {
          JsonNode* candidate = json_object_get_member(object, member);
          if (candidate != nullptr && JSON_NODE_HOLDS_ARRAY(candidate)) {
            arrayNode = candidate;
            break;
          }
        }
      }
    }

    if (arrayNode == nullptr) {
      g_object_unref(parser);
      return false;
    }

    bool overlay = false;
    JsonArray* array = json_node_get_array(arrayNode);
    const guint length = json_array_get_length(array);
    for (guint i = 0; i < length; ++i) {
      JsonNode* entryNode = json_array_get_element(array, i);
      if (entryNode == nullptr || !JSON_NODE_HOLDS_OBJECT(entryNode)) {
        continue;
      }
      JsonObject* entry = json_node_get_object(entryNode);
      if (json_object_has_member(entry, "layer")) {
        const char* layer = json_object_get_string_member(entry, "layer");
        const bool mapped = json_object_has_member(entry, "mapped")
            && json_object_get_boolean_member(entry, "mapped");
        const char* namespaceValue = json_object_has_member(entry, "namespace")
            ? json_object_get_string_member(entry, "namespace")
            : nullptr;
        if (mapped && layer != nullptr && std::string_view(layer) == "overlay"
            && namespaceValue != nullptr && requiresOverlayKeyboard(namespaceValue)) {
          overlay = true;
          break;
        }
      }
    }

    g_object_unref(parser);
    gState.overlayKnown = true;
    if (gState.hasOverlay != overlay) {
      gState.hasOverlay = overlay;
      applyLayerGeometry();
    }
    return true;
  }

  void refreshOverlayStateSync() {
    const std::string program = umbrielProgram();
    if (program.empty()) {
      return;
    }
    gchar* argv[] = {
        const_cast<gchar*>(program.c_str()),
        const_cast<gchar*>("layers"),
        const_cast<gchar*>("--json"),
        nullptr,
    };
    gchar* output = nullptr;
    GError* error = nullptr;
    gint status = 0;
    if (!g_spawn_sync(nullptr, argv, nullptr, G_SPAWN_SEARCH_PATH, nullptr, nullptr, &output, nullptr, &status, &error)) {
      if (error != nullptr) {
        g_debug("tb321fu-keypad: cannot query UMBRIEL layers: %s", error->message);
        g_error_free(error);
      }
      g_free(output);
      return;
    }
    if (status == 0 && output != nullptr) {
      parseLayersSnapshot(output);
    }
    g_free(output);
  }

  void readLayerLine();
  void startLayerSubscription();

  gboolean retryLayerSubscription(gpointer) {
    gState.layerRetrySource = 0;
    startLayerSubscription();
    return G_SOURCE_REMOVE;
  }

  void stopLayerSubscription() {
    if (gState.layerStream != nullptr) {
      g_clear_object(&gState.layerStream);
    }
    if (gState.layerSubprocess != nullptr) {
      g_subprocess_force_exit(gState.layerSubprocess);
      g_clear_object(&gState.layerSubprocess);
    }
  }

  void onLayerLine(GObject* source, GAsyncResult* result, gpointer) {
    GError* error = nullptr;
    gsize length = 0;
    gchar* line = g_data_input_stream_read_line_finish(G_DATA_INPUT_STREAM(source), result, &length, &error);
    if (line != nullptr) {
      parseLayersSnapshot(std::string(line, length));
      g_free(line);
      readLayerLine();
      return;
    }
    if (error != nullptr) {
      g_debug("tb321fu-keypad: UMBRIEL layer subscription ended: %s", error->message);
      g_error_free(error);
    }
    stopLayerSubscription();
    if (gState.layerRetrySource == 0) {
      gState.layerRetrySource = g_timeout_add_seconds(2, retryLayerSubscription, nullptr);
    }
  }

  void readLayerLine() {
    if (gState.layerStream == nullptr) {
      return;
    }
    g_data_input_stream_read_line_async(gState.layerStream, G_PRIORITY_DEFAULT, nullptr, onLayerLine, nullptr);
  }

  void startLayerSubscription() {
    if (gState.layerSubprocess != nullptr) {
      return;
    }
    const std::string program = umbrielProgram();
    if (program.empty()) {
      return;
    }
    gchar* argv[] = {
        const_cast<gchar*>(program.c_str()),
        const_cast<gchar*>("subscribe"),
        const_cast<gchar*>("layers,windows"),
        nullptr,
    };
    GError* error = nullptr;
    GSubprocess* process = g_subprocess_newv(
        argv,
        static_cast<GSubprocessFlags>(G_SUBPROCESS_FLAGS_STDOUT_PIPE | G_SUBPROCESS_FLAGS_STDERR_SILENCE),
        &error);
    if (process == nullptr) {
      if (error != nullptr) {
        g_debug("tb321fu-keypad: cannot subscribe to UMBRIEL layers: %s", error->message);
        g_error_free(error);
      }
      if (gState.layerRetrySource == 0) {
        gState.layerRetrySource = g_timeout_add_seconds(2, retryLayerSubscription, nullptr);
      }
      return;
    }
    GInputStream* pipe = g_subprocess_get_stdout_pipe(process);
    GDataInputStream* stream = g_data_input_stream_new(pipe);
    g_data_input_stream_set_newline_type(stream, G_DATA_STREAM_NEWLINE_TYPE_LF);
    gState.layerSubprocess = process;
    gState.layerStream = stream;
    readLayerLine();
  }

  // ---------------------------------------------------------------------------
  // Native Wayland layer-shell backend
  // ---------------------------------------------------------------------------

  const wl_buffer_listener bufferListener = {
      .release = [](void* data, wl_buffer*) {
        auto* buffer = static_cast<ShmBuffer*>(data);
        buffer->busy = false;
        if (gState.pendingRedraw && gState.visible) {
          gState.pendingRedraw = false;
          renderAndCommit();
        }
      },
  };

  bool anyBufferBusy() {
    for (const auto& buffer : gState.buffers) {
      if (buffer.buffer != nullptr && buffer.busy) {
        return true;
      }
    }
    return false;
  }

  void destroyBuffers() {
    for (auto& buffer : gState.buffers) {
      if (buffer.buffer != nullptr) {
        wl_buffer_destroy(buffer.buffer);
        buffer.buffer = nullptr;
      }
      if (buffer.data != nullptr) {
        munmap(buffer.data, buffer.size);
        buffer.data = nullptr;
      }
      buffer.size = 0;
      buffer.width = 0;
      buffer.height = 0;
      buffer.stride = 0;
      buffer.scale = 0;
      buffer.busy = false;
    }
    gState.buffersCreated = false;
  }

  bool ensureBuffers() {
    if (gState.shm == nullptr || gState.surfaceWidth <= 0 || gState.surfaceHeight <= 0) {
      return false;
    }
    const int scale = std::max(1, gState.outputScale);
    const int pixelWidth = gState.surfaceWidth * scale;
    const int pixelHeight = gState.surfaceHeight * scale;
    const int stride = cairo_format_stride_for_width(CAIRO_FORMAT_ARGB32, pixelWidth);
    const size_t size = static_cast<size_t>(stride) * static_cast<size_t>(pixelHeight);

    bool matches = gState.buffersCreated;
    if (matches) {
      for (const auto& buffer : gState.buffers) {
        if (buffer.buffer == nullptr || buffer.width != pixelWidth || buffer.height != pixelHeight
            || buffer.scale != scale || buffer.stride != stride) {
          matches = false;
          break;
        }
      }
    }
    if (matches) {
      return true;
    }
    if (anyBufferBusy()) {
      return false;
    }
    destroyBuffers();

    for (auto& buffer : gState.buffers) {
      const int fd = memfd_create("tb321fu-keypad", MFD_CLOEXEC);
      if (fd < 0) {
        g_warning("tb321fu-keypad: memfd_create failed: %s", g_strerror(errno));
        destroyBuffers();
        return false;
      }
      if (ftruncate(fd, static_cast<off_t>(size)) != 0) {
        g_warning("tb321fu-keypad: ftruncate failed: %s", g_strerror(errno));
        close(fd);
        destroyBuffers();
        return false;
      }
      void* data = mmap(nullptr, size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
      if (data == MAP_FAILED) {
        g_warning("tb321fu-keypad: mmap failed: %s", g_strerror(errno));
        close(fd);
        destroyBuffers();
        return false;
      }
      wl_shm_pool* pool = wl_shm_create_pool(gState.shm, fd, static_cast<int32_t>(size));
      wl_buffer* wlBuffer = pool != nullptr
          ? wl_shm_pool_create_buffer(pool, 0, pixelWidth, pixelHeight, stride, WL_SHM_FORMAT_ARGB8888)
          : nullptr;
      if (pool != nullptr) {
        wl_shm_pool_destroy(pool);
      }
      close(fd);
      if (wlBuffer == nullptr) {
        g_warning("tb321fu-keypad: cannot create wl_shm buffer");
        munmap(data, size);
        destroyBuffers();
        return false;
      }
      buffer.buffer = wlBuffer;
      buffer.data = data;
      buffer.size = size;
      buffer.width = pixelWidth;
      buffer.height = pixelHeight;
      buffer.stride = stride;
      buffer.scale = scale;
      buffer.busy = false;
      wl_buffer_add_listener(wlBuffer, &bufferListener, &buffer);
    }
    gState.buffersCreated = true;
    return true;
  }

  bool drawIntoBuffer(ShmBuffer& buffer) {
    cairo_surface_t* surface = cairo_image_surface_create_for_data(
        static_cast<unsigned char*>(buffer.data), CAIRO_FORMAT_ARGB32, buffer.width, buffer.height, buffer.stride);
    if (cairo_surface_status(surface) != CAIRO_STATUS_SUCCESS) {
      cairo_surface_destroy(surface);
      return false;
    }
    cairo_t* cr = cairo_create(surface);
    cairo_scale(cr, buffer.scale, buffer.scale);
    drawKeyboard(cr, gState.surfaceWidth, gState.surfaceHeight);
    cairo_destroy(cr);
    cairo_surface_flush(surface);
    cairo_surface_destroy(surface);
    return true;
  }

  void renderAndCommit() {
    if (!gState.visible || gState.surface == nullptr || gState.surfaceWidth <= 0 || gState.surfaceHeight <= 0) {
      if (gState.visible) {
        gState.pendingRedraw = true;
      }
      return;
    }
    if (!ensureBuffers()) {
      gState.pendingRedraw = true;
      return;
    }
    ShmBuffer* target = nullptr;
    for (auto& buffer : gState.buffers) {
      if (buffer.buffer != nullptr && !buffer.busy) {
        target = &buffer;
        break;
      }
    }
    if (target == nullptr) {
      gState.pendingRedraw = true;
      return;
    }
    warmupTextCache();
    if (!drawIntoBuffer(*target)) {
      gState.pendingRedraw = true;
      return;
    }
    target->busy = true;
    wl_surface_set_buffer_scale(gState.surface, gState.outputScale);
    wl_surface_attach(gState.surface, target->buffer, 0, 0);
    wl_surface_damage_buffer(gState.surface, 0, 0, target->width, target->height);
    wl_surface_commit(gState.surface);
    wl_display_flush(gState.display);
    gState.pendingRedraw = false;
  }

  const zwlr_layer_surface_v1_listener layerSurfaceListener = {
      .configure = [](void*, zwlr_layer_surface_v1* layerSurface, uint32_t serial, uint32_t width, uint32_t height) {
        zwlr_layer_surface_v1_ack_configure(layerSurface, serial);
        if (width > 0) {
          gState.surfaceWidth = static_cast<int>(width);
        }
        if (height > 0) {
          gState.surfaceHeight = static_cast<int>(height);
        }
        gState.pendingRedraw = true;
        if (gState.visible) {
          renderAndCommit();
        }
      },
      .closed = [](void*, zwlr_layer_surface_v1*) {
        gState.visible = false;
        gState.pendingRedraw = false;
      },
  };

  void updateOutputScale(int factor) {
    if (factor <= 0) {
      return;
    }
    if (gState.outputScale != factor) {
      gState.outputScale = factor;
      clearTextCache();
    }
    if (gState.surface != nullptr) {
      wl_surface_set_buffer_scale(gState.surface, factor);
      gState.pendingRedraw = true;
      if (gState.visible) {
        renderAndCommit();
      }
    }
  }

  const wl_output_listener outputListener = {
      .geometry = [](void*, wl_output*, int32_t, int32_t, int32_t, int32_t, int32_t, const char*, const char*,
                     int32_t) {},
      .mode = [](void*, wl_output*, uint32_t, int32_t, int32_t, int32_t) {},
      .done = [](void*, wl_output*) {},
      .scale = [](void*, wl_output*, int32_t factor) { updateOutputScale(factor); },
      .name = nullptr,
      .description = nullptr,
  };

  void pointerEnter(void*, wl_pointer*, uint32_t, wl_surface*, wl_fixed_t x, wl_fixed_t y) {
    gState.pointerX = wl_fixed_to_double(x);
    gState.pointerY = wl_fixed_to_double(y);
  }

  void pointerLeave(void*, wl_pointer*, uint32_t, wl_surface*) {
    if (gState.pointerDown) {
      gState.pointerDown = false;
      onCancelledInput();
    }
  }

  void pointerMotion(void*, wl_pointer*, uint32_t, wl_fixed_t x, wl_fixed_t y) {
    gState.pointerX = wl_fixed_to_double(x);
    gState.pointerY = wl_fixed_to_double(y);
  }

  void pointerButton(void*, wl_pointer*, uint32_t, uint32_t, uint32_t button, uint32_t state) {
    if (button != BTN_LEFT) {
      return;
    }
    if (state == WL_POINTER_BUTTON_STATE_PRESSED) {
      gState.pointerDown = true;
      onPressedAt(gState.pointerX, gState.pointerY);
    } else if (state == WL_POINTER_BUTTON_STATE_RELEASED) {
      gState.pointerDown = false;
      onReleasedAt(gState.pointerX, gState.pointerY);
    }
  }

  void pointerAxis(void*, wl_pointer*, uint32_t, uint32_t, wl_fixed_t) {}

  const wl_pointer_listener pointerListener = {
      .enter = pointerEnter,
      .leave = pointerLeave,
      .motion = pointerMotion,
      .button = pointerButton,
      .axis = pointerAxis,
      .frame = nullptr,
      .axis_source = nullptr,
      .axis_stop = nullptr,
      .axis_discrete = nullptr,
      .axis_value120 = nullptr,
      .axis_relative_direction = nullptr,
      .warp = nullptr,
  };

  void touchDown(void*, wl_touch*, uint32_t, uint32_t, wl_surface* surface, int32_t id, wl_fixed_t x, wl_fixed_t y) {
    if (surface != gState.surface || gState.activeTouchId != -1) {
      return;
    }
    gState.activeTouchId = id;
    gState.touchX = wl_fixed_to_double(x);
    gState.touchY = wl_fixed_to_double(y);
    onPressedAt(gState.touchX, gState.touchY);
  }

  void touchUp(void*, wl_touch*, uint32_t, uint32_t, int32_t id) {
    if (id != gState.activeTouchId) {
      return;
    }
    onReleasedAt(gState.touchX, gState.touchY);
    gState.activeTouchId = -1;
  }

  void touchMotion(void*, wl_touch*, uint32_t, int32_t id, wl_fixed_t x, wl_fixed_t y) {
    if (id != gState.activeTouchId) {
      return;
    }
    gState.touchX = wl_fixed_to_double(x);
    gState.touchY = wl_fixed_to_double(y);
  }

  void touchFrame(void*, wl_touch*) {}

  void touchCancel(void*, wl_touch*) {
    if (gState.activeTouchId != -1) {
      gState.activeTouchId = -1;
      onCancelledInput();
    }
  }

  const wl_touch_listener touchListener = {
      .down = touchDown,
      .up = touchUp,
      .motion = touchMotion,
      .frame = touchFrame,
      .cancel = touchCancel,
      .shape = nullptr,
      .orientation = nullptr,
  };

  void seatCapabilities(void*, wl_seat* seat, uint32_t capabilities) {
    if ((capabilities & WL_SEAT_CAPABILITY_POINTER) != 0 && gState.pointer == nullptr) {
      gState.pointer = wl_seat_get_pointer(seat);
      wl_pointer_add_listener(gState.pointer, &pointerListener, nullptr);
    }
    if ((capabilities & WL_SEAT_CAPABILITY_TOUCH) != 0 && gState.touch == nullptr) {
      gState.touch = wl_seat_get_touch(seat);
      wl_touch_add_listener(gState.touch, &touchListener, nullptr);
    }
  }

  void seatName(void*, wl_seat*, const char*) {}

  const wl_seat_listener seatListener = {
      .capabilities = seatCapabilities,
      .name = seatName,
  };

  void registryGlobal(
      void*, wl_registry* registry, uint32_t name, const char* interface, uint32_t version
  ) {
    if (std::strcmp(interface, wl_compositor_interface.name) == 0) {
      gState.compositor = static_cast<wl_compositor*>(
          wl_registry_bind(registry, name, &wl_compositor_interface, std::min<uint32_t>(version, 4)));
    } else if (std::strcmp(interface, wl_shm_interface.name) == 0) {
      gState.shm = static_cast<wl_shm*>(wl_registry_bind(registry, name, &wl_shm_interface, 1));
    } else if (std::strcmp(interface, zwlr_layer_shell_v1_interface.name) == 0) {
      gState.layerShell = static_cast<zwlr_layer_shell_v1*>(
          wl_registry_bind(registry, name, &zwlr_layer_shell_v1_interface, std::min<uint32_t>(version, 4)));
    } else if (std::strcmp(interface, wl_seat_interface.name) == 0 && gState.seat == nullptr) {
      gState.seat = static_cast<wl_seat*>(
          wl_registry_bind(registry, name, &wl_seat_interface, std::min<uint32_t>(version, 1)));
      wl_seat_add_listener(gState.seat, &seatListener, nullptr);
    } else if (std::strcmp(interface, wl_output_interface.name) == 0 && gState.output == nullptr) {
      gState.output = static_cast<wl_output*>(
          wl_registry_bind(registry, name, &wl_output_interface, std::min<uint32_t>(version, 2)));
      wl_output_add_listener(gState.output, &outputListener, nullptr);
    }
  }

  void registryGlobalRemove(void*, wl_registry*, uint32_t) {}

  const wl_registry_listener registryListener = {
      .global = registryGlobal,
      .global_remove = registryGlobalRemove,
  };

  void quitForWaylandLoss() {
    g_warning("tb321fu-keypad: Wayland connection lost; exiting");
    if (gState.app != nullptr) {
      g_application_quit(G_APPLICATION(gState.app));
    }
  }

  gboolean onWaylandIo(GIOChannel*, GIOCondition condition, gpointer) {
    if ((condition & (G_IO_HUP | G_IO_ERR)) != 0) {
      quitForWaylandLoss();
      return G_SOURCE_REMOVE;
    }
    if (wl_display_dispatch(gState.display) < 0) {
      quitForWaylandLoss();
      return G_SOURCE_REMOVE;
    }
    return G_SOURCE_CONTINUE;
  }

  bool initWayland() {
    gState.display = wl_display_connect(nullptr);
    if (gState.display == nullptr) {
      g_warning("tb321fu-keypad: cannot connect to Wayland display");
      return false;
    }
    gState.registry = wl_display_get_registry(gState.display);
    wl_registry_add_listener(gState.registry, &registryListener, nullptr);
    if (wl_display_roundtrip(gState.display) < 0 || wl_display_roundtrip(gState.display) < 0) {
      g_warning("tb321fu-keypad: Wayland registry roundtrip failed");
      return false;
    }
    if (gState.compositor == nullptr || gState.shm == nullptr || gState.layerShell == nullptr) {
      g_warning("tb321fu-keypad: compositor lacks wl_compositor/wl_shm/zwlr_layer_shell_v1");
      return false;
    }
    GIOChannel* channel = g_io_channel_unix_new(wl_display_get_fd(gState.display));
    g_io_channel_set_encoding(channel, nullptr, nullptr);
    g_io_channel_set_buffered(channel, FALSE);
    gState.waylandWatchId = g_io_add_watch(
        channel, static_cast<GIOCondition>(G_IO_IN | G_IO_HUP | G_IO_ERR), onWaylandIo, nullptr);
    g_io_channel_unref(channel);
    return true;
  }

  bool createLayerSurface() {
    if (gState.compositor == nullptr || gState.layerShell == nullptr) {
      return false;
    }
    gState.surface = wl_compositor_create_surface(gState.compositor);
    if (gState.surface == nullptr) {
      return false;
    }
    wl_surface_set_buffer_scale(gState.surface, gState.outputScale);
    gState.layerSurface = zwlr_layer_shell_v1_get_layer_surface(
        gState.layerShell, gState.surface, nullptr,
        (gState.hasOverlay || gState.hasFullscreen) ? ZWLR_LAYER_SHELL_V1_LAYER_OVERLAY
                                                    : ZWLR_LAYER_SHELL_V1_LAYER_TOP,
        "tb321fu-keypad");
    if (gState.layerSurface == nullptr) {
      wl_surface_destroy(gState.surface);
      gState.surface = nullptr;
      return false;
    }
    zwlr_layer_surface_v1_add_listener(gState.layerSurface, &layerSurfaceListener, nullptr);
    zwlr_layer_surface_v1_set_anchor(
        gState.layerSurface,
        ZWLR_LAYER_SURFACE_V1_ANCHOR_BOTTOM | ZWLR_LAYER_SURFACE_V1_ANCHOR_LEFT
            | ZWLR_LAYER_SURFACE_V1_ANCHOR_RIGHT);
    zwlr_layer_surface_v1_set_keyboard_interactivity(
        gState.layerSurface, ZWLR_LAYER_SURFACE_V1_KEYBOARD_INTERACTIVITY_NONE);
    zwlr_layer_surface_v1_set_size(gState.layerSurface, 0, static_cast<uint32_t>(kPanelHeight));
    applyLayerGeometry();
    return true;
  }

  // ---------------------------------------------------------------------------
  // Window lifecycle
  // ---------------------------------------------------------------------------

  void showKeyboard() {
    loadReserve();
    if (!gState.overlayKnown) {
      refreshOverlayStateSync();
    }
    if (!gState.fullscreenKnown) {
      refreshFullscreenStateSync();
    }
    ensureUinput();
    if (gState.visible) {
      return;
    }
    gState.animProgress = 1.0;
    resetKeyboardState();
    // A hidden layer surface does not reliably get a fresh configure while a
    // fullscreen window covers the top layer. Recreate the surface so every
    // open follows the initial-commit/configure path and always maps.
    if (gState.layerSurface != nullptr) {
      zwlr_layer_surface_v1_destroy(gState.layerSurface);
      gState.layerSurface = nullptr;
    }
    if (gState.surface != nullptr) {
      wl_surface_destroy(gState.surface);
      gState.surface = nullptr;
    }
    gState.surfaceWidth = 0;
    gState.surfaceHeight = 0;
    gState.visible = true;
    gState.pendingRedraw = true;
    warmupTextCache();
    if (!createLayerSurface()) {
      gState.visible = false;
    }
  }

  void onActivate(GApplication*, gpointer) {
    if (gState.layerSurface == nullptr) {
      showKeyboard();
      return;
    }
    if (gState.visible) {
      beginHide();
    } else {
      showKeyboard();
    }
  }

  void onShutdown(GApplication*, gpointer) {
    stopLayerSubscription();
    if (gState.layerRetrySource != 0) {
      g_source_remove(gState.layerRetrySource);
      gState.layerRetrySource = 0;
    }
    if (gState.reloadSource != 0) {
      g_source_remove(gState.reloadSource);
      gState.reloadSource = 0;
    }
    releaseHeld();
    if (gState.uinputFd >= 0) {
      syncInput();
      ioctl(gState.uinputFd, UI_DEV_DESTROY);
      close(gState.uinputFd);
      gState.uinputFd = -1;
    }
    if (gState.waylandWatchId != 0) {
      g_source_remove(gState.waylandWatchId);
      gState.waylandWatchId = 0;
    }
    destroyBuffers();
    if (gState.layerSurface != nullptr) {
      zwlr_layer_surface_v1_destroy(gState.layerSurface);
      gState.layerSurface = nullptr;
    }
    if (gState.surface != nullptr) {
      wl_surface_destroy(gState.surface);
      gState.surface = nullptr;
    }
    if (gState.display != nullptr) {
      wl_display_disconnect(gState.display);
      gState.display = nullptr;
    }
    gState.app = nullptr;
  }

  void onStartup(GApplication* app, gpointer) {
    gState.app = app;
    gRows = buildRows();
    loadReserve();
    loadThemeData();
    const std::string styleDir = configHome() + "/tb321fu-keypad";
    g_mkdir_with_parents(styleDir.c_str(), 0755);
    watchDirectory(dataHome() + "/color-schemes", &gState.colorsMonitor);
    watchDirectory(stateHome() + "/noctalia", &gState.settingsMonitor);
    watchDirectory(styleDir, &gState.styleMonitor);
    gState.animProgress = 1.0;
    startLayerSubscription();
    refreshOverlayStateSync();
    refreshFullscreenStateSync();
    if (!initWayland()) {
      return;
    }
    g_application_hold(G_APPLICATION(app));
  }

} // namespace

int main(int argc, char** argv) {
  GApplication* app = g_application_new("dev.tb321fu.Keypad", G_APPLICATION_DEFAULT_FLAGS);
  g_signal_connect(app, "startup", G_CALLBACK(onStartup), nullptr);
  g_signal_connect(app, "activate", G_CALLBACK(onActivate), nullptr);
  g_signal_connect(app, "shutdown", G_CALLBACK(onShutdown), nullptr);
  const int status = g_application_run(G_APPLICATION(app), argc, argv);
  g_object_unref(app);
  return status;
}
