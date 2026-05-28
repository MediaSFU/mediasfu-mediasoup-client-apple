import os
import shutil


def _is_valid_depot_tools(path: str) -> bool:
    if not path:
        return False
    return os.path.isfile(os.path.join(path, "gn.py")) and os.path.exists(os.path.join(path, "ninja"))


def _discover_depot_tools() -> str:
    configured = os.environ.get("DEPOT_TOOLS_PATH", "")
    if _is_valid_depot_tools(configured):
        return configured

    path_entries = os.environ.get("PATH", "").split(os.pathsep)
    for entry in path_entries:
        if _is_valid_depot_tools(entry):
            return entry

    ninja_path = shutil.which("ninja")
    if ninja_path:
        candidate = os.path.dirname(ninja_path)
        if _is_valid_depot_tools(candidate):
            return candidate

    raise RuntimeError(
        "Unable to resolve depot_tools. Set DEPOT_TOOLS_PATH to a depot_tools checkout containing gn.py and ninja."
    )


DEPOT_TOOLS_PATH = _discover_depot_tools()