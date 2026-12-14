{
  inputs,
  config,
  lib,
  pkgs,
  ...
}: {
  imports = [
    ../common/workstation.nix

    # Core Ultra X7 358H (Panther Lake) mainboard.
    inputs.hardware.nixosModules.framework-intel-core-ultra-series3

    inputs.agenix.nixosModules.default

    ./hardware-configuration.nix

    ./nix-ld.nix
    ./syncthing.nix

    ../common/global
    ../common/tailscale.nix
    ../common/pipewire.nix
    ../common/virtualisation.nix
    ../common/steam.nix
    ../common/fleet-ssh.nix
    ../common/workspace-secrets.nix
    ../common/tokenscope-collector.nix
    ../common/workstation-backup.nix

    ../common/cosmic.nix
  ];

  # No sshd; agenix uses the existing manually generated fleet host key.
  age.identityPaths = ["/etc/ssh/ssh_host_ed25519_key"];

  fleet.workspaceSecrets.account = "lanice";
  fleet.tokenscopeCollector = {
    account = "lanice";
    tools = ["claude" "codex" "omp" "pi"];
  };

  # hc's core runs as a user service; without this it ends with the last login.
  users.users.lanice.linger = true;

  desktops.cosmic.enable = lib.mkDefault true;

  home-manager.users.lanice.desktops.cosmic.enable = config.desktops.cosmic.enable;

  networking.hostName = "longjing";

  # Panther Lake wants a current kernel; the hardware module only forces
  # linuxPackages_latest when the default is older than 6.17.
  boot.kernelPackages = pkgs.linuxPackages_latest;

  # Load the active GPU driver in the initrd.
  hardware.intelgpu.driver = "xe";

  # https://nixos.wiki/wiki/FAQ/When_do_I_update_stateVersion
  system.stateVersion = "26.05";
}
