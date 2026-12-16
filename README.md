# GENOMiseONT

Nanopore **pod5 → duplex reads → clean reads → genome assembly**, with assembly quality reports — three modules (`basecalling`, `cleanreads`, `GENOMise`). Each module runs on its own, or all three are chained in one command. Nested input folders are analysed folder by folder; a read-statistics table and an HTML report are written for every run.

Repository: <https://github.com/ONT-sequence-analyses/GENOMiseONT> · **Version 1.0.0**

```bash
git clone https://github.com/ONT-sequence-analyses/GENOMiseONT.git && cd GENOMiseONT
./install.sh --install-miniforge --link-bin ~/.local/bin          # installs every program listed below
GENOMiseONT basecalling-cleanreads-GENOMise -i /path/to/pod5 -o /path/to/results --kit SQK-NBD114-24 --busco-lineage fungi_odb10
./uninstall.sh                                                    # removes it all again
```

## Which package do you need? GENOMiseONT and its sister packages

**GENOMiseONT is a stand-alone package for one analysis: genome assembly (Flye) with optional removal of bacterial reads, organelle assembly first, and QUAST / gfastats / Inspector / BUSCO.** It is the same pipeline as the ONTanalyzer workflow `basecalling-cleanreads-GENOMise` — same code, same options, same results — but it installs only the programs this analysis needs.

| package | = GENOMiseONT workflow | what it does | repository |
|---|---|---|---|
| **GENOMiseONT** (this package) | `basecalling-cleanreads-GENOMise` | pod5 → clean reads → genome assembly + QUAST / gfastats / Inspector / BUSCO | <https://github.com/ONT-sequence-analyses/GENOMiseONT> |

## Software needed (all of it is installed by `./install.sh`, or you point to your own copy)
| program | needed by | `install.sh` installs it from | use your own copy |
|---|---|---|---|
| **Dorado** (2.1.1) — `dorado` | basecalling, cleanreads | ONT download site → `tools/dorado-…/` | `--dorado-path FILE` · `DORADO_BIN` |
| **pod5** — `pod5` | basecalling (barcoded kits) | pip → conda env | `--pod5-path FILE` · `POD5_BIN` |
| **samtools** ≥ 1.17 | basecalling, cleanreads | conda; else built from source (`tools/samtools-…/`) | `--samtools-path FILE` · `SAMTOOLS_BIN` |
| **Porechop** 0.2.4 — `porechop` | cleanreads | GitHub source, built → `tools/Porechop-…/` | `--porechop-path FILE` · `PORECHOP_BIN` |
| **NanoFilt** | cleanreads | conda; else pip | `--nanofilt-path FILE` · `NANOFILT_BIN` |
| **Flye** ≥ 2.9 | GENOMise | conda; else GitHub source, built (`tools/Flye-…/`) | `--flye-path FILE` · `FLYE_BIN` |
| **minimap2** | GENOMise (`--assemble-organelles`) | conda; else release binary (`tools/minimap2-…/`) | `--minimap2-path FILE` · `MINIMAP2_BIN` |
| **Kraken2** | GENOMise (`--exclude-bacteria` / `--exclude-archaea`) | conda; else source build. **A Kraken2 database is not installed**: `--kraken-db DIR` | `--kraken2-path FILE` · `KRAKEN2_BIN` |
| **QUAST** — `quast.py` | GENOMise | conda; else pip | `--quast-path FILE` · `QUAST_BIN` |
| **gfastats** | GENOMise | conda | `--gfastats-path FILE` · `GFASTATS_BIN` |
| **Inspector** — `inspector.py` | GENOMise (on by default, `--skip-inspector`) | conda (bioconda) | `--inspector-path FILE` · `INSPECTOR_BIN` |
| **BUSCO** | GENOMise (`--skip-busco`) | conda, **in its own environment** `tools/env_busco` (its lineage datasets are downloaded by BUSCO at first use) | `--busco-path FILE` · `BUSCO_BIN` (env: `BUSCO_ENV_BIN`) |
| **Python** ≥ 3.8 + **matplotlib** | reports, tree pictures, helper scripts | conda env (`tools/env`) | any `python3` with matplotlib in PATH |
| **perl** with threads | cleanreads (read selection) | not installed — comes with Linux | — |
| **NVIDIA GPU + driver** | basecalling | not installable by a user | — |

For every program the rule is the same: a path you give (`--<tool>-path`, or `<TOOL>_BIN=` in the config) is used and nothing is installed for it; otherwise `install.sh` installs it and writes the path it used into `config/GENOMiseONT.conf`. A path in the config always beats the same program found in `PATH`. `GENOMiseONT check` lists what is found and where. NCBI RefSeq organelle genomes (`--organelle-taxon`) are fetched from NCBI Entrez at run time (internet needed for that step only).

