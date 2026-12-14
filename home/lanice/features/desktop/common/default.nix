{pkgs, ...}: {
  imports = [
    ./font.nix
    ./gtk.nix
    ./mimeapps.nix
    ./playerctl.nix
    ./wofi.nix
    ./zathura.nix
  ];

  home.packages = with pkgs; [
    pavucontrol
    qimgv
    mpv
    wl-clipboard
    bluetui
  ];

  # MX Master 4: Bluetooth needs hi-res scrolling, Bolt doesn't. Solaar saves one setting.
  programs.fish.shellAbbrs = {
    scroll_bt = ''solaar config "MX Master 4" hires-smooth-resolution true'';
    scroll_dock = ''solaar config "MX Master 4" hires-smooth-resolution false'';
  };
}
