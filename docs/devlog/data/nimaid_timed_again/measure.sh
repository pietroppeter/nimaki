#!/bin/sh
# Writes the data of the post *Nimaid 0.6.2, timed again*. Run from the root of nimaki, after
# `sh tools/setup.sh`. It uses the measure.nim of the post *nimaki and Nimaid*, unchanged, and
# times nimaki, Nimaid 0.6.1 and Nimaid 0.6.2 one after the other on the same machine.
# Nimaid (MIT, Copyright (c) Ghazali) is cloned into build/nimaid. Both versions read the same font
# file (build/nimaid/fonts, the same in both). Version 0.6.1 finds its dagre in dagre_nim/src;
# 0.6.2 moved it into src/nimaid.
# Nimaid is built with --skipParentCfg: measure.nim sits inside nimaki, whose nim.cfg changes Nim's
# hash functions (decision 0017), and Nimaid is timed with Nim's own settings, as its users build
# it. nimaki is built with its nim.cfg, as its users build it.
set -e
# Run with --steps to time only the steps at the end.
here=docs/devlog/data/nimaid_timed_again
before=docs/devlog/data/nimaki_and_nimaid
old=bd5d7cbccae487b2bda3aed7a9095ba609718654   # Nimaid 0.6.1, 3 December 2026
new=50157099106f8bce987ec88ab545b43cb6045769   # Nimaid 0.6.2, 25 December 2026
nd=build/nimaid
[ -d $nd ] || git clone -q https://github.com/ghazalialshafi/nimaid $nd
flags="-d:release --hints:off --warnings:off"
if [ "$1" != "--steps" ]; then
nim c $flags -d:side=nimaki -o:build/measure-nimaki $before/measure.nim
git -C $nd checkout -q $old
nim c $flags --skipParentCfg -d:side=nimaid --path:$nd/src --path:$nd/dagre_nim/src -o:build/measure-nimaid-0.6.1 $before/measure.nim
git -C $nd checkout -q $new
nim c $flags --skipParentCfg -d:side=nimaid --path:$nd/src -o:build/measure-nimaid-0.6.2 $before/measure.nim
# Which cases 0.6.2 draws; the timing below is on the cases both nimaki and 0.6.2 draw.
build/measure-nimaid-0.6.2 --status corpus/cases.json $here/nimaid-0.6.2.json
# A shared machine is slower at some moments than at others: three rounds, each renderer in turn,
# and the post keeps the fastest of the three.
for round in 1 2 3; do
  for side in nimaki nimaid-0.6.1 nimaid-0.6.2; do
    build/measure-$side --time corpus/cases.json $before/nimaki.json $here/nimaid-0.6.2.json $here/time-$side-$round.json
  done
done
if cmp -s $before/nimaid.json $here/nimaid-0.6.2.json; then same=yes; else same=no; fi
echo "measure: 0.6.2 draws the same cases as 0.6.1: $same"
fi

# Where the time went: 0.6.2's speed-ups are one commit (f8bcc9a, "Performance improvements").
# Its files are put one group at a time on top of 0.6.1, each group added to the ones before, and
# each build is timed the same way, three rounds (time-step-N-R.json). A group is a set of files that compile
# together.
fast=f8bcc9a
set -- \
  "purevg/ttf.nim" \
  "purevg/fonts.nim textmetrics.nim" \
  "svg.nim" \
  "flowparser.nim preprocess.nim dagre/order.nim"
files=""
step=0
for group in "$@"; do
  step=$((step + 1))
  files="$files $group"
  wt=build/nimaid-step
  git -C $nd worktree remove -f ../nimaid-step 2>/dev/null || true
  git -C $nd worktree add -q -f --detach ../nimaid-step $old
  for f in $files; do git -C $wt checkout -q $fast -- src/nimaid/$f; done
  nim c $flags --skipParentCfg -d:side=nimaid --path:$wt/src --path:$wt/dagre_nim/src -o:build/measure-nimaid-step-$step $before/measure.nim
  echo "measure: step $step,$files"
done
git -C $nd worktree remove -f ../nimaid-step
for round in 1 2 3; do
  for step in 1 2 3 4; do
    build/measure-nimaid-step-$step --time corpus/cases.json $before/nimaki.json $here/nimaid-0.6.2.json $here/time-step-$step-$round.json
  done
done
