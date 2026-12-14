{
  inputs,
  pkgs,
  ...
}: {
  networking.networkmanager.enable = true;
  # https://github.com/NixOS/nixpkgs/issues/180175#issuecomment-1473408913
  systemd.services.NetworkManager-wait-online.enable = false;
  services.tailscale.useRoutingFeatures = "client";

  boot.loader.systemd-boot.configurationLimit = 30;

  programs = {
    dconf.enable = true;
    solaar = {
      enable = true;
      userService.enable = true;
    };
  };

  xdg.portal.enable = true;
  services.hardware.bolt.enable = true;
  hardware = {
    graphics.enable = true;
    bluetooth.enable = true;
    bluetooth.powerOnBoot = true;
  };

  environment = {
    enableAllTerminfo = false;
    systemPackages = [
      pkgs.libva-utils
      inputs.agenix.packages.x86_64-linux.default
    ];
    sessionVariables.NIXOS_OZONE_WL = "1";
  };
}
