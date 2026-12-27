"""Read landing metadata as restic. Only state and outbound mail need root."""

import json
import os
import subprocess
import sys
from datetime import datetime
from pathlib import Path

GIB = 1024**3


def snapshot_key(snapshot):
    return datetime.fromisoformat(snapshot["time"]), snapshot["id"]


def baseline(snapshot):
    return {
        "id": snapshot["id"],
        "time": snapshot["time"],
        "size": snapshot["summary"]["total_bytes_processed"],
        "files": snapshot["summary"]["total_files_processed"],
    }


def snapshot_changes(snapshots, previous):
    if not snapshots:
        raise ValueError("empty repository")
    snapshots = sorted(snapshots, key=snapshot_key)
    # On first run check just the latest, not the entire retained history.
    if previous is None and len(snapshots) > 1:
        previous = baseline(snapshots[-2])
    alerts = []
    for snapshot in snapshots:
        if previous and snapshot_key(snapshot) <= snapshot_key(previous):
            continue
        current = baseline(snapshot)
        size, files = current["size"], current["files"]
        added = snapshot["summary"]["data_added"]
        changes = []
        if previous:
            old = previous["size"]
            if size * 100 < old * 80 or size * 100 > old * 125:
                changes.append(f"size {old / GIB:.2f} -> {size / GIB:.2f} GiB")
            if files * 100 < previous["files"] * 75:
                changes.append(f"files {previous['files']:,} -> {files:,}")
        if added > 10 * GIB:
            changes.append(f"{added / GIB:.2f} GiB new before compression")
        if changes:
            alerts.append(f"{snapshot['id'][:8]} {snapshot['time']}: " + "; ".join(changes))
        previous = current
    return previous, alerts


def capacity(used, limit, previous):
    level = max((n for n in (70, 85, 95) if used * 100 >= limit * n), default=0)
    if level <= previous:
        return level, []
    severity = {70: "Info", 85: "Warning", 95: "Urgent"}[level]
    usage = f"{used / GIB:.2f} of {limit / GIB:.2f} GiB"
    return level, [f"{severity}: landing usage {used / limit:.1%} ({usage})"]


def read_landing(*args):
    return subprocess.check_output(args, user="restic", group="restic", extra_groups=[], timeout=60)


def notify(alerts):
    subject = "; ".join(alerts)
    body = "\n\n".join(f"{name}:\n" + "\n".join(lines) for name, lines in alerts.items())
    print(body, flush=True)
    message = f"To: root\nSubject: [boba] Restic: {subject}\n\n{body}\n"
    subprocess.run(["msmtp", "root"], input=message, text=True, check=True, timeout=60)


def monitor(config, state_file):
    state = json.loads(state_file.read_text()) if state_file.exists() else {}
    root = config["dataDir"]
    alerts = {}
    failed = False
    try:
        used = int(read_landing("du", "-sbl", root).split()[0])
        state["level"], warnings = capacity(used, config["maxSizeBytes"], state.get("level", 0))
        if warnings:
            alerts[f"landing quota {state['level']}%"] = warnings
    except (OSError, subprocess.SubprocessError, ValueError) as error:
        print(f"Cannot measure landing quota: {error}", file=sys.stderr)
        failed = True

    baselines = state.setdefault("snapshots", {})
    for name, password in config["passwordFiles"].items():
        try:
            output = read_landing(
                "restic",
                "--no-cache",
                "--no-lock",
                "--repo",
                f"{root}/{name}",
                "--password-file",
                password,
                "snapshots",
                "--json",
            )
            snapshots = json.loads(output)
            baselines[name], warnings = snapshot_changes(snapshots, baselines.get(name))
            if warnings:
                alerts[name] = warnings
        except (OSError, subprocess.SubprocessError, ValueError, TypeError, KeyError) as error:
            print(f"Cannot check {name}: {error}", file=sys.stderr)
            failed = True

    if alerts:
        notify(alerts)
    # Retry undelivered alerts; keep the last good baseline for failed checks.
    temporary = state_file.with_suffix(".tmp")
    temporary.write_text(json.dumps(state))
    temporary.replace(state_file)
    return int(failed)


if __name__ == "__main__":
    config = json.loads(Path(sys.argv[1]).read_text())
    sys.exit(monitor(config, Path(os.environ["STATE_DIRECTORY"]) / "state.json"))
