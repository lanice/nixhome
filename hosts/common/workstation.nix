{
  inputs,
  lib,
  pkgs,
  ...
}: {
  # hid-parser (solaar) pins flit_core<4; nixpkgs has 4.x. Fixed by nixpkgs#607160.
  nixpkgs.overlays = [
    (_: prev: {
      pythonPackagesExtensions =
        prev.pythonPackagesExtensions
        ++ [
          (_: pyPrev: {
            hid-parser = pyPrev.hid-parser.overridePythonAttrs (old: {
              postPatch = assert lib.assertMsg (old.version == "0.1.0" && !(old ? postPatch))
              "nixpkgs fixed hid-parser: drop the overlay in hosts/common/workstation.nix"; ''
                substituteInPlace pyproject.toml --replace-fail "'flit_core >=3.2,<4'" "'flit_core'"
              '';
            });
          })
        ];
    })
  ];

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
