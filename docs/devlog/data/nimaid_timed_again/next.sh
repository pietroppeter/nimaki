#!/bin/sh
# Early tests of what Nimaid could try next for speed, for the section *What could come next* of
# the post *Nimaid 0.6.2, timed again*. Run from the root of nimaki after measure.sh (it needs
# build/nimaid and nimaid-0.6.2.json). Each step is added to the ones before it, on top of
# Nimaid 0.6.2, in a worktree build/nimaid-next:
#   1 next-font.patch   keep the font loaded between calls of the public function
#   2 next-theme.patch  build each of Mermaid's five themes once, not twice for every diagram
#   3 --mm:arc          Nim's reference counting without the cycle collector
#   4 LTO               the C compiler optimises across files (-flto)
# Every step is checked to give the same SVG, byte for byte, as 0.6.2 (dump.nim), then timed
# with the measure.nim of *nimaki and Nimaid* three times; next-N.json keeps the three runs.
# Times on a shared machine move by a tenth or more from run to run, so each step also counts the
# instructions it runs with valgrind (count.nim, one pass each way), which do not move.
# The patches are not proposed anywhere: they are measurements only.
set -e
here=docs/devlog/data/nimaid_timed_again
before=docs/devlog/data/nimaki_and_nimaid
new=50157099106f8bce987ec88ab545b43cb6045769   # Nimaid 0.6.2
nd=build/nimaid
wt=build/nimaid-next
cases="corpus/cases.json $before/nimaki.json $here/nimaid-0.6.2.json"
git -C $nd worktree remove -f ../nimaid-next 2>/dev/null || true
git -C $nd worktree add -q -f --detach ../nimaid-next $new
flags="-d:release --hints:off --warnings:off"
nim c $flags --skipParentCfg --path:$nd/src -o:build/dump-0 $here/dump.nim
build/dump-0 $cases build/next-0.svg
run() {  # run N extra-flags
  nim c $flags --skipParentCfg $2 --path:$wt/src -o:build/dump-$1 $here/dump.nim
  build/dump-$1 $cases build/next-$1.svg
  cmp -s build/next-0.svg build/next-$1.svg || { echo "ERROR step $1 draws differently"; exit 1; }
  nim c $flags $2 --skipParentCfg -d:side=nimaid --path:$wt/src -o:build/measure-next $before/measure.nim
  out="["
  for r in 1 2 3; do
    build/measure-next --time $cases build/next-run.json
    out="$out$(cat build/next-run.json)"
    [ $r -lt 3 ] && out="$out,"
  done
  nim c $flags --skipParentCfg $2 --debugger:native --path:$wt/src -o:build/count-next $here/count.nim
  ir=""
  for way in public shapes text; do
    valgrind --tool=callgrind --callgrind-out-file=build/next.cg build/count-next $cases $way > /dev/null 2>&1
    ir="$ir\"$way\": $(grep '^totals:' build/next.cg | cut -d' ' -f2),"
  done
  echo "{\"runs\": $out], \"instructions\": {${ir%,}}}" > $here/next-$1.json
  echo "next: step $1 timed, same SVG as 0.6.2"
}
run 0 ""
git -C $wt apply ../../$here/next-font.patch;  run 1 ""
git -C $wt apply ../../$here/next-theme.patch; run 2 ""
run 3 "--mm:arc"
run 4 "--mm:arc --passC:-flto --passL:-flto"
git -C $nd worktree remove -f ../nimaid-next
