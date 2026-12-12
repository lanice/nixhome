{
  inputs,
  pkgs,
  ...
}: let
  # No bundled agents: they would shadow the profile's (e.g. local codex override).
  t3code = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.t3code.override {providerPackages = [];};
in {
  home.packages = [t3code.desktop];
}
