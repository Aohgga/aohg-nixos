# TB321FU：umbriel 覆盖——output。
{ config, ... }:
{
  aohg.home.users.${config.aohg.home.primaryUser}.programs.umbriel.settings = {
    output = {
      "DSI-1" = {
        enabled = true;
        focus_at_startup = true;
        min_workspaces = 1;
        position = [ 0 0 ];
        scale = 2.0;
        transform = "270";
        workspace_axis = "vertical";
        workspaces = "dynamic";
        layout.mode = "scrolling";
      };
    };
  };
}
