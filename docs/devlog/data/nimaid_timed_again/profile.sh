#!/bin/sh
# Where Nimaid 0.6.2 spends its instructions, letters as text, font loaded once: valgrind's
# callgrind on count.nim, one pass over the cases both draw. Writes profile.json: for each function
# the post names, its share of all instructions, itself only ("self") and with what it calls
# ("total"). Run from the root of nimaki after measure.sh; it takes a few minutes.
set -e
here=docs/devlog/data/nimaid_timed_again
before=docs/devlog/data/nimaki_and_nimaid
nd=build/nimaid
git -C $nd checkout -q 50157099106f8bce987ec88ab545b43cb6045769
nim c -d:release --hints:off --warnings:off --skipParentCfg --debugger:native --path:$nd/src -o:build/count-profile $here/count.nim
valgrind --tool=callgrind --callgrind-out-file=build/profile.cg build/count-profile \
  corpus/cases.json $before/nimaki.json $here/nimaid-0.6.2.json text > /dev/null 2>&1
callgrind_annotate --inclusive=no build/profile.cg > build/profile-self.txt 2>/dev/null
callgrind_annotate --inclusive=yes build/profile.cg > build/profile-total.txt 2>/dev/null
share() {  # share FILE PATTERN: the percentage on the first line that matches
  grep -m1 "$2" $1 | sed 's/.*(\s*\([0-9.]*\)%).*/\1/'
}
{
  echo "{"
  echo "  \"alloc\": $(share build/profile-self.txt 'system::rawAlloc('),"
  echo "  \"dealloc\": $(share build/profile-self.txt 'system::rawDealloc('),"
  echo "  \"copyString\": $(share build/profile-self.txt 'nimAsgnStrV2'),"
  echo "  \"substr\": $(share build/profile-self.txt 'system::substr(string, int, int)'),"
  echo "  \"hashString\": $(share build/profile-self.txt 'hashes::hash(string)'),"
  echo "  \"dagre\": $(share build/profile-total.txt 'dagre_adapter::runDagreLayout('),"
  echo "  \"svg\": $(share build/profile-total.txt 'svg::toSvgWithPictureLoader('),"
  echo "  \"theme\": $(share build/profile-total.txt 'scenes::themeFor(')"
  echo "}"
} > $here/profile.json
cat $here/profile.json
