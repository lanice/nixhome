{
  config,
  lib,
  pkgs,
  inputs,
  ...
}: let
  llm-agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
  # Local bump: upstream's update job times out on codex.
  codex = assert lib.assertMsg (lib.versionOlder llm-agents.codex.version "0.177.3")
  "llm-agents ships codex ${llm-agents.codex.version}; drop the local override in home/lanice/features/agents/codex";
    llm-agents.codex.override {
      versionData =
        lib.importJSON "${inputs.llm-agents}/packages/codex/hashes.json"
        // {
          version = "0.177.3";
          hash = "sha256-+F6+o65JDjYEDPFZ0GNbDdnQuarpK1mVULhpjVS+3P0=";
          cargoHash = "sha256-4XOkig02TrRv/AKcyG9YHr28cKuBEi1SM35sNDNWlzA=";
        };
    };
in {
  programs.codex = {
    enable = true;
    package = codex;

    inherit (config.agents) context;
  };
}
