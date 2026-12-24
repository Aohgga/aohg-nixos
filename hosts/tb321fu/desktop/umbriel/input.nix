# TB321FU：umbriel 覆盖——input。
{ config, ... }:
{
  aohg.home.users.${config.aohg.home.primaryUser}.programs.umbriel.settings = {
    input.touch.enabled = true;
  };
}
