"""Runs the Lua unit tests (tests/lua/run.lua) inside the Lua 5.1 Docker image.

Skipped when Docker or the image is missing. Build it with: docker build -t total-blindness-lua tools/lua
"""
import shutil
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
IMAGE = "total-blindness-lua:latest"


def image_available():
    docker = shutil.which("docker")
    return bool(docker) and subprocess.run([docker, "image", "inspect", IMAGE], capture_output=True).returncode == 0


@unittest.skipUnless(image_available(), "Docker image total-blindness-lua not available")
class LuaModuleTests(unittest.TestCase):
    def test_lua_suites(self):
        proc = subprocess.run(
            ["docker", "run", "--rm", "-v", f"{ROOT}:/repo", "-w", "/repo", IMAGE, "lua5.1", "tests/lua/run.lua"],
            capture_output=True, text=True)
        self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)


if __name__ == "__main__":
    unittest.main()
