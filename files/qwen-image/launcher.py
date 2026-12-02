#!/usr/bin/env python3
"""Run the pinned, local Qwen Image ComfyUI container."""

import argparse
import fcntl
import hashlib
import json
import os
import re
import subprocess
import sys
from pathlib import Path
from urllib.parse import quote

FILES = (
    "Containerfile",
    "ComfyUI.tar.gz",
    "requirements.lock",
    "gpu-check.py",
    "pins.json",
    "workflow.json",
)
IMAGE_RE = re.compile(r"^[0123456789abcdfghijklmnpqrsvwxyz]{32}-")


class LauncherError(Exception):
    pass


def load_config(context):
    context = Path(context).resolve()
    missing = [name for name in FILES if not (context / name).is_file()]
    if missing:
        raise LauncherError(
            f"incomplete build context {context}: missing {', '.join(missing)}"
        )
    prefix = context.name.split("-", 1)[0]
    if not IMAGE_RE.match(context.name):
        raise LauncherError(
            f"context directory must be a Nix store basename, got {context.name!r}"
        )
    try:
        pins = json.loads((context / "pins.json").read_text())
    except (OSError, json.JSONDecodeError) as exc:
        raise LauncherError(f"cannot read pins.json: {exc}") from exc
    if not isinstance(pins.get("models"), list) or not pins["models"]:
        raise LauncherError("pins.json must contain a non-empty models list")
    return context, pins, f"localhost/qwen-image:{prefix}"


def paths():
    home = Path(os.environ.get("QWEN_IMAGE_HOME", "/var/lib/qwen-image"))
    if (
        not home.is_dir()
        or home.stat().st_uid != os.geteuid()
        or home.stat().st_mode & 0o077
    ):
        raise LauncherError(
            f"runtime home {home} must exist, be owned by this user, and have mode 0700"
        )
    runtime = os.environ.get("XDG_RUNTIME_DIR")
    if not runtime or not Path(runtime).is_dir():
        raise LauncherError("XDG_RUNTIME_DIR must name an existing runtime directory")
    workspace = home / "workspace"
    for name in ("models", "input", "output", "user", "cache", "temp"):
        (workspace / name).mkdir(parents=True, exist_ok=True, mode=0o700)
    (home / "containers").mkdir(exist_ok=True, mode=0o700)
    (home / "build-wheels").mkdir(exist_ok=True, mode=0o700)
    (Path(runtime) / "qwen-image-podman").mkdir(exist_ok=True, mode=0o700)
    (home / "tmp").mkdir(exist_ok=True, mode=0o700)
    (home / "cache").mkdir(exist_ok=True, mode=0o700)
    return home, workspace, Path(runtime) / "qwen-image-podman"


def podman_args(home, runroot):
    return ["podman", "--root", str(home / "containers"), "--runroot", str(runroot)]


def invoke(args, *, env=None, capture=False):
    try:
        result = subprocess.run(
            args,
            check=True,
            text=True,
            env=env,
            stdout=subprocess.PIPE if capture else None,
        )
        return result.stdout.strip() if capture else ""
    except FileNotFoundError as exc:
        raise LauncherError("Podman or curl is not installed") from exc
    except subprocess.CalledProcessError as exc:
        raise LauncherError(
            f"command failed ({exc.returncode}): {' '.join(args)}"
        ) from exc


def podman_env(home):
    env = os.environ.copy()
    env["TMPDIR"] = str(home / "tmp")
    env["XDG_CACHE_HOME"] = str(home / "cache")
    return env


def model_file(workspace, model):
    rel = Path(model["path"])
    if rel.is_absolute() or ".." in rel.parts:
        raise LauncherError(f"unsafe model path in pins.json: {rel}")
    return workspace / "models" / rel


def sha256_file(path):
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def verify_model(path, model):
    if not path.is_file():
        return False
    if path.stat().st_size != model["size"]:
        raise LauncherError(
            f"existing model has wrong size; refusing to overwrite: {path}"
        )
    if sha256_file(path) != model["sha256"]:
        raise LauncherError(
            f"existing model has wrong SHA-256; refusing to overwrite: {path}"
        )
    return True


def download_models(pins, workspace, env):
    for model in pins["models"]:
        path = model_file(workspace, model)
        path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
        if verify_model(path, model):
            print(f"verified {path}")
            continue
        partial = path.with_name(path.name + ".part")
        if partial.exists() and partial.stat().st_size > model["size"]:
            raise LauncherError(
                f"partial download is larger than pinned model; inspect or remove it: {partial}"
            )
        if partial.exists() and partial.stat().st_size == model["size"]:
            if sha256_file(partial) != model["sha256"]:
                raise LauncherError(
                    f"partial download has wrong SHA-256; inspect or remove it: {partial}"
                )
            os.replace(partial, path)
            print(f"installed {path}")
            continue
        url = (
            f"https://huggingface.co/{pins['model_repository']}/resolve/"
            f"{pins['model_revision']}/{quote(model['path'], safe='/')}?download=true"
        )
        invoke(
            [
                "curl",
                "--fail",
                "--location",
                "--retry",
                "3",
                "--connect-timeout",
                "30",
                "--continue-at",
                "-",
                "--output",
                str(partial),
                url,
            ],
            env=env,
        )
        if not partial.is_file() or partial.stat().st_size != model["size"]:
            raise LauncherError(
                f"download size mismatch for {path}; resumable data kept at {partial}"
            )
        if sha256_file(partial) != model["sha256"]:
            raise LauncherError(
                f"download SHA-256 mismatch; resumable data kept at {partial}"
            )
        os.replace(partial, path)
        print(f"installed {path}")


