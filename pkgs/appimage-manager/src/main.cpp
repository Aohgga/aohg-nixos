#include "app/app.h"
#include "core/application_identity.h"

#include <cstdio>
#include <optional>
#include <string>

int main(int argc, char* argv[]) {
  setApplicationIdentity({.name = "appimage-manager", .envPrefix = "APPIMAGE_MANAGER"});
  std::optional<std::string> path;
  if (argc >= 2) {
    path = argv[1];
  }
  return aim::runApplication(path);
}
