"""Exercise the real Taskfile across Netrunner and Mikoshi without changing the machine."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


REPO = Path(__file__).resolve().parents[1]
TASK = shutil.which("task")


class CompanyWorkflowTest(unittest.TestCase):
    def run_workflow(
        self,
        failure="",
        target="company-build",
        hostname="Netrunner",
        has_ml_record=True,
    ):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            log = root / "events"
            log.write_text("")
            commands = {
                "nix": 'stage="nix:$*"',
                "sudo": 'stage="sudo:$*"',
                "op": 'stage="op:$*"\nprintf "fake-secret"',
            }
            if has_ml_record:
                commands["record"] = 'stage="stamp"'
            for name, body in commands.items():
                script = root / name
                script.write_text(
                    "#!/bin/sh\nset -e\n" + body + '\n'
                    'echo "$stage" >> "$EVENT_LOG"\n'
                    '[ "$stage" != "$FAIL_STAGE" ]\n'
                )
                script.chmod(0o755)
            taskfile = (REPO / "Taskfile.yaml").read_text().replace(
                "/run/current-system/sw/bin/ml-record-applied",
                str(root / "record"),
            )
            (root / "Taskfile.yaml").write_text(taskfile)
            extra_vars = [
                f"OS=Darwin",
                f"HOSTNAME={hostname}",
                f"OP={root / 'op'}",
                f"SECRETS_FILE={root / 'secrets.fish'}",
                f"SSH_CONFIG_FILE={root / 'ssh_config'}",
                f"AGE_KEY_FILE={root / 'age_keys.txt'}",
            ]
            result = subprocess.run(
                [TASK, target, *extra_vars],
                cwd=root,
                env={
                    **os.environ,
                    "PATH": f"{root}:{os.environ['PATH']}",
                    "EVENT_LOG": str(log),
                    "FAIL_STAGE": failure,
                },
                capture_output=True,
                text=True,
            )
            return result.returncode, log.read_text().splitlines(), result.stderr, root

    def test_netrunner_company_build_success(self):
        code, events, stderr, _ = self.run_workflow(
            target="company-build", hostname="Netrunner", has_ml_record=True
        )
        self.assertEqual(code, 0, stderr)
        self.assertEqual(
            events,
            [
                "nix:flake update base mailerlite --flake ./hosts/netrunner",
                "nix:build ./hosts/netrunner#darwinConfigurations.Netrunner.system",
                "sudo:./result/sw/bin/darwin-rebuild switch --flake ./hosts/netrunner#Netrunner",
                "stamp",
            ],
        )

    def test_netrunner_failure_stops_workflow(self):
        stages = [
            "nix:flake update base mailerlite --flake ./hosts/netrunner",
            "nix:build ./hosts/netrunner#darwinConfigurations.Netrunner.system",
            "sudo:./result/sw/bin/darwin-rebuild switch --flake ./hosts/netrunner#Netrunner",
            "stamp",
        ]
        for index, stage in enumerate(stages):
            with self.subTest(stage=stage):
                code, events, _, _ = self.run_workflow(
                    failure=stage, target="company-build", hostname="Netrunner"
                )
                self.assertNotEqual(code, 0)
                self.assertEqual(events, stages[: index + 1])

    def test_mikoshi_universal_build_skips_ml_record(self):
        code, events, stderr, _ = self.run_workflow(
            target="universal-build", hostname="Mikoshi", has_ml_record=False
        )
        self.assertEqual(code, 0, stderr)
        self.assertEqual(
            events,
            [
                "nix:build .#darwinConfigurations.Mikoshi.system",
                "sudo:./result/sw/bin/darwin-rebuild switch --flake .#Mikoshi",
            ],
        )

    def test_all_secrets_host_scoping(self):
        code_m, events_m, stderr_m, _ = self.run_workflow(
            target="all-secrets", hostname="Mikoshi", has_ml_record=False
        )
        self.assertEqual(code_m, 0, stderr_m)
        self.assertEqual(len(events_m), 1, events_m)
        self.assertIn("rsguk7qmlg2pufvtc7xyd2h6gi/password", events_m[0])

        code_n, events_n, stderr_n, _ = self.run_workflow(
            target="all-secrets", hostname="Netrunner", has_ml_record=True
        )
        self.assertEqual(code_n, 0, stderr_n)
        self.assertEqual(len(events_n), 3, events_n)

    def test_update_does_not_report_activation(self):
        code, events, stderr, _ = self.run_workflow(
            target="update", hostname="Netrunner", has_ml_record=True
        )
        self.assertEqual(code, 0, stderr)
        self.assertEqual(
            events,
            [
                "nix:flake update",
                "nix:flake update --flake ./hosts/netrunner",
            ],
        )
        code_m, events_m, stderr_m, _ = self.run_workflow(
            target="update", hostname="Mikoshi", has_ml_record=False
        )
        self.assertEqual(code_m, 0, stderr_m)
        self.assertEqual(events_m, ["nix:flake update"])


if __name__ == "__main__":
    unittest.main()
