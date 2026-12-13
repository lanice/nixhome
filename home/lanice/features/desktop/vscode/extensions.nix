{pkgs}:
with pkgs.vscode-extensions;
  [
    bbenoist.nix
    bradlc.vscode-tailwindcss
    dotjoshjohnson.xml
    prisma.prisma
    tamasfe.even-better-toml
    wholroyd.jinja
    yzhang.markdown-all-in-one
    astro-build.astro-vscode
    bmalehorn.vscode-fish
    golang.go
    denoland.vscode-deno
    bradlc.vscode-tailwindcss
    myriad-dreamin.tinymist

    ms-python.vscode-pylance
    ms-python.isort
    ms-python.black-formatter
    ms-vscode-remote.remote-ssh
    ms-vsliveshare.vsliveshare

    github.copilot
    github.copilot-chat
    dbaeumer.vscode-eslint
    esbenp.prettier-vscode
    naumovs.color-highlight
    ryu1kn.partial-diff
    kamadorueda.alejandra
    usernamehw.errorlens
    eamodio.gitlens
    yoavbls.pretty-ts-errors
    biomejs.biome

    github.github-vscode-theme
    pkief.material-icon-theme

    catppuccin.catppuccin-vsc
    catppuccin.catppuccin-vsc-icons

    jgclark.vscode-todo-highlight

    saoudrizwan.claude-dev
  ]
  ++ pkgs.vscode-utils.extensionsFromVscodeMarketplace [
    {
      name = "dbos-ttdbg";
      publisher = "dbos-inc";
      version = "2.2.8";
      sha256 = "sha256-3G57sfnivhq2G0MJQx5Cr9gnkiQRdBBKbGh4KZybvGE=";
    }

    {
      name = "playwright";
      publisher = "ms-playwright";
      version = "1.1.20";
      sha256 = "sha256-6plefZcKexQaSgxEv5eaMWO+2bWWuwki1ml/ZEUCGbw=";
    }

    {
      name = "oxc-vscode";
      publisher = "oxc";
      version = "1.64.1";
      sha256 = "sha256-ce6NoAotTF1u5vFzh8Slmzg6PIZcgAPrMc6IsH7MhdA=";
    }
  ]
