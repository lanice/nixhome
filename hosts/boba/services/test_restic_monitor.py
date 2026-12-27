import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import restic_monitor as monitor


def snapshot(hour, size=100, files=100, added=0):
    return {
        "time": f"2026-12-26T{hour:02d}:00:00-05:00",
        "id": f"snapshot-{hour}",
        "summary": {
            "total_bytes_processed": size * monitor.GIB,
            "total_files_processed": files,
            "data_added": added,
        },
    }


class MonitorTest(unittest.TestCase):
    def test_strict_thresholds(self):
        previous = monitor.baseline(snapshot(1))
        for size in (80, 125):
            now = snapshot(2, size, 75, 10 * monitor.GIB)
            self.assertEqual(monitor.snapshot_changes([now], previous)[1], [])
        for now in (
            snapshot(2, 79),
            snapshot(2, 126),
            snapshot(2, files=74),
            snapshot(2, added=10 * monitor.GIB + 1),
        ):
            self.assertEqual(len(monitor.snapshot_changes([now], previous)[1]), 1)

    def test_bootstrap_then_catch_up_after_prune(self):
        history = [snapshot(1, 1), snapshot(2), snapshot(3)]
        previous, alerts = monitor.snapshot_changes(history, None)
        self.assertEqual(alerts, [])
        new = [snapshot(5), snapshot(4, 50)]
        previous, alerts = monitor.snapshot_changes(new, previous)
        self.assertEqual(len(alerts), 2)
        self.assertEqual(previous["id"], "snapshot-5")
        self.assertEqual(monitor.snapshot_changes(new, previous)[1], [])

    def test_quota_rearms_on_descent(self):
        level = 0
        for used, warn in [
            (69, False),
            (70, True),
            (84, False),
            (85, True),
            (95, True),
            (100, False),
            (94, False),
            (95, True),
        ]:
            level, alerts = monitor.capacity(used, 100, level)
            self.assertEqual(bool(alerts), warn, used)

    @patch.object(monitor, "notify")
    @patch.object(monitor, "read_landing")
    def test_delivery_failure_does_not_acknowledge(self, read, notify):
        config = {"dataDir": "/repo", "maxSizeBytes": 100, "passwordFiles": {"a": "/pw"}}
        readings = [b"95 /repo", json.dumps([snapshot(1), snapshot(2, 50)])]
        read.side_effect = readings * 3
        notify.side_effect = [OSError("mail unavailable"), None]
        with tempfile.TemporaryDirectory() as directory:
            state = Path(directory) / "state.json"
            with self.assertRaises(OSError):
                monitor.monitor(config, state)
            self.assertEqual(monitor.monitor(config, state), 0)
            self.assertEqual(monitor.monitor(config, state), 0)
        self.assertEqual(notify.call_count, 2)
        self.assertEqual(notify.call_args_list[0], notify.call_args_list[1])
        self.assertEqual(set(notify.call_args.args[0]), {"landing quota 95%", "a"})

    @patch.object(monitor, "notify")
    @patch.object(monitor, "read_landing")
    def test_failed_read_preserves_baseline_and_checks_other_repos(self, read, notify):
        config = {"dataDir": "/repo", "maxSizeBytes": 100, "passwordFiles": {"a": "/a", "b": "/b"}}
        read.side_effect = [b"20 /repo", b"[]", json.dumps([snapshot(1), snapshot(2, 50)])]
        old = monitor.baseline(snapshot(1))
        with tempfile.TemporaryDirectory() as directory:
            state = Path(directory) / "state.json"
            state.write_text(json.dumps({"snapshots": {"a": old}}))
            with patch("sys.stderr"):
                self.assertEqual(monitor.monitor(config, state), 1)
            saved = json.loads(state.read_text())["snapshots"]
        self.assertEqual(saved["a"], old)
        self.assertEqual(saved["b"], monitor.baseline(snapshot(2, 50)))
        self.assertEqual(set(notify.call_args.args[0]), {"b"})


if __name__ == "__main__":
    unittest.main()
