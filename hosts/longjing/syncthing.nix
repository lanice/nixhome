{...}: {
  imports = [../common/syncthing.nix];

  services.syncthing.guiAddress = "127.0.0.1:8384";

  fleet.syncthing.folders = {
    inkplate-photos = ["boba"];
    paperless = ["sencha" "boba"];
    photo-share = ["sencha" "unstable" "SunsetDragon"];
    projects = ["sencha" "SunsetDragon"];
    s23sync = ["sencha" "S23Ultra"];
  };
}
