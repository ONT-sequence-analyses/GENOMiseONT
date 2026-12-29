# GENOMiseONT

Nanopore **pod5 → duplex reads → clean reads → genome assembly**, with assembly quality reports — three modules (`basecalling`, `cleanreads`, `GENOMise`). Each module runs on its own, or all three are chained in one command. Nested input folders are analysed folder by folder; a read-statistics table and an HTML report are written for every run.

Repository: <https://github.com/ONT-sequence-analyses/GENOMiseONT> · **Version 1.0.3** — GENOMise can remove contaminant reads by a contaminant FASTA (minimap2) or by taxa (BLAST + MEGAN), see "GENOMise"

```bash
git clone https://github.com/ONT-sequence-analyses/GENOMiseONT.git && cd GENOMiseONT
./install.sh --install-miniforge --link-bin ~/.local/bin          # installs every program listed below
GENOMiseONT basecalling-cleanreads-GENOMise -i /path/to/pod5 -o /path/to/results --kit SQK-NBD114-24 --busco-lineage fungi_odb10
./uninstall.sh                                                    # removes it all again
```

## Help
```bash
GENOMiseONT --help                              # the whole program: modules, workflows, options every part understands
GENOMiseONT basecalling --help                  # one module: only the options of basecalling (+ the general ones)
GENOMiseONT cleanreads --help                   # modules: basecalling | cleanreads | GENOMise
GENOMiseONT GENOMise --help                     # all options of the assembly part, incl. contaminant removal
GENOMiseONT basecalling-cleanreads --help       # a workflow: one section per module of the chain
GENOMiseONT --help-all                          # every page, one after the other
```
`-h` works in place of `--help`; the aliases `--pod5`, `--bam`, `--fastq`, `--fasta` (for `-i`) and `--kit-name` (for `--kit`) are accepted but no longer listed on the pages; `GENOMiseONT check --help`, `report --help` and `workflows --help` describe the other commands.

**Manual with tutorials:** [`docs/GENOMiseONT_Manual.md`](docs/GENOMiseONT_Manual.md) — step-by-step tutorials for every analysis (whole pipeline, nested folders, assembly from existing reads, contaminant removal by FASTA or by taxon, organelles first, quality control, config and resume), a reference of all settings, and the complete text of every help page.

## Which package do you need? GENOMiseONT and its sister packages

**GENOMiseONT is a stand-alone package for one analysis: genome assembly (Flye) with optional removal of contaminant reads (your contaminant FASTA, or taxa via BLAST + MEGAN), organelle assembly first, and QUAST / gfastats / Inspector / BUSCO.** It is the same pipeline as the ONTanalyzer workflow `basecalling-cleanreads-GENOMise` — same code, same options, same results — but it installs only the programs this analysis needs.

**ONTanalyzer is the multi-purpose package.** It deals with several kinds of analyses of nanopore data: taxonomic classification of reads (BLAST → MEGAN), phylogenetic placement of individual reads, and assembly of the dataset, always with basecalling and cleaning of the reads at the base. If you need more than one of these, use ONTanalyzer; if you are interested in one specific analysis only, use the matching package. All packages are separate repositories in <https://github.com/ONT-sequence-analyses>:

| package | = ONTanalyzer workflow | what it does | repository |
|---|---|---|---|
| **ONTanalyzer** | all of them | several kinds of analyses of nanopore data in one install (BLAST → MEGAN, assemblies, trees) | <https://github.com/ONT-sequence-analyses/ONTanalyzer> |
| **MEGANiseONT** | `basecalling-cleanreads-MEGANise` | pod5 → clean reads → BLAST → MEGAN (`.rma6`, reads per taxon) | <https://github.com/ONT-sequence-analyses/MEGANiseONT> |
| **GENOMiseONT** (this package) | `basecalling-cleanreads-GENOMise` | pod5 → clean reads → genome assembly + QUAST / gfastats / Inspector / BUSCO | <https://github.com/ONT-sequence-analyses/GENOMiseONT> |
| **ONTrEase** | `basecalling-cleanreads-TrEase` | pod5 → clean reads → best BLAST hit per read → alignment → trees (placement of individual reads) | <https://github.com/ONT-sequence-analyses/ONTrEase> |
| **ONT2cleanDuplex** | `basecalling-cleanreads` | pod5 → duplex reads → clean reads | <https://github.com/ONT-sequence-analyses/ONT2cleanDuplex> |

