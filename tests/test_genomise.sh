#!/usr/bin/env bash
# GENOMise (Kraken2 removal of Bacteria/Archaea, organelle assembly, organelle references, QC tools, BUSCO) with stand-in programs
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; LIB="$HERE/../lib"
B="$HERE/../bin/GENOMiseONT"
T="$(mktemp -d)"; EUPID=""; trap '[ -z "$EUPID" ] || kill "$EUPID" 2>/dev/null || true; rm -rf "$T"' EXIT
printf 'ENV_BIN=%s/mock_bin\nTHREADS=2\n' "$HERE" > "$T/test.conf"
export no_proxy=127.0.0.1 NO_PROXY=127.0.0.1
fail=0; ok() { echo "  ok    $*"; }; bad() { echo "  FAIL  $*"; fail=1; }
t() { local d="$1"; shift; if "$@" >"$T/last.log" 2>&1; then ok "$d"; else bad "$d"; sed 's/^/        /' "$T/last.log" | tail -15; fi; }
tf() { local d="$1"; shift; if "$@" >"$T/last.log" 2>&1; then bad "$d (should have failed)"; else ok "$d"; fi; }
has() { [ -s "$1" ] && ok "exists: ${1#"$T"/}" || bad "missing: ${1#"$T"/}"; }
hasnot() { [ ! -e "$1" ] && ok "absent: ${1#"$T"/}" || bad "should not exist: ${1#"$T"/}"; }
logq() { grep -q -- "$1" "$T/last.log" && ok "$2" || { bad "$2 (no '$1' in the output)"; tail -6 "$T/last.log" | sed 's/^/        /'; }; }
fileq() { grep -q -e "$1" "$2" && ok "$3" || { bad "$3 (no '$1' in ${2#"$T"/})"; tail -4 "$2" | sed 's/^/        /'; }; }
nofileq() { ! grep -q -- "$1" "$2" 2>/dev/null && ok "$3" || bad "$3 ('$1' found in ${2#"$T"/})"; }
col() { awk -F'\t' -v c="$2" 'NR==1{for(i=1;i<=NF;i++) if($i==c) k=i; next} {print $k}' "$1"; }   # col FILE NAME -> values
C="-c $T/test.conf"

# ---- input: 37 reads of 3 kb: 20 nuclear, 4 bacterial, 2 archaeal, 5 mitochondrial, 4 chloroplast, 2 nuclear copies of organelle DNA (numt)
python3 - "$T/g.fasta" "$T/mito.fa" "$T/chlo.fa" <<'PY'
import sys, random
r = random.Random(1); s = lambda n: "".join(r.choice("ACGT") for _ in range(n))
names = [f"plant{i}" for i in range(20)] + [f"bact{i}" for i in range(4)] + [f"arch{i}" for i in range(2)] + [f"mito{i}" for i in range(5)] + [f"chlo{i}" for i in range(4)] + ["numt1", "numt2"]
open(sys.argv[1], "w").write("".join(f">{n}\n{s(3000)}\n" for n in names))
open(sys.argv[2], "w").write(">mito|ref1 test mitochondrion\n" + "ACGT" * 1500 + "\n")
open(sys.argv[3], "w").write(">chlo|ref1 test chloroplast\n" + "ACGT" * 3000 + "\n")
PY
mkdir -p "$T/kdb/taxonomy"; echo "k2" > "$T/kdb/hash.k2d"
printf '1\t|\t1\t|\tno rank\t|\n131567\t|\t1\t|\tno rank\t|\n2\t|\t131567\t|\tsuperkingdom\t|\n2157\t|\t131567\t|\tsuperkingdom\t|\n562\t|\t2\t|\tspecies\t|\n2173\t|\t2157\t|\tspecies\t|\n9606\t|\t1\t|\tspecies\t|\n' > "$T/kdb/taxonomy/nodes.dmp"
export MOCK_FLYE_READS="$T/flye_reads.txt" MOCK_KRAKEN_ARGS="$T/kraken_args.txt" MOCK_BUSCO_ARGS="$T/busco_args.txt" MOCK_QUAST_ARGS="$T/quast_args.txt" MOCK_INSPECTOR_ARGS="$T/insp_args.txt" MOCK_MINIMAP2_ARGS="$T/mm2_args.txt" MOCK_FLYE_ARGS="$T/flye_args.txt"
S() { col "$1/GENOMise_summary.tsv" "$2" | head -1; }   # S OUTDIR COLUMN

