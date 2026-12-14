{
  config,
  inputs,
  lib,
  pkgs,
}: let
  cfg = config.fleet.tokenscopeCollector;
  host = config.networking.hostName;
  secret = "tokenscope${lib.strings.toSentenceCase host}";
  package = inputs.tokenscope.packages.${pkgs.stdenv.hostPlatform.system}.tokenscope;
  destination = "https://tokenscope.lanice.dev";
  destinationId = builtins.hashString "sha256" destination;
  stateDirectory = tool: "tokenscope/${host}/coding/${tool}/${destinationId}";
  home = config.users.users.${cfg.account}.home;
  roots = {
    claude = "${home}/.claude/projects";
    codex = "${home}/.codex";
    omp = "${home}/.omp/agent/sessions";
    pi = "${home}/.pi/agent/sessions";
  };
in {
  options.fleet.tokenscopeCollector = {
    account = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "lanice";
      description = "Account whose coding histories are collected; null disables collection.";
    };
    tools = lib.mkOption {
      type = lib.types.listOf (lib.types.enum (builtins.attrNames roots));
      default = [];
      description = "Supported histories to collect independently; missing roots fail rather than being created.";
    };
  };

  assertions = [
    {
      assertion = config.users.users ? ${cfg.account};
      message = "fleet.tokenscopeCollector.account must name an existing account.";
    }
  ];

  inherit secret stateDirectory;
  credential = {
    file = "${inputs.self}/secrets/${secret}.age";
    mode = "0400";
  };

  forTools = f: lib.genAttrs' cfg.tools (tool: lib.nameValuePair "tokenscope-collect-${tool}" (f tool));

  # Keep systemd's separate arguments and launchd's quoted --flag=value form.
  command = {
    tool,
    token,
    sep,
  }: [
    "${package}/bin/tokenscope"
    "collect"
    "--tool${sep}${tool}"
    "--root${sep}${roots.${tool}}"
    "--state${sep}/var/lib/${stateDirectory tool}"
    "--host${sep}${host}"
    "--destination${sep}${destination}"
    "--token-file${sep}${token}"
    # Use packaged pricing during full-history catch-up.
    "--offline"
    "--timeout${sep}45m"
  ];
}