## Software needed (all of it is installed by `./install.sh`, or you point to your own copy)
| program | needed by | `install.sh` installs it from | use your own copy |
|---|---|---|---|
| **Dorado** (2.1.1) — `dorado` | basecalling, cleanreads | ONT download site → `tools/dorado-…/` | `--dorado-path FILE` · `DORADO_BIN` |
| **pod5** — `pod5` | basecalling (barcoded kits) | pip → conda env | `--pod5-path FILE` · `POD5_BIN` |
| **samtools** ≥ 1.17 | basecalling, cleanreads | conda; else built from source (`tools/samtools-…/`) | `--samtools-path FILE` · `SAMTOOLS_BIN` |
| **Porechop** 0.2.4 — `porechop` | cleanreads | GitHub source, built → `tools/Porechop-…/` | `--porechop-path FILE` · `PORECHOP_BIN` |
| **NanoFilt** | cleanreads | conda; else pip | `--nanofilt-path FILE` · `NANOFILT_BIN` |
| **BLAST+** (2.16.0) — `blastn`, `blastdbcmd` | GENOMise (`--contam-taxa`) | conda; else NCBI binaries (`tools/ncbi-blast-…/`) | `--blast-path FILE|DIR` · `BLASTN_BIN`, `BLASTDBCMD_BIN` |
| **MEGAN** Community Edition (6.25.10) — `tools/blast2rma`, `tools/rma2info` | GENOMise (`--contam-taxa`) | the official MEGAN installer, run unattended → `tools/megan/` | `--megan-dir DIR` · `MEGAN_DIR` |
| **Flye** ≥ 2.9 | GENOMise | conda; else GitHub source, built (`tools/Flye-…/`) | `--flye-path FILE` · `FLYE_BIN` |
| **minimap2** | GENOMise (`--assemble-organelles`, `--contam-fasta`) | conda; else release binary (`tools/minimap2-…/`) | `--minimap2-path FILE` · `MINIMAP2_BIN` |
| **seqkit** | GENOMise (`--contam-fasta`) | conda | `--seqkit-path FILE` · `SEQKIT_BIN` |
| **QUAST** — `quast.py` | GENOMise | conda; else pip | `--quast-path FILE` · `QUAST_BIN` |
| **gfastats** | GENOMise | conda | `--gfastats-path FILE` · `GFASTATS_BIN` |
| **Inspector** — `inspector.py` | GENOMise (on by default, `--skip-inspector`) | conda (bioconda) | `--inspector-path FILE` · `INSPECTOR_BIN` |
| **BUSCO** | GENOMise (`--skip-busco`) | conda, **in its own environment** `tools/env_busco` (its lineage datasets are downloaded by BUSCO at first use) | `--busco-path FILE` · `BUSCO_BIN` (env: `BUSCO_ENV_BIN`) |
| **Python** ≥ 3.8 + **matplotlib** | reports, tree pictures, helper scripts | conda env (`tools/env`) | any `python3` with matplotlib in PATH |
| **perl** with threads | cleanreads (read selection) | not installed — comes with Linux | — |
| **NVIDIA GPU + driver** | basecalling | not installable by a user | — |

For every program the rule is the same: a path you give (`--<tool>-path`, or `<TOOL>_BIN=` in the config) is used and nothing is installed for it; otherwise `install.sh` installs it and writes the path it used into `config/GENOMiseONT.conf`. A path in the config always beats the same program found in `PATH`. `GENOMiseONT check` lists what is found and where. NCBI RefSeq organelle genomes (`--organelle-taxon`) are fetched from NCBI Entrez at run time (internet needed for that step only).

**BLAST+ and MEGAN are only used by `GENOMise --contam-taxa`** (`--contam-fasta` needs only minimap2 and seqkit). If you never use `--contam-taxa`, leave them out: `./install.sh --skip-tool blast --skip-megan`. The BLAST **database** is not installed unless you ask for it: `--with-nt DIR` downloads NCBI nt (very large, > 300 GB), otherwise give your own with `--blast-db` / `BLAST_DB`.

