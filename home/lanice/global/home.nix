{inputs, ...}: {
  imports = [inputs.nix-index-database.homeModules.nix-index] ++ (builtins.attrValues inputs.self.homeManagerModules);

  programs = {
    home-manager.enable = true;
    git.enable = true;
  };

  # username/homeDirectory come from the OS user (home-manager as NixOS/darwin module)
  home = {
    sessionVariables = {
      FLAKE = "$HOME/nixhome";
    };
  };
}
