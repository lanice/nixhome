{pkgs, ...}: let
  tex = pkgs.texlive.combine {
    inherit
      (pkgs.texlive)
      scheme-basic
      preprint
      titlesec
      marvosym
      enumitem
      latexindent
      latexmk
      fontawesome5
      ;
  };
in {
  home.packages = [tex];
}