## Modules

| module | input → output | what it does |
|---|---|---|
| `basecalling` | pod5 folder (nested folders ok) → `01_basecalling/duplex/*.duplex.bam`, `counts/duplex_counts.tsv` | **Multiplexing kit:** `dorado basecaller --kit-name` → `dorado demux --no-classify` → per barcode: read IDs → `pod5 subset` → `dorado duplex`. **Other kits:** `dorado duplex` on the whole run. Then a table of how many duplex reads were made. Simplex calls, demux BAMs and pod5 subsets are deleted at the end (`--keep-intermediate` keeps them). |
| `cleanreads` | duplex BAM/FASTQ → `02_cleanreads/` | remove simplex reads that contributed to duplex reads (`dx:i:-1`) → trim adapters/barcodes (multiplexed: `dorado demux --kit-name` again per barcode; otherwise `dorado trim --sequencing-kit --no-trim-primers`; primers are never trimmed) → porechop → min. average Q (`--min-q`, 20) → min. length (`--min-len`, 1000) → GC → rename reads → FASTQ + FASTA + a table of reads, bases, mean length, N50 and mean/median Q left after each step |
| `GENOMise` | FASTA/FASTQ → `<sample>/assembly.fasta` | optional removal of **contaminant reads** (`--contam-fasta`, `--contam-taxa`) → optional **organelle assembly first** → **Flye** with 3 polishing iterations → **QUAST, gfastats, Inspector, BUSCO** (see below) |

## Workflows

| workflow | starts from | |
|---|---|---|
| `basecalling-cleanreads-GENOMise` (also `all`, or the package name `genomiseont`) | pod5 folder — one assembly per barcode | the whole pipeline |
| `basecalling-cleanreads` | pod5 folder — stops after the clean reads | = **ONT2cleanDuplex** |

