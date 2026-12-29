#!/usr/bin/env bash
# GENOMiseONT contains only its own modules and options: basecalling, cleanreads and GENOMise. Checks the command names, the options that belong
# to the other pipelines of the ONTanalyzer family (they must be refused), the aliases and the package files. Mock tools only.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; ROOT="$HERE/.."; B="$ROOT/bin/GENOMiseONT"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
fail=0; ok() { echo "  ok    $*"; }; bad() { echo "  FAIL  $*"; fail=1; }
printf 'ENV_BIN=%s/mock_bin\nBLAST_DB=%s/nt\nTHREADS=2\n' "$HERE" "$T" > "$T/test.conf"; C="-c $T/test.conf"
python3 "$HERE/mock_bin/mocktool.py" mkpod5 "$T/pod5" >/dev/null 2>&1

echo "-- identity"
[ "$("$B" version)" = "GENOMiseONT $(cat "$ROOT/VERSION")" ] && ok "version: $("$B" version)" || bad "version string: $("$B" version)"
[ "$(cat "$ROOT/VERSION")" = 1.0.3 ] && ok "VERSION 1.0.3" || bad "VERSION"
"$B" --help > "$T/help.txt" 2>&1 && ok "--help works" || bad "--help"
head -1 "$T/help.txt" | grep -q "^GENOMiseONT 1.0.3" && ok "  title line names the package" || bad "help title"
[ "$("$B" workflows | wc -l)" = 2 ] && ok "two workflows listed" || bad "workflows"
"$B" workflows | grep "^basecalling-cleanreads-GENOMise" >/dev/null && ok "  ...including basecalling-cleanreads-GENOMise" || bad "workflow name"
grep -q "ONT-sequence-analyses" "$T/help.txt" && ok "help points to the other packages" || bad "no package link in the help"
for w in "TrEase" "MEGANise" "--blast-only" "--assign"; do
  grep -q -- "$w" "$T/help.txt" && { [ "$w" = "TrEase" ] || [ "$w" = "MEGANise" ]; } && continue
  grep -q -- "$w" "$T/help.txt" && bad "help mentions $w" || ok "help does not mention $w"
done

echo "-- commands of the other pipelines are unknown"
for c in MEGANise TrEase blast meganise basecalling-cleanreads-MEGANise basecalling-cleanreads-TrEase cleanreads-MEGANise flye blastNxml blastNphy MEGANiseONT ONTanalyzer GENOMiseONT_old ONTrEase; do
  if "$B" "$c" -i "$T/pod5" -o "$T/x" $C --kit SQK-NBD114-24 --dry-run >"$T/last.log" 2>&1; then bad "'$c' should be refused"; else grep -q "unknown command" "$T/last.log" && ok "'$c' -> unknown command" || bad "'$c': $(head -2 "$T/last.log")"; fi
done

echo "-- options of the other pipelines are unknown"
if "$B" GENOMise -i "$T/pod5" -o "$T/x" $C --kraken-db x --dry-run >"$T/last.log" 2>&1; then bad "--kraken-db x should be refused (Kraken2 removed)"; else grep -q "unknown option" "$T/last.log" && ok "--kraken-db -> unknown option (Kraken2 is gone)" || bad "--kraken-db: $(head -2 "$T/last.log")"; fi
if "$B" GENOMise -i "$T/pod5" -o "$T/x" $C --exclude-bacteria --dry-run >"$T/last.log" 2>&1; then bad "--exclude-bacteria should be refused"; else grep -q "unknown option" "$T/last.log" && ok "--exclude-bacteria -> unknown option" || bad "--exclude-bacteria: $(head -2 "$T/last.log")"; fi
if "$B" GENOMise -i "$T/pod5" -o "$T/x" $C --tree fastme --dry-run >"$T/last.log" 2>&1; then bad "--tree fastme should be refused"; else grep -q "unknown option" "$T/last.log" && ok "--tree -> unknown option" || bad "--tree fastme: $(head -2 "$T/last.log")"; fi
if "$B" GENOMise -i "$T/pod5" -o "$T/x" $C --random-percent 10 --dry-run >"$T/last.log" 2>&1; then bad "--random-percent 10 should be refused"; else grep -q "unknown option" "$T/last.log" && ok "--random-percent -> unknown option" || bad "--random-percent 10: $(head -2 "$T/last.log")"; fi
if "$B" GENOMise -i "$T/pod5" -o "$T/x" $C --mrbayes-ngen 100 --dry-run >"$T/last.log" 2>&1; then bad "--mrbayes-ngen 100 should be refused"; else grep -q "unknown option" "$T/last.log" && ok "--mrbayes-ngen -> unknown option" || bad "--mrbayes-ngen 100: $(head -2 "$T/last.log")"; fi

