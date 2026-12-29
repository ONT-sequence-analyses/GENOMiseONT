#!/usr/bin/env bash
# help.sh - the --help / -h texts of GENOMiseONT (sourced by bin/GENOMiseONT)
#
#   GENOMiseONT --help                         the whole program: modules, workflows, options that every part understands
#   GENOMiseONT --help-all                     everything: the main page followed by the page of every module and workflow
#   GENOMiseONT <module> --help                basecalling | cleanreads | GENOMise
#   GENOMiseONT <workflow> --help              basecalling-cleanreads-GENOMise (alias: all, GENOMiseONT), basecalling-cleanreads
#   GENOMiseONT check|report|workflows --help
#
# A page lists ONLY what belongs to it: the options every part understands (-i -o -n -c -t ...), the options of the modules
# in that part (a workflow = the options of its modules, one section per module), and nothing else.

# ---- small helpers ------------------------------------------------------------------------------------------------
_first_of() { set -- $1; printf '%s' "$1"; }                                                                 # first word of a chain
_in_chain() { case " $1 " in *" $2 "*) return 0;; esac; return 1; }  # _in_chain "a b c" b
_sections() { printf '%s' "$1"; }                                                                           # the module sections of a chain

# ---- what a module does (one line each) ----------------------------------------------------------------------------
_about() {
  case "$1" in
    basecalling) echo "pod5 folder -> duplex BAM per barcode (or for the whole run) + duplex count table";;
    cleanreads)  echo "duplex BAM/FASTQ -> clean FASTQ + FASTA (simplex parents removed, trimmed, porechop, NanoFilt)";;
    GENOMise)    echo "FASTA/FASTQ -> contaminant removal (optional) -> organelles (optional) -> Flye assembly -> QUAST, gfastats, Inspector, BUSCO";;
  esac
}
_usage_args() {  # $1 = first module of the chain
  case "$1" in basecalling) echo "-i POD5_DIR -o OUTDIR --kit KIT [options]";; cleanreads) echo "-i INPUT -o OUTDIR --kit KIT [options]";; *) echo "-i READS -o OUTDIR [options]";; esac
}

# ---- general options -----------------------------------------------------------------------------------------------
_opt_input() {   # $1 = first module of the chain
  case "$1" in
    basecalling) echo "  -i, --input DIR       pod5 folder; every folder below it that holds .pod5 files is analysed on its own";;
    cleanreads)
      echo "  -i, --input PATH      a BAM/FASTQ file, or a folder of them (nested folders: each folder on its own)"
      echo "                        without -i: the output of the previous module in -o";;
    GENOMise)
      echo "  -i, --input PATH      a FASTA/FASTQ file, or a folder of them (assembled together; see --flye-per-file)"
      echo "                        without -i: the output of the previous module in -o";;
  esac
}
_opt_output() {  # $1 = chain
  local m dirs=""
  for m in $1; do
    case "$m" in basecalling) dirs+=" 01_basecalling,";; cleanreads) dirs+=" 02_cleanreads,";; GENOMise) dirs+=" 03_GENOMise,";; esac
  done
  if [ "$1" = GENOMise ]; then
    echo "  -o, --outdir DIR      output folder (default ./GENOMise_out; in a workflow: OUTDIR/03_GENOMise)"
  else
    echo "  -o, --outdir DIR      output folder (creates${dirs} logs)"
  fi
}
_opt_common() {  # $1 = chain
  _opt_input "$(_first_of "$1")"
  _opt_output "$1"
  cat <<'EOF2'
  -n, --name NAME       run name (default: name of the output folder)
  -c, --config FILE     config file
  -t, --threads N       threads (default: all cores)
EOF2
}
_opt_general() {
  cat <<'EOF2'
  --set KEY=VALUE       override a config setting for this run
  --no-report | --force | --dry-run
  -h, --help
EOF2
}
_opt_nested() {  # $1 = chain
  local first; first="$(_first_of "$1")"
  if [ "$first" = basecalling ]; then
    echo "  --include-fail-skip   also analyse *_fail / *_skip folders"
    if [ "$(echo "$1" | wc -w)" -gt 1 ]; then
      echo "  (--flat and --pool are not available when the run starts with basecalling; they work from cleanreads on)"
    fi
  else
    echo "  --include-fail-skip   also analyse *_fail / *_skip folders"
    if [ "$first" = cleanreads ]; then
      echo "  --flat                one run for a nested input: one sample per sub-folder, results together"
      echo "  --pool                merge the reads of the files into ONE sample (with --flat: of all folders)"
    else
      echo "  --flat | --pool       nested input: one run / merge all reads into one sample"
    fi
  fi
}

