"""Local preflight. No sign-in, model requests or remote-control session."""
import json
import os
from pathlib import Path
import selectors
import socket
import subprocess
import sys
import tempfile


def check_socket(directory):
    directory.mkdir(mode=0o700, exist_ok=True)
    if directory.is_symlink() or not directory.is_dir() or directory.stat().st_uid != os.geteuid():
        raise RuntimeError("Unsafe runtime directory. Check its owner or choose another private home.")
    directory.chmod(0o700)
    with tempfile.TemporaryDirectory(dir=directory) as work:
        with socket.socket(socket.AF_UNIX) as sock:
            sock.bind(str(Path(work) / "test.sock"))


def check_server():
    request = {"method": "initialize", "id": 1, "params": {
        "clientInfo": {"name": "llr_setup", "version": "1.0"}}}
    with subprocess.Popen(["codex", "app-server", "--listen", "stdio://"],
                          stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                          stderr=subprocess.DEVNULL) as proc:
        try:
            proc.stdin.write(json.dumps(request).encode() + b"\n")
            proc.stdin.flush()
            with selectors.DefaultSelector() as poll:
                poll.register(proc.stdout, selectors.EVENT_READ)
                if not poll.select(timeout=20):
                    raise RuntimeError("Codex app-server timed out.")
                line = proc.stdout.readline()
                if not line:
                    raise RuntimeError("Codex app-server exited before replying.")
                response = json.loads(line)
                if response.get("id") != 1 or "result" not in response:
                    raise RuntimeError("Unexpected Codex startup response.")
        finally:
            proc.terminate()
            try:
                proc.wait(timeout=3)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait()


if __name__ == "__main__":
    try:
        check_socket(Path(os.environ["XDG_RUNTIME_DIR"]))
    except (OSError, RuntimeError) as error:
        sys.exit(f"Private socket check failed: {error}. Use Ubuntu home, not shared storage.")
    print("Private socket OK", flush=True)
    try:
        check_server()
    except (OSError, RuntimeError, ValueError) as error:
        sys.exit(f"Local startup failed: {error} Check codex --version and ~/.codex permissions.")
    print("Local Codex app-server OK. Remote pairing has not been tested.")
