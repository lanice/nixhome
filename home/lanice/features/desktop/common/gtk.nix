{
  lib,
  pkgs,
  config,
  ...
}: rec {
  gtk = {
    enable = true;
    font = lib.mkDefault {
      name = config.fontProfiles.sansSerif.family;
      size = 12;
    };
    iconTheme = lib.mkDefault {
      name = "Papirus";
      package = pkgs.papirus-icon-theme;
    };
  };

  services.xsettingsd = {
    enable = lib.mkDefault false;
    settings = {
      "Net/IconThemeName" = "${gtk.iconTheme.name}";
    };
  };
}