# ---- options of the modules ----------------------------------------------------------------------------------------
_opt_kit() {
  cat <<'EOF2'
  --kit NAME            sequencing kit, e.g. SQK-NBD114-24 (required)
  --multiplexed yes|no  override the kit lookup (unknown kits: GENOMiseONT asks)
EOF2
}
_opt_basecalling() {
  cat <<'EOF2'
  --model NAME          sup (default) | hac | fast | path to a model
  --keep-intermediate   keep simplex calls, demux BAMs and pod5 subsets
  --include-unclassified  also run duplex on unclassified reads
  More: --set DORADO_EXTRA= / DORADO_DUPLEX_EXTRA= / DORADO_DEMUX_EXTRA=   (extra dorado options)
EOF2
}
_opt_cleanreads() {
  cat <<'EOF2'
  --min-q N             minimum average read Q (default 20)
  --min-len N           minimum read length (default 1000)
  More: --set USE_PORECHOP=0 | MIN_GC= | MAX_GC=   (default 0.01 / 0.99)
EOF2
}
_opt_genomise_flye() {
  cat <<'EOF2'
ASSEMBLY (Flye)
  --flye-reads TYPE     nano-hq (default) | nano-raw | nano-corr
  --flye-iterations N   polishing iterations (default 3)
  --flye-threads N      Flye threads (default: -t, else 12)
  --flye-per-file       assemble every file of a folder on its own
  --meta                metagenome mode
  More: --set FLYE_EXTRA="--genome-size 100m --asm-coverage 40"
EOF2
}
_opt_genomise_contam() {
  cat <<'EOF2'
REMOVE CONTAMINANT READS BEFORE THE ASSEMBLY (use one or both; order: FASTA, taxa, organelles)
  --contam-fasta FILE       remove reads that map (minimap2) to this FASTA of contaminant genomes
    --contam-min-mapq N       minimum mapping quality (default 20)
    --contam-min-identity F   minimum identity (default 0.85; 0 = no filter)
    --contam-min-fraction F   fraction of the read the hits must cover (default 0.5)
    --keep-contam-reads       also save the removed reads
  --contam-taxa LIST        remove reads that BLAST + MEGAN assign to these taxa, e.g. "Bacteria,9606"
    --blast-db PATH           BLAST database (e.g. nt)
    --blast-threads N         blastn threads
    --taxdump DIR             NCBI taxonomy dump (offline)
EOF2
}
_opt_genomise_organelles() {
  cat <<'EOF2'
ORGANELLES FIRST
  --assemble-organelles    assemble mitochondria / plastids first, remove their reads, assemble the rest
  --organelle-taxon X      download RefSeq organelle references of taxon X (name or TaxID)
  --ref-mito FILE          own mitochondrial reference
  --ref-chlo FILE          own chloroplast reference
  --organelle-max-refs N   most references per type (default 20)
  --organelle-cache DIR    where references are kept
EOF2
}
_opt_genomise_qc() {
  cat <<'EOF2'
ASSEMBLY QUALITY
  --busco-lineage NAME     e.g. fungi_odb10 (default: BUSCO --auto-lineage)
  --busco-download-path DIR   where BUSCO keeps its datasets
  --reference FILE         reference for QUAST
  --skip-quast | --skip-gfastats | --skip-inspector | --skip-busco
EOF2
}