## Modules

| module | input → output | what it does |
|---|---|---|
| `basecalling` | pod5 folder (nested folders ok) → `01_basecalling/duplex/*.duplex.bam`, `counts/duplex_counts.tsv` | **Multiplexing kit:** `dorado basecaller --kit-name` → `dorado demux --no-classify` → per barcode: read IDs → `pod5 subset` → `dorado duplex`. **Other kits:** `dorado duplex` on the whole run. Then a table of how many duplex reads were made. Simplex calls, demux BAMs and pod5 subsets are deleted at the end (`--keep-intermediate` keeps them). |
| `cleanreads` | duplex BAM/FASTQ → `02_cleanreads/` | remove simplex reads that contributed to duplex reads (`dx:i:-1`) → trim adapters/barcodes (multiplexed: `dorado demux --kit-name` again per barcode; otherwise `dorado trim --sequencing-kit --no-trim-primers`; primers are never trimmed) → porechop → min. average Q (`--min-q`, 20) → min. length (`--min-len`, 1000) → GC → rename reads → FASTQ + FASTA + a table of reads, bases, mean length, N50 and mean/median Q left after each step |
| `GENOMise` | FASTA/FASTQ → `<sample>/assembly.fasta` | optional removal of Bacteria/Archaea reads (Kraken2) → optional **organelle assembly first** → **Flye** with 3 polishing iterations → **QUAST, gfastats, Inspector, BUSCO** (see below) |

## Workflows

| workflow | starts from | |
|---|---|---|
| `basecalling-cleanreads-GENOMise` (also `all`, or the package name `genomiseont`) | pod5 folder — one assembly per barcode | the whole pipeline |
| `basecalling-cleanreads` | pod5 folder — stops after the clean reads | = **ONT2cleanDuplex** |

