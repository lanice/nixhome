{
  lib,
  config,
  ...
}: {
  options.desktops.cosmic.enable = lib.mkEnableOption "Cosmic desktop environment";

  config = lib.mkIf config.desktops.cosmic.enable {
    nixpkgs.overlays = [
      (final: prev: {
        kooha = prev.kooha.overrideAttrs (old: let
          clockFix = final.fetchurl {
            url = "https://github.com/SeaDve/Kooha/commit/7e940a9b6e3a5557e271d2fd5ecc6cf079e4f5dc.patch";
            hash = "sha256-GYzo7DRrS/qTThJnQnPTvuCy2U72MA8a1bHOHpr5ZUU=";
          };
          patches = old.patches or [];
        in {
          patches = assert lib.assertMsg (lib.versionOlder old.version "2.3.2" && !builtins.elem clockFix patches)
          "kooha ${old.version} ships the recording clock fix: drop the kooha overlay in hosts/common/cosmic.nix";
            patches ++ [clockFix];
        });

        # Unit tests need CARGO_BIN_EXE_cosmic-ctl, which cargo now only sets for integration tests.
        cosmic-ext-ctl = prev.cosmic-ext-ctl.overrideAttrs (old: {
          doCheck = assert lib.assertMsg (old.version == "1.6.0" && old.doCheck or true)
          "cosmic-ext-ctl ${old.version} changed upstream: drop the cosmic-ext-ctl overlay in hosts/common/cosmic.nix"; false;
        });
      })
    ];

    services.xserver.xkb = {
      layout = "us";
      variant = "altgr-intl";
    };

    services.displayManager.cosmic-greeter.enable = true;

    services.desktopManager.cosmic.enable = true;
    services.desktopManager.cosmic.xwayland.enable = true;

    services.system76-scheduler.enable = true;
  };
}