# ---- one page: title, alias line, chain (modules in order), the name to type -----------------------------------------
_page() {
  local title="$1" aka="$2" chain="$3" first secs s n=0
  first="$(_first_of "$chain")"; secs="$(_sections "$chain")"; for s in $secs; do n=$((n + 1)); done
  echo "GENOMiseONT $VERSION - $title"
  [ -z "$aka" ] || echo "$aka"
  echo
  echo "USAGE"
  echo "  GENOMiseONT ${4:-$title} $(_usage_args "$first")"
  echo
  if [ "$n" -gt 1 ]; then
    echo "$(echo "$secs" | sed 's/ / -> /g'): $(case "$secs" in *GENOMise*) echo "pod5 folder -> one assembly per barcode";; *) echo "pod5 folder -> duplex BAMs -> clean reads (stops before the assembly)";; esac)"
  else
    _about "$secs"
  fi
  echo
  echo "GENERAL OPTIONS"
  _opt_common "$chain"
  _opt_general | sed '$d'
  _opt_nested "$chain"
  echo "  -h, --help"
  echo
  for s in $secs; do
    case "$s" in
      basecalling) echo "BASECALLING OPTIONS"; _opt_kit; _opt_basecalling; echo;;
      cleanreads)
        echo "CLEANREADS OPTIONS"
        if ! _in_chain "$secs" basecalling; then _opt_kit; fi
        _opt_cleanreads; echo;;
      GENOMise)
        _opt_genomise_flye; echo; _opt_genomise_contam; echo; _opt_genomise_organelles; echo; _opt_genomise_qc; echo;;
    esac
  done
}

_examples() {  # $1 = topic
  echo "EXAMPLE"
  case "$1" in
    basecalling) echo "  GENOMiseONT basecalling -i pod5 -o results --kit SQK-NBD114-24 --model hac";;
    cleanreads)  echo "  GENOMiseONT cleanreads -i duplex_bams -o results --kit SQK-NBD114-24 --min-q 18";;
    GENOMise) cat <<'EOF2'
  GENOMiseONT GENOMise -i clean.fastq.gz -o asm --busco-lineage fungi_odb10
  GENOMiseONT GENOMise -i clean.fastq.gz -o asm --contam-fasta contaminants.fasta
  GENOMiseONT GENOMise -i clean.fastq.gz -o asm --contam-taxa "Bacteria" --blast-db /db/nt --taxdump /db/taxdump
EOF2
    ;;
    "$W_MAIN") echo "  GENOMiseONT basecalling-cleanreads-GENOMise -i pod5 -o results --kit SQK-NBD114-24 --busco-lineage fungi_odb10";;
    "$W_BC")   echo "  GENOMiseONT basecalling-cleanreads -i pod5 -o results --kit SQK-NBD114-24";;
  esac
  echo
  case "$1" in
    GENOMise) echo "Manual: docs/GENOMiseONT_Manual.md   (contaminant removal: tutorials 10 and 11)";;
    *)        echo "Manual: docs/GENOMiseONT_Manual.md";;
  esac
}

# ---- the main page -------------------------------------------------------------------------------------------------
help_main() {
  cat <<EOF2
GENOMiseONT $VERSION - nanopore pod5 -> duplex reads -> clean reads -> genome assembly

USAGE
  GENOMiseONT <module|workflow> -i INPUT -o OUTDIR [options]
  GENOMiseONT <module|workflow> --help        options of that part only

MODULES (each can be run alone)
  basecalling   pod5 folder -> duplex BAM per barcode
  cleanreads    duplex BAM/FASTQ -> clean FASTQ + FASTA
  GENOMise      reads -> contaminant removal -> organelles -> Flye assembly -> QC

WORKFLOWS (modules chained; -i = input of the first module)
  $W_MAIN   pod5 -> assemblies          (alias: all)
  $W_BC            pod5 -> clean reads

OTHER COMMANDS
  check [module|workflow]   verify tools, GPU, databases
  report -o OUTDIR          rebuild the HTML report of a finished run
  workflows | version
  MakeSyntax "sentence"     write the complete command line(s) from a sentence; asks for what is missing

GENERAL OPTIONS (every module and workflow)
  -i, --input PATH      input of the first module
  -o, --outdir DIR      output folder
  -n, --name NAME       run name (default: name of the output folder)
  -c, --config FILE     config file
  -t, --threads N       threads (default: all cores)
  --set KEY=VALUE       override a config setting for this run
  --no-report | --force | --dry-run
  -h, --help            this page, or the page of a module / workflow

EXAMPLE
  GENOMiseONT $W_MAIN -i pod5 -o results --kit SQK-NBD114-24

More: GENOMiseONT <part> --help | --help-all | docs/GENOMiseONT_Manual.md
Other analyses (BLAST + MEGAN, trees): ONTanalyzer, https://github.com/ONT-sequence-analyses
EOF2
}

