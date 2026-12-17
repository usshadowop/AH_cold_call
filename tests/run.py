#!/usr/bin/env python3
"""Runs AH Cold Call's headless tests under Lua 5.1: lua5.1 on the PATH, else the lupa package (pip install lupa)."""
import os, shutil, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def whisper_check():
    bad = []
    for name in os.listdir(os.path.join(ROOT, "AHColdCall")):
        if not name.endswith((".lua", ".toc", ".xml")):
            continue
        with open(os.path.join(ROOT, "AHColdCall", name), encoding="utf-8") as f:
            if "TELL_MESSAGE" in f.read():
                bad.append(name)
    if bad:
        print("FAIL the whisper sound (SOUNDKIT.TELL_MESSAGE) is used in: " + ", ".join(bad))
        return False
    return True

def main():
    ok = whisper_check()
    lua = shutil.which("lua5.1")
    if lua:
        r = subprocess.run([lua, os.path.join(ROOT, "tests", "run_tests.lua"), ROOT])
        ok = ok and r.returncode == 0
    else:
        import lupa.lua51 as lupa
        rt = lupa.LuaRuntime(unpack_returned_tuples=True)
        code = open(os.path.join(ROOT, "tests", "run_tests.lua"), encoding="utf-8").read()
        exit_code = [0]
        rt.globals().os.exit = lambda c=0: exit_code.__setitem__(0, c)
        chunk = rt.eval("function(src, root) return assert(loadstring(src, '@run_tests.lua'))(root) end")
        chunk(code, ROOT)
        ok = ok and exit_code[0] == 0
    sys.exit(0 if ok else 1)

if __name__ == "__main__":
    main()
