#!/bin/sh
# How every number of the post *What next for speed* (27 Dec 2026 A) was made, on main at 04b72cd,
# Nim 2.2.4, Node 22, a 4-core cloud machine. Run from the root of nimaki, after sh tools/setup.sh.
# The machine is noisy (the same build moves by 20% from one run to the next), so builds that are
# compared run interleaved, several times, and small changes are counted in machine instructions
# (callgrind) rather than timed.
set -e
D=docs/devlog/data/what_next_for_speed
# 1. Where main stands: the benchmark, all four engines (needs wasi-libc and
#    libclang-rt-18-dev-wasm32 for the WebAssembly build).
nim c -d:release -o:build/bench/bench tools/bench.nim
build/bench/bench --rounds:5 --engines:c,js,wasm,pele --out:$D/bench-main.json
# 2. Where the time goes: callgrind for C, Node's profiler for JavaScript.
sh tools/bench_cprofile.sh $D                                   # c-self.txt, c-inclusive.txt
nim r tools/webbuild.nim --only:all --no-minify --out:build/bench/raw
node tools/bench_profile.mjs build/bench/raw/nimaki.js $D/js-profile-main.json
# 3. Reading against drawing, in the three engines.
nim c -d:release -o:build/bench/phases $D/phases.nim && build/bench/phases 10 > $D/phases-c.txt
nim js -d:danger -d:nodejs -o:build/bench/phases.js $D/phases.nim
TZ=UTC node build/bench/phases.js 10 > $D/phases-js.txt
TZ=UTC node $D/pele_phases.mjs 10 > $D/phases-pele.txt
# 4. C compiler flags: one bench per set of flags, then five interleaved runs (flags.txt), and
#    one callgrind run of each (flags-instructions.txt). PGO trains on two rounds of the corpus.
#    release: -d:release   lto: --passC:-flto --passL:-flto   clang: --cc:clang
#    clanglto: both   arc: --mm:arc   pgo: -fprofile-generate, then -fprofile-use
#    difftest with clang and LTO: nim r -d:release --cc:clang --passC:-flto --passL:-flto tools/difftest.nim
# 5. The regex engine by pattern: a timer around every call of the engine in jsregex.nim's
#    withEngine (not committed), over five passes of the corpus (regex-cost.txt).
# 6. The literal check: jsregex-spaced.diff applied, difftest and tests/test_jsregex.nim, then
#    valgrind --tool=callgrind build/bench/bench --engines:c --rounds:1, with and without it
#    (c-spaced-instructions.txt; c-spaced.txt the interleaved timings).
# 7. nim js without the copies of a call's result: Nim 2.2.4 copied, jsgen-fresh-calls.diff
#    applied, the compiler rebuilt (bin/nim c -d:release compiler/nim.nim), nimaki.js built with it
#    (webbuild --only:all --no-minify) and checked with difftest --web:FILE, then four interleaved
#    benches of the two files as build/web/nimaki.js (js-copies.txt; patched2 adds parameters
#    into a closure's environment, which changed nothing), and its profile (js-profile-patched.json).
# 8. TextDecoder for the SVG handed to JavaScript (jsapi.resultOf): js-textdecoder.txt, the same way.
