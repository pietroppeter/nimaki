# The renderer in src/; the docs' dependencies are on the path from nim.cfg.
import std/[os, strutils]
switch("path", thisDir() / "src")
switch("hints", "off")

# The JavaScript build hashes strings with murmur and integers as themselves (decision 0027): Nim's
# default hashes (farmhash, Wang Yi) multiply 64-bit numbers, which JavaScript does by hand, some 25
# times slower. The C build keeps the default hashes, which are as fast there. `defined(js)` is
# false while this file runs (Nim learns the backend later), so the command line says which build
# this is: `nim js`, or `-b:js` / `--backend:js` with `nim r` or `nim c`.
proc jsBuild(): bool =
  result = getCommand() == "js"
  for i in 2..paramCount():  # the compiler's options, up to the file it compiles
    let p = paramStr(i).toLowerAscii.replace('=', ':')
    if not p.startsWith("-"): break
    if p in ["-b:js", "--b:js", "-backend:js", "--backend:js"]: result = true
    elif p.startsWith("-b:") or p.startsWith("--b:") or p.startsWith("-backend:") or
         p.startsWith("--backend:"): result = false
if jsBuild():
  switch("define", "nimStringHash2")
  switch("define", "nimIntHash1")
