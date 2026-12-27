{
  config,
  lib,
}: let
  pascalCase = name: let
    camel = lib.toCamelCase name;
  in
    lib.toUpper (lib.substring 0 1 camel) + lib.substring 1 (-1) camel;
in {
  landing = name:
    config.age.secrets.${
      if name == "mail-archive"
      then "mailArchiveResticPassword"
      else "restic${pascalCase name}Password"
    }.path;
  offsite = name: config.age.secrets."resticOffsite${pascalCase name}Password".path;
}
