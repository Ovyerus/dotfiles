import hashlib
import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import launcher


class LauncherTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.context = self.root / ("g" * 32 + "-qwen-context")
        self.context.mkdir()
        for name in launcher.FILES:
            (self.context / name).write_text(
                "{}" if name.endswith(".json") else "fixture"
            )
        self.content = b"pinned model bytes"
        (self.context / "pins.json").write_text(
            json.dumps(
                {
                    "base_image": "example@sha256:" + "0" * 64,
                    "model_repository": "org/model",
                    "model_revision": "a" * 40,
                    "models": [
                        {
                            "path": "diffusion/model.bin",
                            "size": len(self.content),
                            "sha256": hashlib.sha256(self.content).hexdigest(),
                        }
                    ],
                }
            )
        )
        self.home = self.root / "home"
        self.home.mkdir(mode=0o700)
        self.runtime = self.root / "runtime"
        self.runtime.mkdir()
        self.env = {
            "QWEN_IMAGE_HOME": str(self.home),
            "XDG_RUNTIME_DIR": str(self.runtime),
        }

    def test_context_tag_and_container_flags(self):
        context, pins, image = launcher.load_config(self.context)
        self.assertEqual(image, "localhost/qwen-image:" + "g" * 32)
        env = patch.dict(os.environ, self.env)
        with env:
            home, workspace, runroot = launcher.paths()
        args = launcher.image_run(launcher.podman_args(home, runroot), image, workspace)
        for flag in (
            "--userns=keep-id",
            "keep-groups",
            "/dev/kfd",
            "--cap-drop",
            "--read-only",
            "--shm-size",
            "4g",
            "--umask",
            "0077",
        ):
            self.assertIn(flag, args)
        mounts = [x for x in args if ":/data:rw" in x]
        self.assertEqual(mounts, [f"{workspace}:/data:rw"])
        self.assertNotEqual(mounts[0].split(":/data")[0], str(home))
        for option in (
            "--init",
            "--ulimit=core=0",
            "--pull=never",
            "--network=pasta",
            "--ipc=private",
            "--pid=private",
            "--privileged=false",
            "--http-proxy=false",
        ):
            self.assertIn(option, args)

    def test_download_resumes_and_checks_hash(self):
        _, pins, _ = launcher.load_config(self.context)
        workspace = self.home / "workspace"
        target = workspace / "models/diffusion/model.bin"
        target.parent.mkdir(parents=True)
        partial = target.with_name(target.name + ".part")
        partial.write_bytes(self.content[:5])
        calls = []

        def fake(args, **kwargs):
            calls.append(args)
            partial.write_bytes(self.content)
            return subprocess.CompletedProcess(args, 0, "")

        with (
            patch.dict(os.environ, self.env),
            patch.object(launcher, "invoke", side_effect=fake),
        ):
            launcher.paths()
            launcher.download_models(pins, workspace, os.environ.copy())
        self.assertEqual(target.read_bytes(), self.content)
        self.assertFalse(partial.exists())
        self.assertIn("--continue-at", calls[0])
        self.assertIn("a" * 40, calls[0][-1])

    def test_existing_mismatch_is_preserved(self):
        _, pins, _ = launcher.load_config(self.context)
        workspace = self.home / "workspace"
        target = workspace / "models/diffusion/model.bin"
        target.parent.mkdir(parents=True)
        target.write_bytes(b"wrong")
        with self.assertRaisesRegex(launcher.LauncherError, "refusing to overwrite"):
            launcher.download_models(pins, workspace, {})
        self.assertEqual(target.read_bytes(), b"wrong")

    def test_bad_partial_is_preserved(self):
        _, pins, _ = launcher.load_config(self.context)
        workspace = self.home / "workspace"
        target = workspace / "models/diffusion/model.bin"
        target.parent.mkdir(parents=True)
        partial = target.with_name(target.name + ".part")
        partial.write_bytes(b"x" * len(self.content))
        with patch.object(launcher, "invoke"):
            with self.assertRaisesRegex(launcher.LauncherError, "wrong SHA-256"):
                launcher.download_models(pins, workspace, {})
        self.assertEqual(partial.read_bytes(), b"x" * len(self.content))
        self.assertFalse(target.exists())

    def test_doctor_entrypoint_and_command_are_ordered(self):
        home = self.home
        workspace = home / "workspace"
        args = launcher.image_run(
            ["podman"],
            "pinned-image",
            workspace,
            ["--entrypoint", "python"],
            ["/opt/gpu-check.py"],
        )
        image_index = args.index("pinned-image")
        self.assertEqual(args[image_index + 1 :], ["/opt/gpu-check.py"])
        self.assertEqual(args[args.index("--entrypoint") + 1], "python")

    def test_setup_mounts_private_wheel_cache_read_only(self):
        calls = []
        with (
            patch.dict(os.environ, self.env),
            patch.object(
                launcher,
                "invoke",
                side_effect=lambda args, **kwargs: calls.append(args),
            ),
            patch.object(launcher, "doctor"),
            patch.object(launcher, "download_models"),
        ):
            self.assertEqual(
                launcher.main(["--context", str(self.context), "setup"]), 0
            )
        build = calls[0]
        self.assertIn(f"{self.home / 'build-wheels'}:/wheels:ro", build)
        self.assertTrue((self.home / "build-wheels").is_dir())

    def test_workflow_preserves_dangling_user_link(self):
        workspace = self.home / "workspace"
        destination = workspace / "user/default/workflows/Qwen Image 2.1.json"
        destination.parent.mkdir(parents=True)
        target = self.home / "missing-user-workflow.json"
        destination.symlink_to(target)
        launcher.install_workflow(self.context, workspace)
        self.assertTrue(destination.is_symlink())
        self.assertFalse(target.exists())

    def test_workflow_never_overwrites_user_copy(self):
        workspace = self.home / "workspace"
        destination = workspace / "user/default/workflows/Qwen Image 2.1.json"
        destination.parent.mkdir(parents=True)
        destination.write_text("user workflow")
        launcher.install_workflow(self.context, workspace)
        self.assertEqual(destination.read_text(), "user workflow")

    def test_start_uses_loopback_only_and_detached_rm(self):
        calls = []
        with (
            patch.dict(os.environ, self.env),
            patch.object(
                launcher,
                "invoke",
                side_effect=lambda args, **kwargs: calls.append(args),
            ),
        ):
            _, workspace, _ = launcher.paths()
            target = workspace / "models/diffusion/model.bin"
            target.parent.mkdir(parents=True)
            target.write_bytes(self.content)
            self.assertEqual(
                launcher.main(
                    ["--context", str(self.context), "start", "--port", "8123"]
                ),
                0,
            )
        args = calls[0]
        self.assertIn("127.0.0.1:8123:8188", args)
        self.assertIn("--detach", args)
        self.assertEqual(args.count("--rm"), 1)
        self.assertIn("max-size=10mb", args)
        self.assertNotIn("--privileged", args)

    def test_cli_help_and_unknown_action(self):
        with self.assertRaises(SystemExit) as help_exit:
            launcher.main(["--help"])
        self.assertEqual(help_exit.exception.code, 0)
        with self.assertRaises(SystemExit) as bad_exit:
            launcher.main(["--context", str(self.context), "unknown"])
        self.assertEqual(bad_exit.exception.code, 2)


if __name__ == "__main__":
    unittest.main()