def image_run(base, image, workspace, extra=(), command=()):
    return base + [
        "run",
        "--rm",
        "--init",
        "--ulimit=core=0",
        "--pull=never",
        "--userns=keep-id",
        "--group-add",
        "keep-groups",
        "--network=pasta",
        "--ipc=private",
        "--pid=private",
        "--privileged=false",
        "--device",
        "/dev/kfd",
        "--device",
        os.environ.get("QWEN_IMAGE_RENDER_NODE", "/dev/dri/renderD128"),
        "--cap-drop",
        "ALL",
        "--security-opt",
        "no-new-privileges",
        "--shm-size",
        "4g",
        "--http-proxy=false",
        "--read-only",
        "--tmpfs",
        "/tmp:rw,size=4g",
        "--umask",
        "0077",
        "--volume",
        f"{workspace}:/data:rw",
        *extra,
        image,
        *command,
    ]


def main(argv=None):
    parser = argparse.ArgumentParser(prog="qwen-image", description=__doc__)
    parser.add_argument(
        "--context", required=True, help="immutable Nix-store build context"
    )
    sub = parser.add_subparsers(dest="action", required=True)
    for action in ("setup", "doctor", "download", "start", "stop", "logs", "status"):
        command = sub.add_parser(action)
        if action == "start":
            command.add_argument("--port", type=int, default=8188)
    args = parser.parse_args(argv)
    if args.action == "start" and not 1 <= args.port <= 65535:
        parser.error("--port must be between 1 and 65535")
    try:
        context, pins, image = load_config(args.context)
        home, workspace, runroot = paths()
        lock_path = home / "launcher.lock"
        with lock_path.open("a") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            base = podman_args(home, runroot)
            env = podman_env(home)
            if args.action == "setup":
                invoke(
                    base
                    + [
                        "build",
                        "--tag",
                        image,
                        "--build-arg",
                        f"BASE_IMAGE={pins['base_image']}",
                        "--volume",
                        f"{home / 'build-wheels'}:/wheels:ro",
                        "--file",
                        str(context / "Containerfile"),
                        str(context),
                    ],
                    env=env,
                )
                doctor(base, image, workspace, env)
                install_workflow(context, workspace)
                download_models(pins, workspace, env)
            elif args.action == "doctor":
                doctor(base, image, workspace, env)
            elif args.action == "download":
                download_models(pins, workspace, env)
            elif args.action == "start":
                for model in pins["models"]:
                    path = model_file(workspace, model)
                    if not path.is_file() or path.stat().st_size != model["size"]:
                        raise LauncherError(
                            f"model is missing or has wrong size; run download or inspect: {model['path']}"
                        )
                install_workflow(context, workspace)
                invoke(
                    image_run(
                        base,
                        image,
                        workspace,
                        [
                            "--detach",
                            "--name",
                            "qwen-image",
                            "--log-driver",
                            "k8s-file",
                            "--log-opt",
                            "max-size=10mb",
                            "--publish",
                            f"127.0.0.1:{args.port}:8188",
                        ],
                    ),
                    env=env,
                )
                print(
                    f"Container starting; open http://127.0.0.1:{args.port} once ComfyUI is ready"
                )
            elif args.action == "stop":
                invoke(base + ["stop", "qwen-image"], env=env)
            elif args.action == "logs":
                invoke(base + ["logs", "--tail", "200", "qwen-image"], env=env)
            else:
                listing = invoke(
                    base
                    + [
                        "ps",
                        "--all",
                        "--filter",
                        "name=qwen-image",
                        "--format",
                        "{{.Names}} {{.Status}}",
                    ],
                    env=env,
                    capture=True,
                )
                print(listing)
    except (LauncherError, OSError, KeyError, TypeError) as exc:
        print(f"qwen-image: {exc}", file=sys.stderr)
        return 1
    return 0


def doctor(base, image, workspace, env):
    invoke(
        image_run(
            base, image, workspace, ["--entrypoint", "python"], ["/opt/gpu-check.py"]
        ),
        env=env,
    )


def install_workflow(context, workspace):
    destination = workspace / "user" / "default" / "workflows" / "Qwen Image 2.1.json"
    destination.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    try:
        with destination.open("xb") as stream:
            stream.write((context / "workflow.json").read_bytes())
    except FileExistsError:
        pass


if __name__ == "__main__":
    raise SystemExit(main())
