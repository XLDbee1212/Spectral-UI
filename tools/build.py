import base64
import hashlib
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src")
ASSETS = os.path.join(ROOT, "assets")
OUT = os.path.join(ROOT, "dist", "Spectral.lua")


def pack_assets():
    files = {}
    for folder, _, names in os.walk(ASSETS):
        for file in names:
            if file.endswith(".png"):
                path = os.path.join(folder, file)
                files[os.path.relpath(path, ASSETS).replace("\\", "/")[:-4]] = open(path, "rb").read()
    version = hashlib.sha256(b"".join(name.encode() + files[name] for name in sorted(files))).hexdigest()[:10]
    lines = [f'\t["{name}"] = "{base64.b64encode(files[name]).decode()}",' for name in sorted(files)]
    return f'return {{ Version = "{version}", Files = {{\n' + "\n".join(lines) + "\n} }\n", len(files)


def main():
    packed, pictures = pack_assets()
    modules = {"packed_assets": packed}
    for folder, _, names in os.walk(SRC):
        for file in names:
            if file.endswith(".lua"):
                path = os.path.join(folder, file)
                modules[os.path.relpath(path, SRC).replace("\\", "/")[:-4]] = open(path, encoding="utf-8").read()
    for name, text in modules.items():
        for wanted in re.findall(r'import\("([^"]+)"\)', text):
            if wanted not in modules:
                sys.exit(f"{name} imports {wanted}, which does not exist")
    parts = ["local modules, loaded = {}, {}\nlocal function import(name)\n\tif loaded[name] == nil then\n\t\tloaded[name] = modules[name]()\n\tend\n\treturn loaded[name]\nend\n"]
    for name in sorted(modules):
        parts.append(f'\nmodules["{name}"] = function()\n{modules[name].rstrip()}\nend\n')
    parts.append('\nreturn import("main")\n')
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8", newline="\n") as file:
        file.write("".join(parts))
    print(f"{OUT}: {os.path.getsize(OUT) // 1024} KB, {len(modules)} modules, {pictures} pictures")
    compiler = os.environ.get("LUAU_COMPILE") or shutil.which("luau-compile")
    if not compiler:
        print("not compiled, luau-compile was not found")
        return
    code = subprocess.run([compiler, "--null", OUT]).returncode
    print("compile exit", code)
    sys.exit(code)


main()
