{pkgs, ...}: {
  home.packages = [pkgs.fastfetch];

  programs.fish.shellAliases = {
    neofetch = "${pkgs.fastfetch}/bin/fastfetch";
  };
}
