#!/usr/bin/env python3
"""Surface compiler failures as GitHub check annotations, even for huge logs."""
import re
import sys
from pathlib import Path

lines = Path(sys.argv[1]).read_text(errors="replace").splitlines()
errors = [line.strip() for line in lines if re.search(r"(?:\berror:|\bfatal error:|undefined symbols|\*\* BUILD FAILED \*\*)", line, re.I)]
for line in errors[-30:] or lines[-20:]:
    line = line.replace('%', '%25').replace('\r', '%0D').replace('\n', '%0A')
    print(f"::error::{line[:3000]}")
