# This file (and the global directory) holds config that i use on all hosts
{inputs, ...}: {
  imports = [
    inputs.home-manager.nixosModules.home-manager
    ../codex.nix
    ./lanice.nix
    ./fish.nix
    ./locale.nix
    ./nh.nix
    ./nix.nix
    ./systemd-boot.nix
  ];

  home-manager.extraSpecialArgs = {inherit inputs;};

  nixpkgs.config.allowUnfree = true;

  hardware.enableRedistributableFirmware = true;
}
