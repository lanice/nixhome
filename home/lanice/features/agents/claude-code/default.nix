{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  llm-agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
in {
  imports = [
    ./claude-usage
  ];

  programs.fish.shellAbbrs = {
    cld = "claude";
  };

  home.packages = [
    llm-agents.ccusage
  ];

  # Read-only: edit ccstatusline.json, not via the ccstatusline TUI
  xdg.configFile."ccstatusline/settings.json" = {
    source = ./ccstatusline.json;
    force = true;
  };

  home.file."${config.programs.claude-code.configDir}/keybindings.json".text = builtins.toJSON {
    bindings = [
      {
        context = "Chat";
        bindings."meta+k" = "voice:pushToTalk";
      }
    ];
  };

  programs.claude-code = {
    enable = true;
    package = llm-agents.claude-code;

    inherit (config.agents) context;

    # Claude-only: drives codex as the reviewer
    skills.sol-loop = "${inputs.lanice-skills}/skills/dev/sol-loop";

    settings = {
      alwaysThinkingEnabled = true;
      includeCoAuthoredBy = false;
      cleanupPeriodDays = 700;
      autoCompactWindow = 500000;

      env = {
        # Not DISABLE_TELEMETRY: it also turns off feature flags.
        DISABLE_ERROR_REPORTING = "1";
        # Real cursor (herdr's bar), not a drawn block; else rides the tengu_native_cursor flag.
        CLAUDE_CODE_NATIVE_CURSOR = "1";
      };

      autoMemoryEnabled = false;
      tui = "fullscreen";
      theme = "auto";

      voice = {
        enabled = true;
        mode = "hold";
      };

      # model = "opus";
      advisorModel = "fable";

      modelSettings = {
        "claude-opus-5-5" = {
          effortLevel = "high";
        };
      };

      attribution = {
        commit = "";
        pr = "";
        sessionUrl = false;
      };

      permissions = {
        defaultMode = "auto";
      };

      # settings.json is read-only, so `/plugin enable` can't persist
      enabledPlugins = {
        "cc-plugin-you-should-know@builtin" = true;
      };

      statusLine = {
        type = "command";
        # command = "input=$(cat); echo \"[$(echo \"$input\" | ${pkgs.jq}/bin/jq -r '.model.display_name')] 📁 $(basename \"$(echo \"$input\" | ${pkgs.jq}/bin/jq -r '.workspace.current_dir')\")\"";
        command = lib.getExe llm-agents.ccstatusline;
        padding = 0;
      };
    };
  };
}
