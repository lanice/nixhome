{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  llm-agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};

  # Keep local bindings and extension state writable.
  mergeJson = path: settings:
    lib.hm.dag.entryBetween ["piCodingAgentMutableSettings"] ["linkGeneration"] (
      lib.hm.generators.mkImpureConfigMerger {
        inherit pkgs;
        format = "json";
        empty = "{}";
        mode = "600";
        jqOperation = "$dynamic * $static";
        path = "${config.programs.pi-coding-agent.configDir}/${path}";
        staticSettings = (pkgs.formats.json {}).generate (baseNameOf path) settings;
      }
    );
in {
  programs.pi-coding-agent = {
    enable = true;
    package =
      if pkgs.stdenv.hostPlatform.isLinux
      then
        pkgs.symlinkJoin {
          name = "pi-with-native-libs-${llm-agents.pi.version}";
          paths = [llm-agents.pi];
          nativeBuildInputs = [pkgs.makeWrapper];
          # Native Node addons bypass nix-ld.
          postBuild = ''
            wrapProgram "$out/bin/pi" \
              --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath [pkgs.stdenv.cc.cc.lib]}"
          '';
          inherit (llm-agents.pi) meta;
        }
      else llm-agents.pi;
    # npm for `pi install npm:...`.
    extraPackages = [pkgs.nodejs];

    inherit (config.agents) context;

    mutableSettings = true;
    settings = {
      showHardwareCursor = true;
      editorPaddingX = 1;
      outputPad = 1;
      terminal.showTerminalProgress = true;
      treeFilterMode = "default";
      defaultProjectTrust = "always";
      packages = [
        "npm:pi-btw"
        "npm:pi-subagents"
        "npm:@juicesharp/rpiv-ask-user-question"
        "npm:@monotykamary/pi-better-openai"
      ];
    };
  };

  home.activation = {
    piKeybindings = mergeJson "keybindings.json" {
      "tui.editor.deleteWordBackward" = ["ctrl+w" "alt+backspace" "ctrl+backspace"];
    };
    piBetterOpenai = mergeJson "extensions/pi-better-openai.json" {
      usage.autoRedeemBankedResets = false;
    };
  };
}
