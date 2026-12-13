{pkgs, ...}: {
  # New mirrored repo, from a committed checkout without origin:
  #   fj repo create NAME --private --push --ssh
  #   gh repo create lanice/NAME --private
  # Add it to the GitHub PAT, then add the HTTPS push mirror in Forgejo.

  home.packages = [pkgs.forgejo-cli];
  home.sessionVariables.FJ_FALLBACK_HOST = "https://git.lanice.dev";
}
