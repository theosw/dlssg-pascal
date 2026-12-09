# SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
"""Run an optional research probe through a supplied Windows SSH host's GPU lock."""
import base64
import re
import subprocess
import uuid


def add_remote_arguments(parser):
    parser.add_argument("--host", help="OpenSSH host alias for the Windows GPU machine")
    parser.add_argument("--remote-root", help="Windows directory containing gpu-lock.ps1 and runs/")


class RemoteRun:
    def __init__(self, parser, args, prefix):
        if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]*", args.host or ""):
            parser.error("--host requires an OpenSSH host alias")
        root = (args.remote_root or "").replace(chr(92), "/").rstrip("/")
        if not re.fullmatch(r"[A-Za-z]:/(?:[A-Za-z0-9._ -]+/)*[A-Za-z0-9._ -]+", root) or any(
            part in {".", ".."} for part in root.split("/")
        ):
            parser.error("--remote-root requires an absolute Windows directory")
        if not re.fullmatch(r"[A-Za-z0-9_-]+", args.tag):
            parser.error("tag must contain only letters, digits, hyphens and underscores")
        self.host = args.host
        self.tag = prefix + args.tag
        self.lock = root + "/gpu-lock.ps1"
        self.directory = root + "/runs/" + self.tag + "-" + uuid.uuid4().hex[:8]

    def powershell(self, command, **kwargs):
        script = "$ErrorActionPreference='Stop';$ProgressPreference='SilentlyContinue';" + command
        encoded = base64.b64encode(script.encode("utf-16le")).decode("ascii")
        return subprocess.run(
            ["ssh", self.host, "powershell", "-NoProfile", "-EncodedCommand", encoded],
            check=True, **kwargs
        )

    def stage(self, directory):
        self.powershell(f"New-Item -ItemType Directory -Path '{self.directory}' | Out-Null")
        subprocess.run(
            ["scp", "-r", *map(str, directory.iterdir()), f"{self.host}:{self.directory}/"],
            check=True
        )

    def execute(self, command, timeout, log):
        script = (f"& '{self.lock}' -Tag '{self.tag}' -WorkingDirectory '{self.directory}' "
                  f"-Command '{command}' -TimeoutSeconds {timeout}")
        with log.open("w", encoding="utf-8") as stream:
            self.powershell(script, stdout=stream, stderr=subprocess.STDOUT)
        if "[gpu-lock] exit code 0" not in log.read_text(encoding="utf-8", errors="replace"):
            raise RuntimeError(f"GPU child did not report success. See {log}")

    def collect(self, subpath, destination):
        subprocess.run(["scp", "-r", f"{self.host}:{self.directory}/{subpath}", str(destination)], check=True)
