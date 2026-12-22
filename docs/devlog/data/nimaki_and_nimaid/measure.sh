#!/bin/sh
# Writes the data of the post *nimaki and Nimaid*. Run from the root of nimaki, after
# `sh tools/setup.sh`. It clones Nimaid (MIT, Copyright (c) Ghazali) at the commit below into
# build/nimaid, builds its command line tool, and builds measure.nim once with each renderer.
# Then: which corpus cases each draws (nimaki.json, nimaid.json), how long each takes on the cases
# both draw (time-nimaki.json, time-nimaid.json), the lines of Nimaid's Nim code (nimaid-lines.txt), and two of Nimaid's examples drawn by Nimaid's
# own tool (*.mmd, *-nimaid.svg), which the post shows next to nimaki's drawing.
set -e
here=docs/devlog/data/nimaki_and_nimaid
commit=bd5d7cbccae487b2bda3aed7a9095ba609718654   # Nimaid 0.6.1, 3 December 2026
nd=build/nimaid
[ -d $nd ] || git clone -q https://github.com/ghazalialshafi/nimaid $nd
git -C $nd checkout -q $commit
(cd $nd && nim c -d:release --hints:off --warnings:off -o:bin/nimaid src/nimaid_cli.nim)
nim c -d:release --hints:off --warnings:off -d:side=nimaki -o:build/measure-nimaki $here/measure.nim
nim c -d:release --hints:off --warnings:off -d:side=nimaid --path:$nd/src -o:build/measure-nimaid $here/measure.nim
build/measure-nimaki --status corpus/cases.json $here/nimaki.json
build/measure-nimaid --status corpus/cases.json $here/nimaid.json
build/measure-nimaki --time corpus/cases.json $here/nimaki.json $here/nimaid.json $here/time-nimaki.json
build/measure-nimaid --time corpus/cases.json $here/nimaki.json $here/nimaid.json $here/time-nimaid.json
find $nd/src $nd/capi -name "*.nim" | xargs cat | wc -l > $here/nimaid-lines.txt
for name in complex kanban; do
  cp $nd/examples/$name.mmd $here/$name.mmd
  $nd/bin/nimaid $nd/examples/$name.mmd $here/$name-nimaid.svg > /dev/null
done
echo "measure: $(grep -c '"ok":true' $here/nimaki.json) cases drawn by nimaki, $(grep -c '"ok":true' $here/nimaid.json) by Nimaid"