echo "-- GENOMise: remove Bacteria / Archaea reads (Kraken2)"
tf "--exclude-bacteria without --kraken-db fails" "$B" GENOMise -i "$T/g.fasta" -o "$T/k0" $C --exclude-bacteria
logq "kraken-db" "  and says which option is missing"
mkdir -p "$T/kdb_empty/taxonomy"; tf "a database folder without hash.k2d is rejected" "$B" GENOMise -i "$T/g.fasta" -o "$T/k0b" $C --exclude-bacteria --kraken-db "$T/kdb_empty"
mkdir -p "$T/kdb_flat"; echo "k2" > "$T/kdb_flat/hash.k2d"; cp "$T/kdb/taxonomy/nodes.dmp" "$T/kdb_flat/nodes.dmp"
: > "$T/kraken_args.txt"; : > "$T/flye_reads.txt"
t "kraken2 database with nodes.dmp next to hash.k2d (newer prebuilt archives)" "$B" GENOMise -i "$T/g.fasta" -o "$T/k1f" $C --exclude-bacteria --kraken-db "$T/kdb_flat" --skip-busco
[ "$(S "$T/k1f" reads_removed_bacteria_archaea)" = 4 ] && ok "  bacterial reads removed with that database" || bad "flat kraken db: $(S "$T/k1f" reads_removed_bacteria_archaea)"
: > "$T/kraken_args.txt"; : > "$T/flye_reads.txt"
t "--exclude-bacteria"                       "$B" GENOMise -i "$T/g.fasta" -o "$T/k1" $C --exclude-bacteria --kraken-db "$T/kdb" --skip-busco
[ "$(S "$T/k1" reads_removed_bacteria_archaea)" = 4 ] && ok "  4 bacterial reads removed (archaeal reads stay)" || bad "bacteria removed: $(S "$T/k1" reads_removed_bacteria_archaea)"
[ "$(S "$T/k1" reads_used_for_assembly)" = 33 ] && ok "  33 reads assembled" || bad "reads used: $(S "$T/k1" reads_used_for_assembly)"
fileq "--db $T/kdb" "$T/kraken_args.txt" "  kraken2 called with the database"
has "$T/k1/g/kraken/removed_summary.tsv"; has "$T/k1/g/read_flow.tsv"
fileq "after removal of Bacteria" "$T/k1/g/read_flow.tsv" "  read_flow.tsv lists the step"
zcat "$T/k1/g/reads_used_for_assembly.fasta.gz" | grep -q '^>bact' && bad "bacterial read in the assembly input" || ok "  no bacterial read in the reads used for the assembly"
t "--exclude-archaea as well"                "$B" GENOMise -i "$T/g.fasta" -o "$T/k2" $C --exclude-bacteria --exclude-archaea --kraken-db "$T/kdb" --skip-busco
[ "$(S "$T/k2" reads_removed_bacteria_archaea)" = 6 ] && ok "  6 reads removed (4 bacteria + 2 archaea)" || bad "removed: $(S "$T/k2" reads_removed_bacteria_archaea)"
t "--exclude-archaea alone"                  "$B" GENOMise -i "$T/g.fasta" -o "$T/k3" $C --exclude-archaea --kraken-db "$T/kdb" --skip-busco
[ "$(S "$T/k3" reads_removed_bacteria_archaea)" = 2 ] && ok "  2 archaeal reads removed" || bad "removed: $(S "$T/k3" reads_removed_bacteria_archaea)"
hasnot "$T/k1/g/organelles"
MOCK_KRAKEN_FAIL=1 tf "a failing kraken2 fails the sample (not silently ignored)" "$B" GENOMise -i "$T/g.fasta" -o "$T/k4" $C --exclude-bacteria --kraken-db "$T/kdb" --skip-busco
grep -q "FAILED" "$T/k4/GENOMise_summary.tsv" && ok "  FAILED in the summary" || bad "summary: $(cat "$T/k4/GENOMise_summary.tsv" 2>/dev/null)"
t "dry run lists the kraken step and runs nothing" "$B" GENOMise -i "$T/g.fasta" -o "$T/k5" $C --exclude-bacteria --kraken-db "$T/kdb" --dry-run
logq "kraken2" "  dry run mentions kraken2"; hasnot "$T/k5/g"

