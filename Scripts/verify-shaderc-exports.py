#!/usr/bin/env python3
"""Check all shaderc symbols eagerly required by the bundled LWJGL binding."""
import pathlib
import re
import subprocess
import sys

javap = pathlib.Path(sys.argv[1]).read_text()
required = set(re.findall(r'// String (shaderc_[A-Za-z0-9_]+)', javap))
if 'shaderc_compile_options_set_max_id_bound' not in required:
    # Older LWJGL bindings may not require this symbol; reject only an empty
    # list, which indicates that javap output or the parser is broken.
    if not required:
        sys.exit('No shaderc symbols found in LWJGL bytecode')
exports = subprocess.check_output(['nm', '-gU', sys.argv[2]], text=True)
exported = set(re.findall(r'\b_(shaderc_[A-Za-z0-9_]+)\b', exports))
missing = sorted(required - exported)
if missing:
    sys.exit('shaderc missing required exports: ' + ', '.join(missing))
if 'shaderc_compile_options_set_max_id_bound' not in exported:
    sys.exit('shaderc is missing shaderc_compile_options_set_max_id_bound')
print(f'Verified {len(required)} LWJGL shaderc exports in {sys.argv[2]}')
