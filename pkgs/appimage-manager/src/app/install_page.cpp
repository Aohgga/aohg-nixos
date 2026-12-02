#include "app/application.h"

#include <string>

namespace aim {

void Application::buildInstallUi(){
  const bool installed = m_installed;
  // The state is derived instead of toggled after install: the apps-directory watcher
  // rebuilds this view within a second, and one-shot setVisible() calls were rolled
  // back to the pre-install layout, which is why the second click was needed.
  const bool finished = m_installedApp.has_value();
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
                  .text = finished
                      ? i18n::tr("notice.installed-prefix") + m_installedApp->appimagePath.filename().string() + i18n::tr("install.status.desktop") +
                            (m_installedApp->desktopPath.empty()
                                 ? std::string(i18n::tr("install.status.no-desktop"))
                                 : m_installedApp->desktopPath.filename().string())
                      : installed ? std::string(i18n::tr("install.status.installed"))
                                  : i18n::tr("install.status.copy-to") + m_config.installDir +
                                        i18n::tr("install.status.entry-suffix"),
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
                          .text = i18n::tr("install.title"),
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
                  .tooltip = i18n::tr("common.close"),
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
                  .text = finished ? i18n::tr("common.close") : i18n::tr("common.cancel"),
                  .variant = ButtonVariant::Default,
                  .minWidth = 88.0F,
                  .onClick = [this] { m_running = false; },
              }
          ),
          ui::button(
              {
                  .out = &m_keep,
                  .text = i18n::tr("install.keep-both"),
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
                  .visible = installed && !finished,
                  .onClick = [this] { install(InstallMode::KeepBoth); },
              }
          ),
          ui::button(
              {
                  .out = &m_install,
                  .text = installed ? i18n::tr("install.replace") : i18n::tr("common.install"),
                  .variant = ButtonVariant::Primary,
                  .minWidth = 96.0F,
                  .visible = !finished,
                  .onClick = [this] { install(m_installed ? InstallMode::Replace : InstallMode::Install); },
              }
          ),
          ui::button(
              {
                  .out = &m_run,
                  .text = i18n::tr("menu.run"),
                  .variant = ButtonVariant::Primary,
                  .minWidth = 96.0F,
                  .visible = finished,
                  .onClick = [this] {
                    if (!m_installedApp.has_value()) {
                      return;
                    }
                    if (!m_installer.launch(*m_installedApp)) {
                      m_status->setText(i18n::tr("notice.launch-failed"));
                      return;
                    }
                    m_running = false;
                  },
              }
          )
      )
  );
}

void Application::install(InstallMode mode){
  AIM_LOG("install: mode=%d source=%s", static_cast<int>(mode), m_info->path.c_str());
  const auto result = m_installer.install(*m_info, mode);
  if (result.ok) {
    InstalledApp app;
    app.name = m_info->name;
    app.slug = result.installedAppImage.stem().string();
    app.appimagePath = result.installedAppImage;
    app.desktopPath = result.installedDesktop;
    m_installedApp = app;
    m_installed = true;
    AIM_LOG(
        "install: ok appimage=%s desktop=%s", result.installedAppImage.c_str(), result.installedDesktop.c_str()
    );
    // Rebuild instead of poking the buttons: buildInstallUi derives the finished
    // state from m_installedApp, so the apps-directory watcher cannot roll it back.
    m_pendingRefresh = true;
    if (m_config.autoRun) {
      m_installer.launch(app);
    }
  } else {
    AIM_LOG("install: failed: %s", result.message.c_str());
    if (m_status != nullptr) {
      m_status->setText(i18n::tr("notice.install-failed") + result.message);
    }
  }
  m_surface->requestLayout();
  m_surface->requestRedraw();
}

} // namespace aim
