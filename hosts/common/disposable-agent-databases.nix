{
  lib,
  home,
  openCode ? false,
}: let
  databases =
    [
      "${home}/.t3/userdata/state.sqlite"
      "${home}/.t3/userdata/statev2.sqlite"
      "${home}/.codex/*.sqlite"
    ]
    ++ lib.optional openCode "${home}/.local/share/opencode/opencode.db"
    ++ ["${home}/.omp/agent/models.db"];
in
  lib.concatMap (path: [path "${path}-wal" "${path}-shm" "${path}-journal"]) databases
