{inputs, ...}: let
  fleet = import ../fleet.nix;
in {
  imports = [
    ../common/homelab.nix
    inputs.srvos.nixosModules.server

    inputs.disko.nixosModules.disko
    inputs.agenix.nixosModules.default

    ./hardware-configuration.nix
    ./disk-config.nix
    ./backup-secrets.nix
    ./backup.nix

    ../common/global
    ../common/tailscale.nix
    ../common/workspace-secrets.nix
    ../common/tokenscope-collector.nix

    ./services
  ];

  fleet.tokenscopeCollector = {
    account = "coding";
    tools = ["claude" "codex" "omp" "pi"];
  };

  networking.hostName = "taro";

  users.users.lanice.openssh.authorizedKeys.keys = [
    fleet.users.lanice-sencha
    fleet.users.lanice-longjing
  ];

  system.stateVersion = "26.05";
}