Other chains: run the modules one after the other with the same `-o` (a module without `-i` reads the previous module's output). `GENOMiseONT <workflow> -i INPUT -o OUTDIR ...` — `-i` is the input of the **first** module. `GENOMiseONT workflows` lists them; `GENOMiseONT check [module|workflow]` verifies the tools.

## Nested input folders (`--flat`, `--pool`)
A **unit** is any folder, at any depth, that directly holds the input files of the first module (`.pod5`; BAM/FASTQ; FASTA/FASTQ).

* **Every unit is analysed on its own** and its results go to `OUTDIR/<path below -i>/` — so `-i project` with `project/run1/pod5` and `project/run2/sub/pod5` gives `OUTDIR/run1/…` and `OUTDIR/run2/sub/…`. Every result folder holds `input_path.txt` (where the data came from); `OUTDIR/unit_map.tsv` lists result folder, input folder, number of input files, run name and status; `combined_read_statistics.tsv` and `combined_report.html` cover all units. A `barcodeNN` folder is one sample.
* Folders called `*_fail`, `*_skip`, hidden folders (and `unclassified*` for reads) are skipped; `--include-fail-skip` includes `*_fail` / `*_skip`.
* A failing unit does **not** stop the others; the exit status is 1 if any unit failed, and the same command resumes where it stopped. A single folder (even deep below `-i`) gives flat output in `OUTDIR` as usual. The folders GENOMiseONT itself made in an earlier run (`01_basecalling/duplex`, `02_cleanreads/fastq`, …) are not repeated in the new paths, so the output of an earlier run can be used as `-i`.
* `-n NAME` is the run name; with nested folders each unit is called `NAME_<path with _>`.
* **`--flat`** (from `cleanreads` on; **not** for `basecalling`) = no splitting: ONE run, the old behaviour — a folder with sub-folders = one sample per sub-folder (GENOMise: one assembly per sub-folder), all results together in `OUTDIR`.
* **`--pool`** merges the reads into ONE sample; **`--flat --pool`** merges the reads of all folders into one sample (one assembly, one tree analysis, …).

## Read statistics (error-probability quality)
The quality of a read is the **error-probability based** one: `Q = −10·log10( mean( 10^(−q/10) ) )` over the bases of the read; an arithmetic mean of Phred values is never used (a read with Q10 and Q20 bases is Q 12.6, not 15). The mean Q of a set of reads is calculated the same way over the reads (so poor reads weigh in, as they should). `cleanreads` filters with NanoFilt, whose `-q` check is also error-probability based — `GENOMiseONT check cleanreads` verifies this on your installed NanoFilt with a two-read test.

For every unit a **read-statistics funnel** is written (`read_statistics.tsv`): reads, bases, mean read length, N50, mean and median read Q after every step of every module that ran (all reads of the barcode → duplex reads → cleanreads steps → reads sent to BLAST → reads with a BLAST hit → reads assigned to a taxon; GENOMise: input → after removal of contaminant reads (FASTA, taxa) → after organelle removal → reads used for the assembly). Nested runs add `combined_read_statistics.tsv`.

## Report
At the end of every run (and with `GENOMiseONT report -o OUTDIR` for a finished one; `--no-report` switches it off) a **detailed report** is written: `GENOMiseONT_report.html` (one self-contained file with the plots embedded) plus `report_tables/*.tsv` and `report_plots/*.png`. Sections depend on the modules that ran:

* run summary: command line, version, input/output paths, the **settings that differ from the defaults**, date, host, threads
* read statistics (the funnel above, with plots)
* basecalling: reads, duplex/simplex counts per barcode
* cleanreads: reads and bases after each step, histograms of read length and quality
* GENOMise: reads removed per step, assembly statistics (contigs, length, N50, circular), organelle assemblies and their comparison with your references, QUAST / gfastats / Inspector / BUSCO values
* **software used for which part of the analysis, with versions** (`logs/software_versions.tsv`)
* paths of all result files

Nested runs get one report per unit plus `combined_report.html` with links.

## GENOMise
`GENOMiseONT GENOMise -i reads.fastq -o OUT [options]` (input: one FASTA/FASTQ file, or a folder; see "Nested input folders"). Per sample, in `OUT/<sample>/` (inside a workflow in `OUTDIR/03_GENOMise/<sample>/`):

| file | content |
|---|---|
| `assembly.fasta`, `assembly_info.txt`, `flye.log` | the Flye assembly (3 polishing iterations; `--meta` for metagenomes, off by default; read type `nano-hq`, `--flye-reads nano-raw` for older data; threads `--flye-threads`, else `-t`, else 12) |
| `reads_used_for_assembly.<ext>.gz`, `read_flow.tsv` | the reads that really went into Flye, and how many reads/bases/N50/Q were left after each removal step |
| `contamination/` | with `--contam-fasta` (`hits.paf`, `contaminant_read_ids.txt`, `contaminant_summary.tsv`) and `--contam-taxa` (`taxa/`: BLAST XML, MEGAN `.rma6`, `read_to_taxon.tsv`, `contaminant_read_ids.txt`, `contaminant_taxa.tsv`) |
| `organelles/` | with `--assemble-organelles` |
| `qc/` | QUAST, gfastats, Inspector, BUSCO and `qc_summary.tsv` |
| `OUT/GENOMise_summary.tsv` | per sample: status, reads in / removed (contaminant FASTA, contaminant taxa, organelles) / used, contigs, total length, largest contig, N50, circular contigs, mitochondrial and chloroplast contigs |

* **Removing contaminant reads** (two ways, they can be combined; both run before everything else, in this order: contaminant FASTA, contaminant taxa, organelles). Every step is a row in `read_flow.tsv` and a column in `GENOMise_summary.tsv`.

  **(1) You give the contaminant genomes: `--contam-fasta contaminants.fasta`** (minimap2 + seqkit). Per run the FASTA is indexed once (`minimap2 -x map-ont -d contaminants.mmi`), then every sample is mapped (`minimap2 -x map-ont -t N --secondary=no -c contaminants.mmi reads > hits.paf`). A read is removed when its hits with **mapping quality ≥ 20** and **identity ≥ 0.85** (matches / alignment length) cover **≥ 50 % of the read** (hits on different contaminant sequences add up, overlaps are not merged); `seqkit grep -v -f contaminant_read_ids.txt` then writes the other reads. Thresholds: `--contam-min-mapq N`, `--contam-min-identity F` (0 = no identity filter, then minimap2 runs without `-c`, which is faster), `--contam-min-fraction F`; `--keep-contam-reads` also saves the removed reads. Identity needs base-level alignment, so `-c` is added (without it PAF columns 10/11 are only anchor counts). Needs minimap2 and seqkit.

  **(2) You give contaminant taxa: `--contam-taxa "Bacteria,Homo sapiens,9606"`** (BLAST + MEGAN). All reads of the sample are searched with blastn against `--blast-db` (`BLAST_EVALUE`, `BLAST_MAX_TARGET_SEQS`, `BLAST_THREADS`, `BLAST_EXTRA` apply; **every** read is searched), imported into MEGAN (`blast2rma`, long-read LCA), the read → taxon assignment is exported (`rma2info -r2c Taxonomy`), and reads **assigned to one of your taxa or to anything below it** are removed. Reads that MEGAN assigns higher up (e.g. "cellular organisms") or not at all (no hit, not assigned, low complexity) stay. Taxa are names or TaxIDs, separated by commas. The taxonomy is asked from NCBI over the internet (E-utilities) unless you give `--taxdump DIR` (unpacked `taxdump.tar.gz` with `nodes.dmp`, `names.dmp`; <https://ftp.ncbi.nlm.nih.gov/pub/taxonomy/taxdump.tar.gz>). Needs `--blast-db`, `MEGAN_DIR`, blastn, blastdbcmd. **This is slow on a large data set (a BLAST search of all reads against NT)**; for a few known contaminant genomes `--contam-fasta` is much faster. The BLAST database must contain the taxa you want to remove, and MEGAN decides by the best hits — it is not a BLAST restricted to the given taxa.

* **Organelles first (`--assemble-organelles`):** (1) reads that align (≥ 50 % of the read, ≥ 1 kb; `ORGANELLE_BAIT_*`) to the organelle references are picked with minimap2; (2) they are assembled with `flye --meta`; (3) contigs are classified as mitochondrial or plastid, their circularity is reported, and `organelles/mitochondrion.fasta`, `chloroplast.fasta` and `organelle_summary.tsv` are written; (4) every read that aligns to the assembled organelles with **≥ 90 % of its length at ≥ 90 % identity** is taken out of the data set — reads that match only partly (nuclear copies of organelle DNA: NUMTs/NUPTs) stay; (5) the main Flye assembly uses the remaining reads. The references: **`--organelle-taxon NAME|TaxID`** downloads the complete **RefSeq** mitochondrial and plastid genomes of that taxon from NCBI (if the taxon has none, the next higher rank up to phylum is used, and the log and `references_used.tsv` say which one; at most `--organelle-max-refs`, default 20 per type; kept in `--organelle-cache`, default `OUT/organelle_references`, and reused on later runs), **`--ref-mito FILE`** and **`--ref-chlo FILE`** are your own. All three can be combined. When you give `--ref-mito` / `--ref-chlo`, the assembled organelle is **compared with that reference** afterwards (QUAST in reference mode, a minimap2 alignment summary and a dot plot in `organelles/`).
* **Assembly quality:** QUAST (`--reference FILE` adds a reference), gfastats, **Inspector** (reference-free long-read assembly evaluation; on by default, `--skip-inspector`), `--skip-quast`, `--skip-gfastats`. **BUSCO:** `--busco-lineage fungi_odb10` (any dataset name), otherwise BUSCO's `--auto-lineage`; `--busco-download-path DIR` keeps its datasets; `--skip-busco`. A failing QC tool (e.g. BUSCO without internet) is a warning, not a failed assembly. Merqury is not included.

## Databases: where to download them and how GENOMiseONT finds them

GENOMiseONT installs programs, **not** databases (they are very large). You download them once, and then tell GENOMiseONT the path — either with an option on every run or once in `config/GENOMiseONT.conf` (a copy of `config/GENOMiseONT.conf.example`). `GENOMiseONT check` tells you whether the databases are found and usable.

### BLAST database and MEGAN (only for `GENOMise --contam-taxa`)
* **BLAST+ and MEGAN6** are installed by `./install.sh` (see "Software needed"); or point to your own with `--blast-path`, `--megan-dir`.
* **BLAST database:** the NCBI `nt` database (very large, > 300 GB) or any other BLAST nucleotide database that contains the taxa you want to remove. `./install.sh --with-nt /data/blast` downloads and unpacks nt (hours; rerun to resume) and writes `BLAST_DB=/data/blast/nt` into the config; or do it yourself (`update_blastdb.pl --decompress nt`) and give it with `--blast-db /data/blast/nt` or `BLAST_DB` in the config. The database needs its taxonomy files (`taxdb.btd`, `taxdb.bti`) for the TaxIDs.
* **Taxonomy** for the names/TaxIDs you give: asked from NCBI over the internet, or offline from an unpacked `taxdump.tar.gz` (`--taxdump DIR`; <https://ftp.ncbi.nlm.nih.gov/pub/taxonomy/taxdump.tar.gz>).
* `GENOMiseONT check GENOMise --contam-taxa Bacteria` verifies the programs and the database.

### Other downloads
* **BUSCO lineage datasets** are downloaded by BUSCO itself at first use (`--busco-lineage fungi_odb10`; `--busco-download-path DIR` chooses where they are kept, which also allows offline reuse).
* **Organelle references** for `--assemble-organelles --organelle-taxon …` are fetched from NCBI at run time and cached (`--organelle-cache`); you can give your own with `--ref-mito` / `--ref-chlo`.

## MakeSyntax: write the command from a sentence
```bash
GENOMiseONT MakeSyntax "fastq input, reads >= 2000 len >= 10q, bacterial remove and assembled organnel, then genome, organism is a oomycete"
```
prints the complete command line(s) for what the sentence says. Whatever is missing (organism, paths, kit, BLAST database …) is **asked for** instead of left out; in a script
(`--no-ask`) the open questions are printed together with the `--answer KEY=VALUE` options that answer them. It works offline (a dictionary of the words people use
for the options, tolerant to typos, plus a reader of numbers such as `2 kb`, `q10`, `>= 10`, `10 percent`), it never runs anything, and every command is made only
of options of this package. `--verify` tests the printed commands with `--dry-run`; `--teach "PHRASE" --means "--option value"` adds your own words.
Tutorial and a worked example: `docs/GENOMiseONT_Manual.md`; `GENOMiseONT MakeSyntax --help`.
Not tested here: the BUSCO lineage names it suggests from the organism and the organelle fallback taxa (written from memory; check them with `busco --list-datasets`).

## Requirements
* Linux x86_64, no root. **NVIDIA GPU + driver** for `basecalling`; the other modules need none.
* perl with threads (normal on Debian/Ubuntu/RHEL); conda/mamba is used when present (`--install-miniforge` sets it up), without conda the tools are built directly and `make` + `g++` are needed (BUSCO needs conda)
* Internet during install, for Dorado's first model download, BUSCO's lineage datasets and `--organelle-taxon`
* For `--contam-taxa` only: a BLAST database such as nt (see "Databases"; `--with-nt DIR` downloads it).

## Install
```bash
tar xzf GENOMiseONT-1.0.3.tar.gz && cd GENOMiseONT      # or: git clone https://github.com/ONT-sequence-analyses/GENOMiseONT.git
./install.sh --install-miniforge --link-bin ~/.local/bin
```
For **every** program in the table at the top, `install.sh` first uses the executable you name (`--<tool>-path`; nothing is downloaded for it); everything else is installed: one conda environment in `tools/env` (python, matplotlib and every conda tool you did not give a path for), BUSCO in its own environment `tools/env_busco`, Dorado and Porechop in `tools/`. The path that ends up being used for each program is written to `config/GENOMiseONT.conf` (`SAMTOOLS_BIN=…`), so nothing has to be added to `PATH`.
```bash
./install.sh --install-miniforge                                   # install everything
./install.sh --flye-path /opt/flye/bin/flye --skip-tool inspector  # use your own Flye, no Inspector
./install.sh --skip-env --skip-busco --dorado-path /opt/dorado/bin/dorado   # no conda: PATH tools are used, the rest is built into tools/
./install.sh --dry-run                                             # show the plan, write nothing
```
The conda step uses the fast libmamba solver (mamba/micromamba, conda ≥ 23.10, or conda-libmamba-solver); with an older conda, `--install-miniforge` makes the installer use a private Miniforge in `tools/` instead. Options: `--prefix`, `--env-name NAME` (named conda envs `NAME` and `NAME_busco`), `--skip-env`, `--link-bin DIR`, `--skip-tool NAME`; `./install.sh --help` lists all. Then edit `config/GENOMiseONT.conf` if you want other defaults and run `GENOMiseONT check`.

## Uninstall
```bash
./uninstall.sh --dry-run     # list what would be removed
./uninstall.sh               # asks, then removes tools/ (what install.sh created), the named conda envs, the --link-bin link and config/GENOMiseONT.conf
./uninstall.sh --keep-config --yes
```
Kept: programs you pointed to with `--<tool>-path`, a BLAST database from `--with-nt` (delete that folder yourself), BUSCO datasets, your result folders and the package folder itself (`rm -rf` it as the last step). `install.sh` records what it did in `tools/.GENOMiseONT_install`.

## Kits: multiplexed or not
`--kit NAME` (or `KIT_NAME` in the config) is required for `basecalling` and `cleanreads`. GENOMiseONT knows the common kits: barcoded (`NBD`, `RBK`, `RAB`, `16S`, `PCB`, `MAB`, `PBK`, `PBC`, `LWB`, `RLB`, `RPB`, `BCS` in the name) and non-barcoded (`LSK`, `RAD`, `ULK`, `DCS`, `PCS`, `RNA`, `APK`, `LRK`, `CS9`). For any other kit it **asks whether it is barcoded**; in a non-interactive run pass `--multiplexed yes|no`. A kit name written after another option (`--kit SQK-NBD114-24 SQK-LSK114`) or without `--kit` gets a hint.

## Input shapes for `cleanreads`
| input | what is cleaned |
|---|---|
| one `.bam` / `.fastq` / `.fq` (`.gz` ok) | that file, one sample |
| folder with read files | all files of the folder = one sample (e.g. `barcode01/`); loose files in `-i` itself: one sample per file (`--pool`: one sample) |
| folder with sub-folders (any depth) | one analysis per folder, see "Nested input folders" (`--flat`: one sample per folder in one run) |

`unclassified*`, `*_fail`, `*_skip` and hidden names are skipped. Directly after `basecalling`, each barcode is cleaned on its own (unclassified is never part of it). A label containing `barcodeNN` gives the FASTA name `BCNN`.

## Output layout
```
OUTDIR/
  01_basecalling/  duplex/<barcodeNN|NAME>.duplex.bam   counts/duplex_counts.tsv
  02_cleanreads/   fastq/*.clean.fastq   fasta/BCnn.fasta (all clean reads)   cleanreads_report.tsv/.html   sample_map.tsv   skipped_samples.txt
  03_GENOMise/     <sample>/assembly.fasta ... contamination/ organelles/ qc/   GENOMise_summary.tsv
  logs/            run_info.tsv   software_versions.tsv   <module>.log
  read_statistics.tsv   GENOMiseONT_report.html   report_tables/   report_plots/
  (nested input:)  <unit path>/ with the same layout for every unit,   unit_map.tsv   combined_read_statistics.tsv   combined_report.html
```

## Resume
Finished work is skipped on rerun (duplex BAMs, cleaned samples, finished assemblies; an interrupted Flye run is resumed); a workflow skips completed modules (`.done_<module>`); with nested folders only the unfinished units are run. `--force` redoes everything; `--dry-run` shows the plan.

## If dorado duplex crashes (segmentation fault)
`basecalling` writes dorado's own messages for every barcode to `01_basecalling/logs/dorado_duplex_<barcode>.log` and reports the exit code (139 = segmentation fault, 137 = killed, often out of memory). A crash is retried once with `DORADO_DUPLEX_RETRY_EXTRA` (default `--batchsize 64`; set it empty for no retry). A barcode that still fails does not stop the others: they are finished, the failed barcode is named, its pod5 subset and the demux BAMs are kept, and the run ends with an error. Rerun the same command after fixing the cause: finished barcodes are skipped. `DORADO_DUPLEX_EXTRA` (e.g. `--device cuda:0`) adds options to `dorado duplex` only.

## Important notes
* **Read length / quality filtering uses NanoFilt**, not porechop — porechop has no Q or length filter. Porechop is kept for adapter cleanup (`USE_PORECHOP=0` skips it).
* Removal of duplex-parent simplex reads needs the `dx` tag, which BAM carries. FASTQ input without `dx` in the headers cannot be filtered this way (a warning is printed).
* Dorado's exact trimming of barcodes/adapters in duplex reads is not documented in detail; check a small real run.
* Config search order: `-c FILE`, `$ONTANALYZER_CONFIG`, `./GENOMiseONT.conf`, `~/.config/GENOMiseONT/GENOMiseONT.conf`, `<bundle>/config/GENOMiseONT.conf`. Any setting: `--set KEY=VALUE`; `config/GENOMiseONT.conf.example` lists them all.
* **What was tested:** the pipeline logic (file names, nested folders, resume, counts, statistics, reports, installer, uninstaller) with stand-in programs in `tests/mock_bin`. The real Dorado, Flye, minimap2, seqkit, BLAST+, MEGAN, QUAST, gfastats, Inspector, BUSCO and NCBI Entrez were **not** run in this environment — run `GENOMiseONT check` and a small real dataset first.

## Tests
```bash
bash tests/run_tests.sh          # modules, workflow, resume, kits, dorado crashes, tool paths
bash tests/test_genomise.sh    # GENOMise (organelles, NCBI references, QC, BUSCO)
bash tests/test_help.sh          # --help pages: every part lists its options, and only those
bash tests/test_contam.sh        # GENOMise contaminant read removal (--contam-fasta, --contam-taxa)
bash tests/test_manual.sh        # every GENOMiseONT command in the tutorials of docs/GENOMiseONT_Manual.md is accepted (--dry-run)
bash tests/test_makesyntax.sh     # MakeSyntax: sentences -> commands, questions, --verify through the real parser, --teach
bash tests/test_package.sh       # only this package's modules and options exist; links to the other packages
bash tests/test_installer.sh     # install.sh with a stand-in conda
bash tests/test_uninstall.sh     # install.sh + uninstall.sh
```
No GPU, network or real tools needed.

## Pushing to GitHub
```bash
cd GENOMiseONT
git init -b main && git add . && git commit -m "GENOMiseONT 1.0.3"
git remote add origin https://github.com/ONT-sequence-analyses/GENOMiseONT.git
git push -u origin main
```
`.gitignore` leaves out `tools/` (installed programs) and `config/GENOMiseONT.conf` (your paths).

## Changes
**1.0.3** — new command `GENOMiseONT MakeSyntax "sentence"`: writes the complete command line(s) from a sentence and asks for what is missing (offline, nothing is run; `--answer`, `--no-ask`, `--verify`, `--save`, `--teach`). The version number now follows ONTanalyzer (the previous release of this package was 1.0.1); no change of analysis behaviour. The `--help` pages are still the longer pages of 1.0.1 (ONTanalyzer 1.0.2 shortened them).
**1.0.1** — GENOMise: removal of contaminant reads by `--contam-fasta` (minimap2 + seqkit; `--contam-min-mapq`, `--contam-min-identity`, `--contam-min-fraction`, `--keep-contam-reads`) or by `--contam-taxa` (BLAST of all reads + MEGAN assignment; `--taxdump`, `--blast-db`, `--blast-threads`); two new columns in `GENOMise_summary.tsv`; seqkit, BLAST+ and MEGAN are installed by `install.sh` (`--with-nt DIR` downloads the NT database; `--skip-tool blast --skip-megan` leaves BLAST+ and MEGAN out). `--help` / `-h` for the whole program and for every module and workflow (`GENOMiseONT basecalling --help`, `GENOMiseONT GENOMise --help`, `GENOMiseONT basecalling-cleanreads --help`, …): a page lists only the options of that part, plus the options every part understands; `GENOMiseONT --help-all` prints every page. **Kraken2 is removed completely** (`--exclude-bacteria`, `--exclude-archaea`, `--kraken-db`, the installer step, the config keys and the `kraken/` result folder; `GENOMise_summary.tsv` has no `reads_removed_bacteria_archaea` column any more). Same change as in ONTanalyzer 1.0.1.
**1.0.0** — first public release.