Other chains: run the modules one after the other with the same `-o` (a module without `-i` reads the previous module's output). `GENOMiseONT <workflow> -i INPUT -o OUTDIR ...` — `-i` is the input of the **first** module. `GENOMiseONT workflows` lists them; `GENOMiseONT check [module|workflow]` verifies the tools.

## Nested input folders (`--flat`, `--pool`)
A **unit** is any folder, at any depth, that directly holds the input files of the first module (`.pod5`; BAM/FASTQ; FASTA/FASTQ; `*.xml`).

* **Every unit is analysed on its own** and its results go to `OUTDIR/<path below -i>/` — so `-i project` with `project/run1/pod5` and `project/run2/sub/pod5` gives `OUTDIR/run1/…` and `OUTDIR/run2/sub/…`. Every result folder holds `input_path.txt` (where the data came from); `OUTDIR/unit_map.tsv` lists result folder, input folder, number of input files, run name and status; `combined_read_statistics.tsv` and `combined_report.html` cover all units. A `barcodeNN` folder is one sample.
* Folders called `*_fail`, `*_skip`, hidden folders (and `unclassified*` for reads) are skipped; `--include-fail-skip` includes `*_fail` / `*_skip`.
* A failing unit does **not** stop the others; the exit status is 1 if any unit failed, and the same command resumes where it stopped. A single folder (even deep below `-i`) gives flat output in `OUTDIR` as usual. The folders GENOMiseONT itself made in an earlier run (`01_basecalling/duplex`, `02_cleanreads/fastq`, …) are not repeated in the new paths, so the output of an earlier run can be used as `-i`.
* `-n NAME` is the run name; with nested folders each unit is called `NAME_<path with _>`.
* **`--flat`** (from `cleanreads` on; **not** for `basecalling`) = no splitting: ONE run, the old behaviour — a folder with sub-folders = one sample per sub-folder (GENOMise: one assembly per sub-folder), all results together in `OUTDIR`.
* **`--pool`** merges the reads into ONE sample; **`--flat --pool`** merges the reads of all folders into one sample (one assembly, one tree analysis, …).

## Read statistics (error-probability quality)
The quality of a read is the **error-probability based** one: `Q = −10·log10( mean( 10^(−q/10) ) )` over the bases of the read; an arithmetic mean of Phred values is never used (a read with Q10 and Q20 bases is Q 12.6, not 15). The mean Q of a set of reads is calculated the same way over the reads (so poor reads weigh in, as they should). `cleanreads` filters with NanoFilt, whose `-q` check is also error-probability based — `GENOMiseONT check cleanreads` verifies this on your installed NanoFilt with a two-read test.

For every unit a **read-statistics funnel** is written (`read_statistics.tsv`): reads, bases, mean read length, N50, mean and median read Q after every step of every module that ran (all reads of the barcode → duplex reads → cleanreads steps → reads sent to BLAST → reads with a BLAST hit → reads assigned to a taxon; GENOMise: input → after Bacteria/Archaea removal → after organelle removal → reads used for the assembly). Nested runs add `combined_read_statistics.tsv`.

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
| `kraken/` | with `--exclude-bacteria` / `--exclude-archaea` |
| `organelles/` | with `--assemble-organelles` |
| `qc/` | QUAST, gfastats, Inspector, BUSCO and `qc_summary.tsv` |
| `OUT/GENOMise_summary.tsv` | per sample: status, reads in / removed (Bacteria+Archaea, organelles) / used, contigs, total length, largest contig, N50, circular contigs, mitochondrial and chloroplast contigs |

* **Remove Bacteria / Archaea reads:** `--exclude-bacteria` (and/or `--exclude-archaea`) with `--kraken-db DIR`. Reads are classified with Kraken2; every read classified at or below the Bacteria (taxid 2) / Archaea (2157) node — read from the database's own `taxonomy/nodes.dmp` — is removed before anything is assembled. Unclassified reads stay. The two options are independent.
* **Organelles first (`--assemble-organelles`):** (1) reads that align (≥ 50 % of the read, ≥ 1 kb; `ORGANELLE_BAIT_*`) to the organelle references are picked with minimap2; (2) they are assembled with `flye --meta`; (3) contigs are classified as mitochondrial or plastid, their circularity is reported, and `organelles/mitochondrion.fasta`, `chloroplast.fasta` and `organelle_summary.tsv` are written; (4) every read that aligns to the assembled organelles with **≥ 90 % of its length at ≥ 90 % identity** is taken out of the data set — reads that match only partly (nuclear copies of organelle DNA: NUMTs/NUPTs) stay; (5) the main Flye assembly uses the remaining reads. The references: **`--organelle-taxon NAME|TaxID`** downloads the complete **RefSeq** mitochondrial and plastid genomes of that taxon from NCBI (if the taxon has none, the next higher rank up to phylum is used, and the log and `references_used.tsv` say which one; at most `--organelle-max-refs`, default 20 per type; kept in `--organelle-cache`, default `OUT/organelle_references`, and reused on later runs), **`--ref-mito FILE`** and **`--ref-chlo FILE`** are your own. All three can be combined. When you give `--ref-mito` / `--ref-chlo`, the assembled organelle is **compared with that reference** afterwards (QUAST in reference mode, a minimap2 alignment summary and a dot plot in `organelles/`).
* **Assembly quality:** QUAST (`--reference FILE` adds a reference), gfastats, **Inspector** (reference-free long-read assembly evaluation; on by default, `--skip-inspector`), `--skip-quast`, `--skip-gfastats`. **BUSCO:** `--busco-lineage fungi_odb10` (any dataset name), otherwise BUSCO's `--auto-lineage`; `--busco-download-path DIR` keeps its datasets; `--skip-busco`. A failing QC tool (e.g. BUSCO without internet) is a warning, not a failed assembly. Merqury is not included.

## Databases: where to download them and how GENOMiseONT finds them

GENOMiseONT installs programs, **not** databases (they are very large). You download them once, and then tell GENOMiseONT the path — either with an option on every run or once in `config/GENOMiseONT.conf` (a copy of `config/GENOMiseONT.conf.example`). `GENOMiseONT check` tells you whether the databases are found and usable.

### Kraken2 database (only for `GENOMise --exclude-bacteria` / `--exclude-archaea`)

* **Where from:** ready-made indexes (standard, PlusPF, 8/16 GB "capped" versions, core_nt, …) are listed with their sizes and download links at **<https://benlangmead.github.io/aws-indexes/k2>** (Langmead lab, Johns Hopkins; the Kraken2 site <https://ccb.jhu.edu/software/kraken2/downloads.shtml> points there). Pick one that fits your memory: Kraken2 loads the whole index into RAM, so the "8 GB" or "16 GB" capped indexes are the choice for a laptop. For finding bacterial and archaeal reads in eukaryotic data, the **Standard** index (RefSeq archaea, bacteria, viral, plasmid, human, UniVec_Core) is enough.
* **Download and unpack** into a folder of your own — the *folder itself* is the database:
  ```bash
  mkdir -p /data/kraken2/k2_standard_16gb && cd /data/kraken2/k2_standard_16gb
  wget https://genome-idx.s3.amazonaws.com/kraken/k2_standard_16gb_<DATE>.tar.gz       # the exact name is on the index page
  tar -xzf k2_standard_16gb_<DATE>.tar.gz                                            # gives hash.k2d, opts.k2d, taxo.k2d, ... directly in this folder
  ```
  Alternatively, build your own: `kraken2-build --standard --db /data/kraken2/mydb` (large download and build time).
* **What GENOMiseONT needs in that folder:** `hash.k2d` **and** the taxonomy file `nodes.dmp` (it uses it to find *everything below* Bacteria / Archaea, not only the species Kraken2 reports). `nodes.dmp` may sit in the folder itself or in a sub-folder `taxonomy/` — both are accepted. Indexes built with `kraken2-build` have `taxonomy/nodes.dmp`; the Langmead archives published since September 2024 also include `names.dmp` and `nodes.dmp`. If your index lacks it, add it:
  ```bash
  kraken2-build --download-taxonomy --db /data/kraken2/k2_standard_16gb        # puts taxonomy/nodes.dmp into the folder
  # or, by hand:  wget https://ftp.ncbi.nlm.nih.gov/pub/taxonomy/taxdump.tar.gz && tar -xzf taxdump.tar.gz nodes.dmp names.dmp && mv nodes.dmp names.dmp /data/kraken2/k2_standard_16gb/
  ```
  (a taxdump of about the same date as the index is best).
* **Tell GENOMiseONT where it is:** the folder, not a file inside it:
  ```bash
  GENOMiseONT GENOMise -i reads.fastq -o asm --exclude-bacteria --kraken-db /data/kraken2/k2_standard_16gb
  ```
  or once in the config: `KRAKEN_DB=/data/kraken2/k2_standard_16gb`. `GENOMiseONT check GENOMise --exclude-bacteria --kraken-db /data/kraken2/k2_standard_16gb` verifies `hash.k2d` and `nodes.dmp`.

### Other downloads
* **BUSCO lineage datasets** are downloaded by BUSCO itself at first use (`--busco-lineage fungi_odb10`; `--busco-download-path DIR` chooses where they are kept, which also allows offline reuse).
* **Organelle references** for `--assemble-organelles --organelle-taxon …` are fetched from NCBI at run time and cached (`--organelle-cache`); you can give your own with `--ref-mito` / `--ref-chlo`.

## Requirements
* Linux x86_64, no root. **NVIDIA GPU + driver** for `basecalling`; the other modules need none.
* perl with threads (normal on Debian/Ubuntu/RHEL); conda/mamba is used when present (`--install-miniforge` sets it up), without conda the tools are built directly and `make` + `g++` are needed (BUSCO needs conda)
* Internet during install, for Dorado's first model download, BUSCO's lineage datasets and `--organelle-taxon`
* A Kraken2 database for `--exclude-bacteria` (see "Databases").

## Install
```bash
tar xzf GENOMiseONT-1.0.0.tar.gz && cd GENOMiseONT      # or: git clone https://github.com/ONT-sequence-analyses/GENOMiseONT.git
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
Kept: programs you pointed to with `--<tool>-path`, Kraken2 databases, BUSCO datasets, your result folders and the package folder itself (`rm -rf` it as the last step). `install.sh` records what it did in `tools/.GENOMiseONT_install`.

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
  03_GENOMise/     <sample>/assembly.fasta ... kraken/ organelles/ qc/   GENOMise_summary.tsv
  logs/            run_info.tsv   software_versions.tsv   <module>.log
  read_statistics.tsv   GENOMiseONT_report.html   report_tables/   report_plots/
  (nested input:)  <unit path>/ with the same layout for every unit,   unit_map.tsv   combined_read_statistics.tsv   combined_report.html
```

## Resume
Finished work is skipped on rerun (duplex BAMs, cleaned samples, finished assemblies; an interrupted Flye run is resumed); a workflow skips completed modules (`.done_<module>`); with nested folders only the unfinished units are run. `--force` redoes everything; `--dry-run` shows the plan.

## If dorado duplex crashes (segmentation fault)
`basecalling` writes dorado's own messages for every barcode to `01_basecalling/logs/dorado_duplex_<barcode>.log` and reports the exit code (139 = segmentation fault, 137 = killed, often out of memory). A crash is retried once with `DORADO_DUPLEX_RETRY_EXTRA` (default `--batchsize 64`; set it empty for no retry). A barcode that still fails does not stop the others: they are finished, the failed barcode is named, its pod5 subset and the demux BAMs are kept, and the run ends with an error. Rerun the same command after fixing the cause: finished barcodes are skipped. `DORADO_DUPLEX_EXTRA` (e.g. `--device cuda:0`) adds options to `dorado duplex` only.

## Important notes
* Removal of duplex-parent simplex reads needs the `dx` tag, which BAM carries. FASTQ input without `dx` in the headers cannot be filtered this way (a warning is printed).
* Config search order: `-c FILE`, `$ONTANALYZER_CONFIG`, `./GENOMiseONT.conf`, `~/.config/GENOMiseONT/GENOMiseONT.conf`, `<bundle>/config/GENOMiseONT.conf`. Any setting: `--set KEY=VALUE`; `config/GENOMiseONT.conf.example` lists them all.
