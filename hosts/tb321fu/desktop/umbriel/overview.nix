# TB321FU：umbriel 覆盖——overview。
{ config, lib, ... }:
{
  aohg.home.users.${config.aohg.home.primaryUser}.programs.umbriel.settings = {
    # 旧 TB 配置未写该键，按 umbriel 默认值 true 保留。
    overview.right_button_pan = lib.mkForce true;
  };
}
