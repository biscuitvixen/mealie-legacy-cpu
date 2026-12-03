"""Import Mealie and every compiled extension module installed beside it.

Mealie imports some compiled packages only when a feature is first used
(Pillow's HEIF plugin on an upload, for instance), so importing the app
alone leaves them unloaded. This finds every extension module in
site-packages and imports it, so code that runs as a library loads is
covered, except builds for a newer CPU that their package selects only
after checking for it. Code that only runs when a function is called is
not covered.

An illegal instruction kills the process, which is the failure this
exists to catch. Any other import error is printed and fails the run
too: NumPy, for one, reports a missing CPU feature as an exception.
"""

from __future__ import annotations

import importlib
import sys
import sysconfig
from pathlib import Path

SITE_PACKAGES = Path(sysconfig.get_paths()["purelib"])

# Modules that cannot load in the image whatever the CPU. Pillow's Tk
# bridge links libtk, which the image does not ship and Mealie never uses.
SKIPPED = {"PIL._imagingtk"}

# Builds of a module for a newer CPU, which their package imports only
# after asking the CPU whether it can run them. RapidFuzz ships each of
# its compiled modules twice, plain and _avx2.
CPU_VARIANT_SUFFIXES = ("_avx2",)


def _extension_modules(site: Path) -> list[str]:
    """Return the dotted name of every extension module under site."""
    names = []
    for path in site.rglob("*.so"):
        parts = path.relative_to(site).parts
        # Vendored shared libraries, loaded by the modules that link them.
        if parts[0].endswith(".libs"):
            continue
        name = ".".join([*parts[:-1], path.name.split(".")[0]])
        if name not in SKIPPED and not name.endswith(CPU_VARIANT_SUFFIXES):
            names.append(name)
    return sorted(names)


def main() -> int:
    """Import everything and return the number of modules that failed."""
    import mealie.app  # noqa: F401

    # Let RapidFuzz pick its build for this CPU, as Mealie's fuzzy matching
    # does, and run it once.
    from rapidfuzz import fuzz

    fuzz.ratio("tomato", "tomatoes")

    names = _extension_modules(SITE_PACKAGES)
    failed = 0
    for name in names:
        try:
            importlib.import_module(name)
        except Exception as error:  # noqa: BLE001 - any failure is reported, none is fatal here
            print(f"{name}: {type(error).__name__}: {error}")
            failed += 1
    print(f"imported {len(names) - failed} of {len(names)} extension modules")
    return failed


if __name__ == "__main__":
    sys.exit(1 if main() else 0)