echo "-- GENOMise: --assemble-organelles with reference files, reads of the organelles removed before the genome assembly"
: > "$T/flye_reads.txt"; : > "$T/flye_args.txt"
t "organelles + comparison with the references" "$B" GENOMise -i "$T/g.fasta" -o "$T/og1" $C --assemble-organelles --ref-mito "$T/mito.fa" --ref-chlo "$T/chlo.fa" --skip-busco --reference "$T/mito.fa"
P="$T/og1/g"
for f in organelle_summary.tsv mitochondrion.fasta chloroplast.fasta organelle_contigs.tsv comparison_mito.tsv comparison_chlo.tsv comparison_mito.png references_used.tsv; do has "$P/organelles/$f"; done
[ "$(S "$T/og1" mito_contigs)" = 1 ] && [ "$(S "$T/og1" chloroplast_contigs)" = 1 ] && ok "  1 mitochondrial + 1 chloroplast contig" || bad "organelle contigs: $(cat "$T/og1/GENOMise_summary.tsv")"
[ "$(S "$T/og1" reads_removed_organelle)" = 9 ] && [ "$(S "$T/og1" reads_used_for_assembly)" = 28 ] && ok "  9 organelle reads removed, 28 left" || bad "reads: $(cat "$T/og1/GENOMise_summary.tsv")"
grep -q "organelles/flye mito=5 chlo=4" "$T/flye_reads.txt" && grep -q "og1/g mito=0 chlo=0 other=28" "$T/flye_reads.txt" && ok "  Flye ran twice: organelle reads first, then the 28 remaining reads (the 2 numt reads stay)" || bad "flye reads: $(cat "$T/flye_reads.txt")"
zcat "$P/reads_used_for_assembly.fasta.gz" | grep -q '^>numt1' && ok "  partly matching (numt) reads stay in the genome data set" || bad "numt read lost"
zcat "$P/reads_used_for_assembly.fasta.gz" | grep -q '^>mito' && bad "mito read in genome assembly input" || ok "  no mitochondrial read in the genome assembly input"
[ "$(grep -c . "$P/organelles/excluded_read_ids.txt")" = 9 ] && ok "  excluded_read_ids.txt lists 9 reads" || bad "excluded ids"
fileq "organelle" "$P/read_flow.tsv" "  organelle step in the read flow"
fileq "-r $T/mito.fa" "$T/quast_args.txt" "  QUAST of the assembly used --reference"
grep -q "\-r $T/mito.fa" "$P/organelles/quast_mito.log" 2>/dev/null || true
has "$P/organelles/quast_mito/report.tsv"
# an organelle summary in the table
awk -F'\t' '$1=="mitochondrial contigs"{exit !($2==1)}' "$P/organelles/organelle_summary.tsv" && ok "  organelle_summary.tsv" || bad "organelle_summary"
t "rerun: finished sample not redone"        "$B" GENOMise -i "$T/g.fasta" -o "$T/og1" $C --assemble-organelles --ref-mito "$T/mito.fa" --ref-chlo "$T/chlo.fa" --skip-busco
logq "already" "  skipped"
# only a mitochondrial reference: only mito reads leave the data set
: > "$T/flye_reads.txt"
t "only --ref-mito"                          "$B" GENOMise -i "$T/g.fasta" -o "$T/og2" $C --assemble-organelles --ref-mito "$T/mito.fa" --skip-busco
[ "$(S "$T/og2" reads_removed_organelle)" = 5 ] && [ "$(S "$T/og2" mito_contigs)" = 1 ] && [ "$(S "$T/og2" chloroplast_contigs)" = 0 ] && ok "  5 mitochondrial reads removed, chloroplast reads stay" || bad "mito only: $(cat "$T/og2/GENOMise_summary.tsv")"
hasnot "$T/og2/g/organelles/comparison_chlo.tsv"
tf "--assemble-organelles without any reference or taxon" "$B" GENOMise -i "$T/g.fasta" -o "$T/og3" $C --assemble-organelles --skip-busco
logq "organelle-taxon" "  message names the options to use"
t "kraken + organelles together"             "$B" GENOMise -i "$T/g.fasta" -o "$T/og4" $C --exclude-bacteria --exclude-archaea --kraken-db "$T/kdb" --assemble-organelles --ref-mito "$T/mito.fa" --ref-chlo "$T/chlo.fa" --skip-busco
[ "$(S "$T/og4" reads_input)" = 37 ] && [ "$(S "$T/og4" reads_removed_bacteria_archaea)" = 6 ] && [ "$(S "$T/og4" reads_removed_organelle)" = 9 ] && [ "$(S "$T/og4" reads_used_for_assembly)" = 22 ] && ok "  37 -> -6 (Bacteria/Archaea) -> -9 (organelles) -> 22 reads assembled" || bad "funnel: $(cat "$T/og4/GENOMise_summary.tsv")"
[ "$(wc -l < "$T/og4/g/read_flow.tsv")" -ge 5 ] && ok "  read_flow.tsv has every step" || bad "read_flow: $(cat "$T/og4/g/read_flow.tsv")"
MOCK_MINIMAP2_FAIL="-x map-ont" t "failing minimap2 bait step: warning, the genome is still assembled from all reads" "$B" GENOMise -i "$T/g.fasta" -o "$T/og5" $C --assemble-organelles --ref-mito "$T/mito.fa" --skip-busco
logq "minimap2 (bait) failed" "  warning names the step"; [ "$(S "$T/og5" reads_removed_organelle)" = 0 ] && [ "$(S "$T/og5" reads_used_for_assembly)" = 37 ] && ok "  no read removed (37 assembled)" || bad "og5: $(cat "$T/og5/GENOMise_summary.tsv")"

