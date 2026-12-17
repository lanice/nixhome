{
  pkgs ? import <nixpkgs> {},
}: rec {
  codexbar-cli = pkgs.callPackage ./codexbar-cli {};
  cosmic-ext-applet-codexbar = pkgs.callPackage ./cosmic-ext-applet-codexbar {};
}
