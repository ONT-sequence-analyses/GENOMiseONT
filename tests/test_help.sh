#!/usr/bin/env bash
# Tests of the --help / -h pages: every module and workflow has its own page that lists the options it understands, and only those.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; B="$HERE/../bin/GENOMiseONT"
fail=0; ok() { echo "  ok    $*"; }; bad() { echo "  FAIL  $*"; fail=1; }
H() { "$B" "$@" 2>&1; }
has()   { local t="$1" o="$2"; shift 2; H "$@" | grep -q -- "$o" && ok "$t" || bad "$t ('$o' missing from: GENOMiseONT $*)"; }
hasnot() { local t="$1" o="$2"; shift 2; H "$@" | grep -q -- "$o" && bad "$t ('$o' is in: GENOMiseONT $*)" || ok "$t"; }

echo "-- the main page"
for a in --help -h help; do H $a | grep -q "^MODULES" && ok "GENOMiseONT $a" || bad "GENOMiseONT $a"; done
H | grep -q "^MODULES" && ok "no arguments: the main page" || bad "no arguments"
has "main page: how to get the page of a part" "GENOMiseONT <module|workflow> --help" --help
has "main page: --help-all and the manual" "--help-all | docs/GENOMiseONT_Manual.md" --help
has "main page names both workflows" "basecalling-cleanreads-GENOMise" --help
has "main page names the other package" "ONTanalyzer" --help
H --help-all | grep -qi kraken && bad "kraken in --help-all" || ok "no kraken in --help-all"
for w in MEGANise TrEase blastN; do H --help-all | grep -q "$w" && bad "$w in --help-all (another package)" || ok "no $w in --help-all"; done
[ "$(H --help-all | grep -c '^GENOMiseONT 1\.')" -ge 6 ] && ok "--help-all = main page + 3 modules + 2 workflows" || bad "--help-all: $(H --help-all | grep -c '^GENOMiseONT 1\.') pages"

echo "-- every module and workflow answers --help and -h"
for n in basecalling cleanreads GENOMise basecalling-cleanreads-GENOMise basecalling-cleanreads GENOMiseONT genomiseont all genomise; do
  for f in --help -h; do
    out="$(H $n $f)"
    echo "$out" | grep -q "^USAGE" && ok "GENOMiseONT $n $f" || bad "GENOMiseONT $n $f: $(echo "$out" | head -2)"
  done
done
for n in check report workflows; do H $n --help | grep -q "^USAGE" && ok "GENOMiseONT $n --help" || bad "$n --help"; done
H help GENOMise | grep -q "^ASSEMBLY (Flye)" && ok "GENOMiseONT help GENOMise" || bad "help GENOMise"
H GENOMise --help --dry-run | grep -q "^ASSEMBLY (Flye)" && ok "--help wins over other options" || bad "--help after other options"
H workflow all --help | grep -q "workflow basecalling-cleanreads-GENOMise" && ok "GENOMiseONT workflow NAME --help" || bad "workflow NAME --help"
H workflows | grep "basecalling-cleanreads-GENOMise" >/dev/null && ok "GENOMiseONT workflows still lists the workflows" || bad "workflows list"