echo "-- GENOMise: organelle references from NCBI (--organelle-taxon), with a local stand-in for E-utilities"
PORT=$((20000 + RANDOM % 20000)); python3 "$HERE/mock_bin/mock_eutils.py" "$PORT" >"$T/eutils.log" 2>&1 & EUPID=$!
for i in $(seq 50); do grep -q ready "$T/eutils.log" 2>/dev/null && break; sleep 0.2; done
export ORGANELLE_EUTILS_URL="http://127.0.0.1:$PORT/"
: > "$T/flye_reads.txt"
t "--organelle-taxon NAME"                   "$B" GENOMise -i "$T/g.fasta" -o "$T/ot1" $C --assemble-organelles --organelle-taxon "Mockus plantus" --skip-busco
R="$T/ot1/organelle_references"
has "$R/organelle_references.fasta"; has "$R/references_used.tsv"
[ "$(grep -c '^>' "$R/organelle_references.fasta")" = 3 ] && ok "  2 mitochondrial + 1 plastid reference" || bad "refs: $(grep '^>' "$R/organelle_references.fasta")"
fileq "NC_M1.1" "$R/references_used.tsv" "  accession list"; fileq "genus" "$R/references_used.tsv" "  plastid reference taken one rank up (genus), recorded in the table"
fileq "Mockus" "$T/ot1/logs/GENOMise.log" "  log names the taxon used"
[ "$(S "$T/ot1" reads_removed_organelle)" = 9 ] && ok "  organelle reads removed (9)" || bad "reads: $(cat "$T/ot1/GENOMise_summary.tsv")"
t "--organelle-taxon TaxID, --organelle-max-refs 1" "$B" GENOMise -i "$T/g.fasta" -o "$T/ot2" $C --assemble-organelles --organelle-taxon 111 --organelle-max-refs 1 --skip-busco
[ "$(grep -c '^>' "$T/ot2/organelle_references/organelle_references.fasta")" -le 2 ] && ok "  at most 1 reference per organelle type" || bad "max refs: $(grep '^>' "$T/ot2/organelle_references/organelle_references.fasta")"
t "taxon together with --ref-mito (both are used)" "$B" GENOMise -i "$T/g.fasta" -o "$T/ot3" $C --assemble-organelles --organelle-taxon "Mockus plantus" --ref-mito "$T/mito.fa" --skip-busco
fileq "user" "$T/ot3/g/organelles/references_used.tsv" "  the user's file is in the reference list"; fileq "NC_M1.1" "$T/ot3/g/organelles/references_used.tsv" "  and the NCBI ones"
has "$T/ot3/g/organelles/comparison_mito.tsv"; hasnot "$T/ot3/g/organelles/comparison_chlo.tsv"
t "--organelle-cache is used and reused"     "$B" GENOMise -i "$T/g.fasta" -o "$T/ot4" $C --assemble-organelles --organelle-taxon "Mockus plantus" --organelle-cache "$T/ocache" --skip-busco
has "$T/ocache/organelle_references.fasta"
kill "$EUPID" 2>/dev/null || true; EUPID=""; sleep 0.3
t "second run reads the cache (the server is gone)" "$B" GENOMise -i "$T/g.fasta" -o "$T/ot5" $C --assemble-organelles --organelle-taxon "Mockus plantus" --organelle-cache "$T/ocache" --skip-busco
logq "from the cache" "  says it used the cache"
unset ORGANELLE_EUTILS_URL

