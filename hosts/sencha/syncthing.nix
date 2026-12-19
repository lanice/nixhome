{...}: {
  imports = [../common/syncthing.nix];

  services.syncthing.guiAddress = "127.0.0.1:8384";
  services.syncthing.settings.folders.projects.ignorePatterns = [
    "/Love is...the documentary"
  ];

  fleet.syncthing.folders = {
    sd = ["unstable"];
    sd-misc = ["unstable"];
    paperless = ["boba" "longjing"];
    books = ["boba"];
    stable-diffusion = ["unstable" "SunsetDragon"];
    photo-share = ["unstable" "SunsetDragon" "longjing"];
    projects = ["SunsetDragon" "longjing"];
    s23sync = ["S23Ultra" "longjing"];
  };
}
