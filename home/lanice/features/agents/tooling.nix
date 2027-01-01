{
  config,
  lib,
  pkgs,
  ...
}: let
  media = config.agents.tooling.media.enable;
in {
  options.agents.tooling.media.enable = lib.mkEnableOption "media tools and Python with Pillow and NumPy";

  config.home.packages = with pkgs;
    [
      file
      binutils
      xxd
      unzip
      bc
      psmisc
      lsof
      (
        if media
        then python3.withPackages (p: [p.pillow p.numpy])
        else python3
      )
    ]
    ++ lib.optionals media [
      imagemagick
      poppler-utils
      ffmpeg
    ];
}