help_check() {
  cat <<EOF
GENOMiseONT $VERSION - check

USAGE
  GENOMiseONT check [module|workflow] [options that name databases or optional features]

WHAT IT DOES
  Verifies the programs, the GPU (for dorado), the databases and the config for a module or workflow (default: everything) and
  prints one line per item. Nothing is run and nothing is written.

OPTIONS
  [module|workflow]     basecalling | cleanreads | GENOMise, or a workflow name
  -c, --config FILE     config file to check (default: ./GENOMiseONT.conf, ~/.config/GENOMiseONT/GENOMiseONT.conf, <bundle>/config/)
  --blast-db PATH       BLAST database to check (GENOMise --contam-taxa)
  --kit NAME            sequencing kit to check
  the options that switch on optional tools are understood as well, so that their programs are checked:
  --contam-fasta FILE, --contam-taxa LIST, --taxdump DIR, --assemble-organelles ... (see: GENOMiseONT GENOMise --help)
  -h, --help            this page

EXAMPLES
  GENOMiseONT check
  GENOMiseONT check GENOMise --contam-fasta contaminants.fasta
  GENOMiseONT check GENOMise --contam-taxa Bacteria --blast-db /db/nt
EOF
}

help_report() {
  cat <<EOF
GENOMiseONT $VERSION - report

USAGE
  GENOMiseONT report -o OUTDIR

WHAT IT DOES
  Rebuilds the HTML report(s) of a finished run from the files in OUTDIR (a report is written automatically at the end of every
  run; use this after you changed something by hand, or when a run was stopped).

OPTIONS
  -o, --outdir DIR      the output folder of the run
  -h, --help            this page

EXAMPLE
  GENOMiseONT report -o /data/results/run1
EOF
}

help_makesyntax() {
  python3 -I "$ONTANALYZER_HOME/lib/makesyntax.py" --prog "GENOMiseONT" --home "$ONTANALYZER_HOME" -- --help
}

help_workflows() {
  cat <<EOF
GENOMiseONT $VERSION - workflows

USAGE
  GENOMiseONT workflows            list the workflows
  GENOMiseONT <workflow> --help    the options of one workflow

WORKFLOWS
  $W_MAIN   (also: all, GENOMiseONT)
  $W_BC
EOF
}

# help_topic NAME  (canonical module / workflow name, or main|check|report|workflows)
help_topic() {
  case "$1" in
    basecalling|cleanreads|GENOMise) _page "$1" "" "$1" "$1"; _examples "$1";;
    "$W_MAIN") _page "workflow $W_MAIN" "(alias: all, GENOMiseONT)" "$(workflow_chain "$W_MAIN")" "$W_MAIN"; _examples "$W_MAIN";;
    "$W_BC")   _page "workflow $W_BC" "" "$(workflow_chain "$W_BC")" "$W_BC"; _examples "$W_BC";;
    check) help_check;;
    report) help_report;;
    workflows|workflow) help_workflows;;
    makesyntax) help_makesyntax;;
    *) help_main;;
  esac
}

help_all() {
  local t
  help_main
  for t in basecalling cleanreads GENOMise "$W_MAIN" "$W_BC" makesyntax; do
    printf '\n%s\n\n' "================================================================================================"
    help_topic "$t"
  done
}