echo "-- GENOMise: assembly quality (QUAST, gfastats, Inspector, BUSCO)"
: > "$T/busco_args.txt"; : > "$T/quast_args.txt"; : > "$T/insp_args.txt"
t "default QC, BUSCO auto lineage"           "$B" GENOMise -i "$T/g.fasta" -o "$T/q1" $C
Q="$T/q1/g/qc"
for f in quast/report.tsv gfastats.txt inspector/summary_statistics busco qc_summary.tsv; do [ -e "$Q/$f" ] && ok "exists: ${Q#"$T"/}/$f" || bad "missing: $f"; done
fileq "--auto-lineage" "$T/busco_args.txt" "  BUSCO --auto-lineage when no lineage is given"
nofileq " -l " "$T/busco_args.txt" "  and no -l"
fileq "busco.complete" "$Q/qc_summary.tsv" "  qc_summary.tsv has BUSCO"; fileq "quast.N50" "$Q/qc_summary.tsv" "  and QUAST"; fileq "inspector" "$Q/qc_summary.tsv" "  and Inspector"; fileq "gfastats" "$Q/qc_summary.tsv" "  and gfastats"
: > "$T/busco_args.txt"
t "--busco-lineage and --busco-download-path" "$B" GENOMise -i "$T/g.fasta" -o "$T/q2" $C --busco-lineage fungi_odb10 --busco-download-path "$T/bdl"
fileq "-l fungi_odb10" "$T/busco_args.txt" "  BUSCO -l fungi_odb10"; fileq "--download_path $T/bdl" "$T/busco_args.txt" "  BUSCO download path"
nofileq "--auto-lineage" "$T/busco_args.txt" "  no --auto-lineage"
fileq "fungi_odb10" "$T/q2/g/qc/qc_summary.tsv" "  lineage reported"
: > "$T/busco_args.txt"; : > "$T/quast_args.txt"; : > "$T/insp_args.txt"
t "all QC tools switched off"                "$B" GENOMise -i "$T/g.fasta" -o "$T/q3" $C --skip-quast --skip-gfastats --skip-inspector --skip-busco
for f in quast gfastats.txt inspector busco; do hasnot "$T/q3/g/qc/$f"; done
[ ! -s "$T/busco_args.txt" ] && [ ! -s "$T/quast_args.txt" ] && [ ! -s "$T/insp_args.txt" ] && ok "  the tools were not called" || bad "QC tools called although skipped"
: > "$T/insp_args.txt"
t "--skip-inspector only"                    "$B" GENOMise -i "$T/g.fasta" -o "$T/q4" $C --skip-inspector --skip-busco
[ ! -s "$T/insp_args.txt" ] && has "$T/q4/g/qc/quast/report.tsv" || bad "skip-inspector"
t "a failing BUSCO (e.g. no internet) does not fail the assembly" env MOCK_BUSCO_FAIL=1 "$B" GENOMise -i "$T/g.fasta" -o "$T/q5" $C
has "$T/q5/g/assembly.fasta"; grep -q "ok" "$T/q5/GENOMise_summary.tsv" && ok "  status ok" || bad "status"
logq -i "busco" "  with a warning about BUSCO"
: > "$T/quast_args.txt"
t "--reference gives QUAST a reference"      "$B" GENOMise -i "$T/g.fasta" -o "$T/q6" $C --reference "$T/mito.fa" --skip-busco
fileq "-r $T/mito.fa" "$T/quast_args.txt" "  quast.py -r"

echo
[ "$fail" = 0 ] && echo "ALL GENOMise TESTS PASSED" || { echo "SOME GENOMise TESTS FAILED"; exit 1; }