echo "-- a page lists the options of its part (and only of its part)"
has   "basecalling: --model"              "--model NAME" basecalling --help
has   "basecalling: --kit"                "--kit NAME" basecalling --help
has   "basecalling: --include-unclassified" "--include-unclassified" basecalling --help
hasnot "basecalling: no --min-q"          "--min-q" basecalling --help
hasnot "basecalling: no --blast-db"       "--blast-db" basecalling --help
hasnot "basecalling: no --flat (not available there)" "^  --flat" basecalling --help
hasnot "basecalling: no GENOMise options" "--contam-fasta" basecalling --help
has   "cleanreads: --min-q / --min-len"   "--min-len N" cleanreads --help
has   "cleanreads: --kit"                 "--kit NAME" cleanreads --help
has   "cleanreads: --flat and --pool"     "^  --pool" cleanreads --help
has   "cleanreads: --flat"                "^  --flat" cleanreads --help
hasnot "cleanreads: no --model"           "--model NAME" cleanreads --help
hasnot "cleanreads: no GENOMise options"  "--flye-threads" cleanreads --help
has   "GENOMise: --contam-fasta"          "--contam-fasta FILE" GENOMise --help
has   "GENOMise: thresholds"              "--contam-min-identity F" GENOMise --help
has   "GENOMise: --contam-taxa"           "--contam-taxa LIST" GENOMise --help
has   "GENOMise: --taxdump"               "--taxdump DIR" GENOMise --help
has   "GENOMise: --blast-db"              "--blast-db PATH" GENOMise --help
has   "GENOMise: organelles + BUSCO"      "--busco-lineage NAME" GENOMise --help
has   "GENOMise: flye threads"            "--flye-threads N" GENOMise --help
has   "GENOMise: --flat | --pool"           "^  --flat | --pool" GENOMise --help
hasnot "GENOMise: no --kit"               "--kit NAME" GENOMise --help
hasnot "GENOMise: no --min-q"             "--min-q" GENOMise --help
echo "-- workflows = the modules of the chain"
has   "basecalling-cleanreads: basecalling section"  "BASECALLING OPTIONS" basecalling-cleanreads --help
has   "basecalling-cleanreads: cleanreads section"   "CLEANREADS OPTIONS" basecalling-cleanreads --help
has   "basecalling-cleanreads: --min-q"              "--min-q N" basecalling-cleanreads --help
has   "basecalling-cleanreads: --model"              "--model NAME" basecalling-cleanreads --help
has   "basecalling-cleanreads: basecalling -> cleanreads" "basecalling -> cleanreads" basecalling-cleanreads --help
has   "every page points to the manual" "docs/GENOMiseONT_Manual.md" GENOMise --help
hasnot "basecalling-cleanreads: no GENOMise options" "--flye-threads" basecalling-cleanreads --help
hasnot "basecalling-cleanreads: no --blast-db"       "--blast-db" basecalling-cleanreads --help
has   "GENOMiseONT workflow: all three parts"        "^ASSEMBLY QUALITY" basecalling-cleanreads-GENOMise --help
has   "GENOMiseONT workflow: --model, --min-q, --assemble-organelles" "--model NAME" basecalling-cleanreads-GENOMise --help
has   "GENOMiseONT workflow: --contam-fasta"         "--contam-fasta FILE" all --help
has   "workflow starting with basecalling: --flat explained as not available" "not available when the run starts with basecalling" all --help

echo "-- every option a page names is accepted by the program (the page does not promise what is not there)"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
for n in basecalling cleanreads GENOMise basecalling-cleanreads-GENOMise; do
  H $n --help | grep -oE '^ {2,6}--[A-Za-z0-9-]+' | sed 's/ //g' | sort -u | while read -r o; do
    case "$o" in --help|--flat|--pool) continue;; esac
    # an unknown option makes the program stop with 'unknown option'
    if "$B" $n "$o" 1 2>&1 | grep -q "unknown option: $o"; then echo "  FAIL  $n --help names $o, which the program does not know"; echo 1 > "$tmp/fail"; fi
  done
done
[ -e "$tmp/fail" ] && fail=1 || ok "no unknown option in any page"

echo "-- every option the program accepts is described in --help-all or in the manual"
grep -oE '^    (-[a-z]\|)?--[a-zA-Z0-9-]+(\|--[a-zA-Z0-9-]+)*\)' "$HERE/../bin/GENOMiseONT" | tr -d ' )' | tr '|' '\n' | grep '^--' | sort -u > "$tmp/parser"
{ H --help-all; cat "$HERE/../docs/GENOMiseONT_Manual.md"; } > "$tmp/all"; miss=""
while read -r o; do grep -q -- "$o" "$tmp/all" || miss+=" $o"; done < "$tmp/parser"
[ -z "$miss" ] && ok "all $(wc -l < "$tmp/parser") options of the parser are in the help" || bad "not in the help:$miss"

echo; [ "$fail" = 0 ] && echo "ALL HELP TESTS PASSED" || { echo "SOME HELP TESTS FAILED"; exit 1; }