echo "-- aliases and the package's own options"
for a in basecalling-cleanreads-GENOMise all basecalling-cleanreads-genomise; do
  "$B" "$a" -i "$T/pod5" -o "$T/d_$a" $C --kit SQK-NBD114-24 --meta --flye-iterations 2 --busco-lineage fungi_odb10 --dry-run >"$T/last.log" 2>&1 && ok "'$a' accepted (dry run)" || { bad "'$a': $(tail -3 "$T/last.log")"; }
  [ ! -e "$T/d_$a/01_basecalling" ] && ok "  a dry run writes nothing" || bad "dry run wrote output"
done
"$B" genomiseont -i "$T/pod5" -o "$T/d_name" $C --kit SQK-NBD114-24 --meta --flye-iterations 2 --busco-lineage fungi_odb10 --dry-run >"$T/last.log" 2>&1 && ok "the package name is an alias of the workflow" || bad "package-name alias: $(tail -2 "$T/last.log")"
"$B" basecalling-cleanreads -i "$T/pod5" -o "$T/d_bc" $C --kit SQK-NBD114-24 --dry-run >"$T/last.log" 2>&1 && ok "basecalling-cleanreads accepted" || bad "basecalling-cleanreads"
grep -q "03_GENOMise" "$T/last.log" && bad "basecalling-cleanreads would run GENOMise" || ok "  and does not include GENOMise"
"$B" check GENOMise $C > "$T/last.log" 2>&1; grep -q "^GENOMise" "$T/last.log" && ok "check GENOMise lists the module" || bad "check GENOMise"
if "$B" check TrEase $C >"$T/last.log" 2>&1; then bad "check TrEase should be refused"; else ok "check TrEase refused"; fi

echo "-- files of the package"
for f in README.md VERSION install.sh uninstall.sh environment.yml config/GENOMiseONT.conf.example bin/GENOMiseONT lib/common.sh lib/GENOMise.sh lib/report.py lib/stats.py lib/basecalling.sh lib/cleanreads.sh lib/blast.sh lib/MEGANise.sh lib/megan_batch.py lib/subset_reads.py; do   # blast.sh, MEGANise.sh, megan_batch.py: GENOMise --contam-taxa
  [ -e "$ROOT/$f" ] && ok "exists: $f" || bad "missing: $f"
done
for f in lib/TrEase.sh lib/phy_tools.py lib/tree_tools.py lib/draw_tree.py; do
  [ ! -e "$ROOT/$f" ] && ok "not included: $f" || bad "should not be in this package: $f"
done
{ grep -rIn "ONTanalyzer" "$ROOT/bin" "$ROOT/lib" "$ROOT/config" "$ROOT/install.sh" "$ROOT/uninstall.sh" "$ROOT/environment.yml" | grep -v "multi-purpose package ONTanalyzer" | grep -v "Other analyses (BLAST + MEGAN, trees): ONTanalyzer" | grep -v family-note | grep -q . ; } && bad "leftover ONTanalyzer: $(grep -rIn ONTanalyzer "$ROOT/bin" "$ROOT/lib" "$ROOT/config" "$ROOT/install.sh" "$ROOT/uninstall.sh" "$ROOT/environment.yml" | grep -v 'multi-purpose package ONTanalyzer' | head -3)" || ok "no leftover 'ONTanalyzer' in code and config (the help only names it as the multi-purpose package)"
for l in ONTanalyzer MEGANiseONT GENOMiseONT ONTrEase ONT2cleanDuplex; do
  grep -q "https://github.com/ONT-sequence-analyses/$l" "$ROOT/README.md" && ok "README links $l" || bad "README lacks the link to $l"
done
grep -q "several kinds of analyses of nanopore data" "$ROOT/README.md" && ok "README: 'several kinds of analyses of nanopore data'" || bad "README wording"
! grep -q "all kinds of analyses" "$ROOT/README.md" && ok "README does not say 'all kinds of analyses'" || bad "README says 'all kinds'"
{ [ -z "$(ls "$ROOT/tools" 2>/dev/null)" ] && [ ! -e "$ROOT/config/GENOMiseONT.conf" ]; } && ok "no tools/ and no personal config in the package" || bad "tools or personal config present"

echo; [ "$fail" = 0 ] && echo "ALL PACKAGE TESTS PASSED" || { echo "SOME PACKAGE TESTS FAILED"; exit 1; }
