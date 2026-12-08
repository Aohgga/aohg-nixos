{ zen-browser, ... }:
{
  environment.systemPackages = [
    zen-browser
  ];
    aohg.persistence.home.directories = [
      ".config/zen"
    ];
}
