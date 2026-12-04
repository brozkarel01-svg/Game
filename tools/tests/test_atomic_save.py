"""Exercise a real short write in an isolated Godot child, without mock storage."""
from pathlib import Path
import os
import shutil
import signal
import subprocess
import sys
import tempfile

PROJECT = Path(__file__).resolve().parents[2]


def main():
    godot = shutil.which(os.environ.get("GODOT_BIN", "godot"))
    if not godot:
        print("Godot not found. Install Godot 4.6.3 or set GODOT_BIN.", file=sys.stderr)
        return 1
    with tempfile.TemporaryDirectory(prefix="utr-atomic-save-") as temp:
        env = os.environ.copy()
        for key, name in [("XDG_DATA_HOME", "data"), ("XDG_CONFIG_HOME", "config"), ("XDG_CACHE_HOME", "cache")]:
            folder = Path(temp) / name
            folder.mkdir()
            env[key] = str(folder)
        command = [godot, "--headless", "--path", str(PROJECT), "--script", "res://tools/tests/atomic_save_probe.gd", "--"]

        def run(mode, before_exec=None):
            result = subprocess.run(command + [mode], env=env, text=True,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                    preexec_fn=before_exec, timeout=30)
            print(result.stdout.strip())
            return result.returncode == 0 and "PASS:" in result.stdout and "ERROR:" not in result.stdout and "SCRIPT ERROR" not in result.stdout

        if not run("prepare"):
            return 1
        if os.name != "posix":
            print("SKIP: real short-write injection requires POSIX RLIMIT_FSIZE.")
            return 0
        import resource

        def limit_writes():
            signal.signal(signal.SIGXFSZ, signal.SIG_IGN)
            resource.setrlimit(resource.RLIMIT_FSIZE, (1024, 1024))

        return 0 if run("limited", limit_writes) else 1


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, subprocess.TimeoutExpired) as error:
        print(f"Atomic save test could not complete: {error}", file=sys.stderr)
        sys.exit(1)
