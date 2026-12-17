"""Compiles nimaki's C ABI (tools/cabi.nim) and puts the library in the wheel."""
import os
import platform
import shutil
import subprocess
import sys
import sysconfig
from pathlib import Path

from hatchling.builders.hooks.plugin.interface import BuildHookInterface

LIBRARY = {"darwin": "libnimaki.dylib", "win32": "nimaki.dll"}.get(sys.platform, "libnimaki.so")


class NimLibrary(BuildHookInterface):
    def initialize(self, version, build_data):
        here = Path(self.root)
        repo = here.parent
        # tools/setup.sh puts Nim in NIM_HOME when it is not on the PATH
        nim_home = os.environ.get("NIM_HOME", Path.home() / ".local/nim")
        path = os.pathsep.join([os.environ["PATH"], str(Path(nim_home, "bin"))])
        nim = shutil.which("nim", path=path)
        if not nim or not (repo / "deps/regex").exists():
            raise RuntimeError("nimaki compiles from its repository: run `sh tools/setup.sh` there first")

        env = {**os.environ, "PATH": path}
        tag = sysconfig.get_platform().replace("-", "_").replace(".", "_")
        if sys.platform == "darwin":
            env["MACOSX_DEPLOYMENT_TARGET"] = "11.0"
            tag = f"macosx_11_0_{platform.machine()}"
        subprocess.run([nim, "r", "tools/cabi.nim", "--build"], cwd=repo, env=env, check=True)
        shutil.copy(repo / "build/cabi" / LIBRARY, here / "src/nimaki" / LIBRARY)

        build_data["artifacts"].append(f"src/nimaki/{LIBRARY}")
        build_data["pure_python"] = False
        build_data["tag"] = f"py3-none-{tag}"  # ctypes: any Python 3, one platform
