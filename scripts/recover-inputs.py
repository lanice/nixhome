"""Evaluate boba and taro from backed-up Forgejo repositories. No OS build or switch.

Synthetic drill only so far. Use a fresh, disposable Linux VM with Python 3.11+,
Git, restic and Nix with nix-command and flakes (tested with Nix 2.35.6).
No fleet DNS/routes, forwarded agent, shared caches or store. Block
git.lanice.dev and cache.lanice.dev; allow public upstreams.

From a private directory with this standalone helper, run one step at a time:

  umask 077
  git clone https://github.com/lanice/nixhome.git
  read -rp 'Full nixhome commit: ' rev
  git -C nixhome switch --detach "$rev"

Use the printed packet to reach Bitwarden, then recover B2 access and the
*offsite* forgejo repository password. Run this Bash block outside the
checkout, away from scheduled copy/prune. Pick a snapshot newer than the pins:

  (
    set -e
    read -rsp 'B2 key ID: ' AWS_ACCESS_KEY_ID; echo
    read -rsp 'B2 key: ' AWS_SECRET_ACCESS_KEY; echo
    export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY
    export RESTIC_REPOSITORY=s3:s3.us-east-005.backblazeb2.com/lanice-restic-offsite/forgejo
    restic --no-lock snapshots
    read -rp 'Offsite snapshot ID: ' id
    [[ $id =~ ^[0-9a-f]{8,64}$ ]]
    mkdir restored
    restic --no-lock restore "$id" --verify --target restored --include /var/lib/forgejo/repositories
    # The helper reads the layout of a Forgejo dump.
    tar -C restored/var/lib/forgejo --hard-dereference --transform 's,^repositories,repos,' -cf repos.tar repositories
  )

Older snapshots have no repositories directory, only /var/lib/forgejo/dump/*.tar.
Restore one of those and pass it in place of repos.tar.

Use independent GitHub access (interactive HTTPS, no credential storage):

  git -c credential.helper= clone --bare https://github.com/lanice/nixhome-private.git private.git
  cd nixhome
  python3 ../recover-inputs.py "$rev" ../repos.tar ../private.git

If a pin is missing, retry with another snapshot or explicitly choose an older
published revision. Don't change the lock. Never start restored services.
Keep logs private. Destroy the entire VM including its store after use.
"""

import argparse
import json
import os
import re
import shutil
import subprocess
import tarfile
import tempfile
from pathlib import Path
from urllib.parse import urlencode, urlsplit


def run(*args):
    return subprocess.check_output(args, text=True).strip()


def restore_objects(dump, repos):
    # Never import restored hooks, Git config, alternates, refs or symlinks.
    for repo in repos.values():
        run("git", "init", "-q", "--bare", "--template=", "-b", "main", repo)
    with tarfile.open(dump, "r:") as archive:
        for member in archive:
            name, _, obj = member.name.removeprefix("./").partition("/objects/")
            if name not in repos or not re.fullmatch(
                r"[0-9a-f]{2}/[0-9a-f]{38}|pack/pack-[0-9a-f]{40}\.(pack|idx)", obj
            ):
                continue
            if not member.isfile():
                raise SystemExit(f"Unexpected non-file Git object in {name}")
            target = repos[name] / "objects" / obj
            target.parent.mkdir(exist_ok=True)
            with archive.extractfile(member) as src, target.open("xb") as dst:
                shutil.copyfileobj(src, dst)


def bind(name, locked, repo, restored):
    rev = locked["rev"]
    if not re.fullmatch("[0-9a-f]{40}", rev):
        raise SystemExit(f"{name}: expected a full Git commit ID")
    git = ["git", "-C", repo]
    try:
        kind = run(*git, "cat-file", "-t", rev)
    except subprocess.CalledProcessError:
        kind = None
    if kind != "commit":
        raise SystemExit(
            f"{name}: missing {rev}; check the source, choose another dump "
            "or explicitly select a compatible nixhome revision"
        )
    if restored:
        run(*git, "update-ref", locked["ref"], rev)
    url = repo.as_uri()
    query = urlencode({"rev": rev, "ref": locked["ref"]})
    result = json.loads(
        run("nix", "flake", "prefetch", "--offline", "--json", f"git+{url}?{query}")
    )
    actual = {**result["locked"], "narHash": result["hash"]}
    for key in ("rev", "narHash", "revCount", "lastModified"):
        if actual.get(key) != locked[key]:
            raise SystemExit(f"{name}: {key} mismatch for {rev}; stop and check the dump and lock")
    locked["url"] = url
    print(f"{name}: {rev} {locked['narHash']} verified", flush=True)


def evaluate(args, scratch):
    original = Path("flake.lock").read_bytes()
    lock = json.loads(original)
    repos = {}
    bindings = []
    # Node IDs cover transitive edges and shared/follows targets, not just root names.
    for name, node in lock["nodes"].items():
        locked = node.get("locked", {})
        url = urlsplit(locked.get("url", ""))
        forgejo = url.hostname == "git.lanice.dev"
        if forgejo:
            if locked["type"] != "git" or not re.fullmatch(r"/[\w.-]+/[\w.-]+\.git", url.path):
                raise SystemExit(f"{name}: unsupported Forgejo URL")
            path = "repos" + url.path.lower()
            repo = repos.setdefault(path, scratch / f"{len(repos)}.git")
        elif (
            url.hostname == "github.com"
            and url.path.removesuffix(".git") == "/lanice/nixhome-private"
        ):
            repo = args.private.resolve(strict=True)
        else:
            continue
        bindings.append((name, locked, repo, forgejo))

    restore_objects(args.dump, repos)
    for binding in bindings:
        bind(*binding)
    reference = scratch / "recovery.lock"
    reference.write_text(json.dumps(lock))
    for host in ("boba", "taro"):
        drv = run(
            "nix", "eval", "--raw", "--no-eval-cache", "--no-update-lock-file",
            "--no-write-lock-file", "--reference-lock-file", reference,
            f".#nixosConfigurations.{host}.config.system.build.toplevel.drvPath",
        )
        print(f"{host}: {drv}", flush=True)
    if Path("flake.lock").read_bytes() != original:
        raise SystemExit("Target lock changed during evaluation")


def main():
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("revision")
    parser.add_argument("dump", type=Path)
    parser.add_argument("private", type=Path)
    args = parser.parse_args()
    os.umask(0o077)
    if run("git", "rev-parse", "HEAD") != args.revision or run("git", "status", "--porcelain"):
        raise SystemExit("Check out the requested full nixhome commit in a clean tree first")
    try:
        with tempfile.TemporaryDirectory() as scratch:
            evaluate(args, Path(scratch))
    except (OSError, tarfile.TarError, subprocess.CalledProcessError) as error:
        raise SystemExit(f"Recovery stopped: {error}") from None


if __name__ == "__main__":
    main()
