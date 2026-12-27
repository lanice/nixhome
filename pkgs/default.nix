{
  pkgs ? import <nixpkgs> {},
}: {
  cosmic-ext-applet-codexbar = pkgs.callPackage ./cosmic-ext-applet-codexbar {};
}
