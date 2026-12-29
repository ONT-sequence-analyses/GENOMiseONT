# GENOMiseONT — Manual

**Version 1.0.3** · nanopore **pod5 → duplex reads → clean reads → genome assembly**

This manual has three parts.

* **Part 1 — Tutorials.** Step-by-step recipes for the analyses you can do with the package. Every command in it is a command that `GENOMiseONT` accepts (they are checked with `--dry-run` for every release).
* **Part 2 — Reference.** Concepts, input/output layout, every setting of the config file.
* **Part 3 — Complete option reference.** The full text of every help page (`GENOMiseONT --help-all`), with all the detail. The built-in `--help` pages are short; whatever they leave out is here.

In all examples `reads.fastq`, `pod5/`, `contaminants.fasta` … are placeholders for your own files or folders.

---

# Part 1 — Tutorials

## Contents
1. First steps: check the installation
2. The whole pipeline, multiplexed run (barcoded kit)
3. The whole pipeline, one sample without barcodes
4. Several runs or sub-folders in one command
5. Only basecalling and clean reads (no assembly)
6. Clean reads from duplex BAMs you already have
7. Assembly from reads you already have
8. Threads and extra Flye options
9. Metagenome assembly
10. Removing contaminant reads with a contaminant FASTA (minimap2)
11. Removing contaminant reads by taxon (BLAST + MEGAN)
12. Assembling mitochondria and plastids first
13. Assembly quality control: BUSCO, QUAST, reference
14. Config file, `--set`, resume, `--force`, `--dry-run`
15. Reading the results and rebuilding the report
16. When something goes wrong
17. Writing the command from a sentence: `MakeSyntax`

---

## 1. First steps: check the installation

```bash
GENOMiseONT --help                # what the program does and which options exist
GENOMiseONT check                 # verify every program, the GPU, the databases
GENOMiseONT check GENOMise        # only what the assembly module needs
GENOMiseONT check GENOMise --contam-taxa Bacteria     # ... including BLAST, MEGAN and the BLAST database
```

`check` lists every program with its path and version and says what is missing. Fix the missing ones with `./install.sh` (see the README), or give a path: `./install.sh --flye-path /opt/flye/bin/flye`.

Nothing is run by `check` except version queries. To see what a real command *would* do without running it, add `--dry-run` to it (section 14).

---

## 2. The whole pipeline, multiplexed run (barcoded kit)

**Situation:** pod5 files of a run with a barcoding kit (here SQK-NBD114-24), one genome per barcode.

```bash
GENOMiseONT basecalling-cleanreads-GENOMise \
    -i pod5 -o results/run1 \
    --kit SQK-NBD114-24 \
    --busco-lineage fungi_odb10
```

What happens, per barcode:

1. **basecalling** — `dorado basecaller --kit-name`, `dorado demux`, a pod5 subset per barcode, `dorado duplex`. Result: `01_basecalling/duplex/barcode01.duplex.bam`, … and a table of duplex read counts.
2. **cleanreads** — simplex reads that went into a duplex read are removed, adapters and barcodes trimmed, porechop, then a filter on read quality (`--min-q`, default 20), length (`--min-len`, default 1000) and GC. Result: `02_cleanreads/fastq/*.clean.fastq`.
3. **GENOMise** — Flye assembly with 3 polishing iterations, then QUAST, gfastats, Inspector and BUSCO. Result: `03_GENOMise/<barcode>/assembly.fasta`.

At the end an HTML report is written: `results/run1/GENOMiseONT_report.html`.

**Notes**

* `--kit` is required for the basecalling and cleanreads steps; it decides whether the run is barcoded. If your kit is not in the built-in list, GENOMiseONT asks, or you say it yourself: `--multiplexed yes`.
* The BUSCO dataset name is the full name (`fungi_odb10`, `embryophyta_odb10`, …). Without `--busco-lineage` BUSCO chooses a lineage itself (`--auto-lineage`), which takes longer.
* The command can be run again: finished steps are skipped (section 14).
* Use `--dry-run` first on a new data set; it prints every command without running it.

---

## 3. The whole pipeline, one sample without barcodes

**Situation:** a ligation run (SQK-LSK114), one sample, no barcodes.

```bash
GENOMiseONT basecalling-cleanreads-GENOMise \
    -i pod5 -o results/sample1 \
    --kit SQK-LSK114 \
    --busco-lineage stramenopiles_odb10
```

Here `dorado duplex` runs once on the whole run, and `cleanreads` uses `dorado trim --no-trim-primers` instead of demultiplexing again. Primers are never trimmed.

A faster, less accurate basecalling model: `--model hac` (default `sup`).

---

## 4. Several runs or sub-folders in one command

**Situation:** a project folder with several runs, each with its own `pod5` folder somewhere below.

```
project/
  run1/pod5/*.pod5
  run2/sub/pod5/*.pod5
```

```bash
GENOMiseONT basecalling-cleanreads-GENOMise -i project -o results --kit SQK-NBD114-24
```

Every folder (at any depth) that directly holds `.pod5` files is analysed **on its own**. Results go to `results/run1/…` and `results/run2/sub/…`. Extra files:

| file | content |
|---|---|
| `results/unit_map.tsv` | result folder, input folder, number of input files, run name, status |
| `results/combined_read_statistics.tsv` | the read statistics of all folders in one table |
| `results/combined_report.html` | links to the report of every folder |
| `results/<unit>/input_path.txt` | where the data of this folder came from |

A failing folder does not stop the others. The exit status is 1 if any folder failed; run the same command again and only the unfinished folders are redone.

Folders called `*_fail`, `*_skip` and hidden folders are skipped. To include them: `--include-fail-skip`.

### `--flat` and `--pool` (from `cleanreads` on)

These do not exist for `basecalling` (every pod5 folder is always its own unit). From `cleanreads` on:

| option | meaning |
|---|---|
| *(none)* | every folder = its own analysis, own result folder |
| `--flat` | ONE run: a folder with sub-folders = one sample per sub-folder, all results together in the output folder |
| `--pool` | merge the reads of the files into ONE sample |
| `--flat --pool` | merge the reads of all folders into ONE sample (one assembly) |

```bash
# five sequencing files of the same genome, in folders lane1/ … lane5/, should give ONE assembly:
GENOMiseONT cleanreads -i duplex_bams -o results --kit SQK-NBD114-24 --flat --pool
```

---

## 5. Only basecalling and clean reads (no assembly)

```bash
GENOMiseONT basecalling-cleanreads -i pod5 -o results/run1 --kit SQK-NBD114-24
```

This is the same thing the stand-alone package **ONT2cleanDuplex** does. The result is `results/run1/02_cleanreads/fastq/*.clean.fastq` and the same reads as FASTA in `fasta/`, plus a table of how many reads were left after every step.

Or run the modules one by one, with the same `-o` (a module without `-i` reads the output of the previous module):

```bash
GENOMiseONT basecalling -i pod5 -o results/run1 --kit SQK-NBD114-24
GENOMiseONT cleanreads  -o results/run1 --kit SQK-NBD114-24
GENOMiseONT GENOMise    -o results/run1 --busco-lineage fungi_odb10
```

This is useful when you want to look at the duplex counts before you go on, or to change a setting between the steps.

---

## 6. Clean reads from duplex BAMs you already have

**Situation:** the basecalling was done elsewhere; you have duplex BAM (or FASTQ) files.

```bash
GENOMiseONT cleanreads -i duplex_bams -o results/run1 --kit SQK-NBD114-24
```

Input shapes: one BAM/FASTQ file = one sample; a folder of files = one sample per file; with `--pool` all files of a folder = one sample.

**Changing the filters**

```bash
GENOMiseONT cleanreads -i duplex_bams -o results/run1 --kit SQK-NBD114-24 --min-q 18 --min-len 500
GENOMiseONT cleanreads -i duplex_bams -o results/run1 --kit SQK-NBD114-24 --set USE_PORECHOP=0      # no porechop
GENOMiseONT cleanreads -i duplex_bams -o results/run1 --kit SQK-NBD114-24 --set MIN_GC=0.2 --set MAX_GC=0.8
```

The read quality is the error-probability based one: `Q = −10·log10(mean(10^(−q/10)))` over the bases of the read. A mean of Phred values is never used (a read with Q10 and Q20 bases is Q 12.6, not 15).

---

## 7. Assembly from reads you already have

```bash
GENOMiseONT GENOMise -i reads.fastq.gz -o asm --busco-lineage fungi_odb10
```

* `-i` may be one FASTA/FASTQ file or a folder of them. A folder is assembled **together** (one assembly); with `--flye-per-file` every file is assembled on its own.
* Read type for Flye: `nano-hq` by default (duplex / Q20+ reads). For older, less accurate reads: `--flye-reads nano-raw`.
* Polishing iterations: `--flye-iterations 3` (default).
* Without `-o` the output goes to `./GENOMise_out`.

The result, per sample, in `asm/<sample>/`:

| file | content |
|---|---|
| `assembly.fasta`, `assembly_info.txt`, `flye.log` | the Flye assembly |
| `read_flow.tsv` | reads, bases, N50 and mean Q after every read-removing step |
| `reads_used_for_assembly.*.gz` | the reads that really went into Flye |
| `qc/` | QUAST, gfastats, Inspector, BUSCO, `qc_summary.tsv` |
| `asm/GENOMise_summary.tsv` | one row per sample: reads in / removed / used, contigs, length, N50, circular contigs, mitochondrial and chloroplast contigs |

---

## 8. Threads and extra Flye options

```bash
GENOMiseONT GENOMise -i reads.fastq.gz -o asm -t 64
GENOMiseONT GENOMise -i reads.fastq.gz -o asm --flye-threads 64
GENOMiseONT GENOMise -i reads.fastq.gz -o asm --set FLYE_EXTRA="--genome-size 100m --asm-coverage 40"
```

* `-t N` sets the threads of the whole program. `--flye-threads N` sets Flye alone. If neither is given, Flye uses **12**.
* `-t` / `--flye-threads` also drive minimap2, QUAST, Inspector and BUSCO.
* `FLYE_EXTRA` takes any further Flye options, written as one string. `--asm-coverage 40` makes Flye use only the longest reads for the initial assembly (it needs `--genome-size`).
* To see what will be run, add `--dry-run`: it prints the Flye command line, including `--threads`.

---

## 9. Metagenome assembly

```bash
GENOMiseONT GENOMise -i reads.fastq.gz -o metaasm --meta
```

`--meta` switches Flye to its metagenome mode (default off). Without `-o` the output goes to `./metaGENOMise_out`. Use `--busco-lineage` only if you know what lineage you expect; for a mixed sample leave it out.

---

## 10. Removing contaminant reads with a contaminant FASTA (minimap2)

**Situation:** you know what the contaminants are (bacteria, human, the host …) and have their genomes in one FASTA file.

```bash
GENOMiseONT GENOMise -i reads.fastq.gz -o asm --contam-fasta contaminants.fasta
```

What is done:

1. `minimap2 -x map-ont -d contaminants.mmi contaminants.fasta` (once per run)
2. `minimap2 -x map-ont --secondary=no -c contaminants.mmi reads > hits.paf`
3. a read is a contaminant if its hits with **MAPQ ≥ 20** and **identity ≥ 0.85** (matches / alignment length) cover **≥ 50 %** of the read
4. `seqkit grep -v -f contaminant_read_ids.txt` — the other reads go on to the assembly

Change the thresholds:

```bash
GENOMiseONT GENOMise -i reads.fastq.gz -o asm --contam-fasta contaminants.fasta \
    --contam-min-mapq 30 --contam-min-identity 0.9 --contam-min-fraction 0.6
```

* `--contam-min-identity 0` switches the identity filter off; minimap2 then runs without `-c`, which is faster.
* `--keep-contam-reads` also saves the removed reads, so you can look at what was removed.
* Written to `asm/<sample>/contamination/`: `hits.paf`, `contaminant_read_ids.txt`, `contaminant_summary.tsv` (a table per contaminant sequence).
* The column `reads_removed_contam_fasta` in `GENOMise_summary.tsv` says how many reads were removed.

**How to build the contaminant FASTA:** simply concatenate the genomes: `cat bacteria_genome1.fa human.fa phix.fa > contaminants.fasta`. Do not put your target organism, or a close relative of it, into the file.

---

## 11. Removing contaminant reads by taxon (BLAST + MEGAN)

**Situation:** you do not know exactly what the contaminants are, but you know which taxa you want to get rid of (all bacteria, human …).

```bash
GENOMiseONT GENOMise -i reads.fastq.gz -o asm \
    --contam-taxa "Bacteria,Homo sapiens" \
    --blast-db /db/nt --taxdump /db/taxdump --blast-threads 32
```

What is done:

1. `blastn` of **every** read against the BLAST database (`--blast-db`) — this is slow for a large data set; give it threads (`--blast-threads`).
2. MEGAN (`blast2rma`, long-read LCA) assigns every read to a taxon.
3. The read→taxon table is written (`rma2info -r2c`).
4. A read is removed when it is assigned to one of the listed taxa **or to anything below them**.

**Reads that stay:** reads without a BLAST hit, reads MEGAN could not assign, reads assigned *above* the listed taxon (e.g. to “cellular organisms”) and reads in sibling lineages. Only reads with a positive assignment inside the listed taxa are removed. Check `contamination/taxa/read_to_taxon.tsv` on your own data before relying on it.

**Prerequisites** (`GENOMiseONT check GENOMise --contam-taxa Bacteria` tells you):

* BLAST+ and MEGAN — installed by `./install.sh`, or `--blast-path`, `--megan-dir`. Not needed if you only use `--contam-fasta`.
* A BLAST database — NCBI `nt` (> 300 GB: `./install.sh --with-nt /data/blast`), or any nucleotide database with the taxa you want removed. Give it with `--blast-db` or `BLAST_DB` in the config.
* The NCBI taxonomy for the names you give. Either online, or offline from an unpacked `taxdump.tar.gz` with `--taxdump DIR` (<https://ftp.ncbi.nlm.nih.gov/pub/taxonomy/taxdump.tar.gz>).

Names or TaxIDs are both accepted: `--contam-taxa "Bacteria,9606"`.

The BLAST search follows the settings `BLAST_EVALUE` (default `10e-30`), `BLAST_MAX_TARGET_SEQS` (10) and `BLAST_EXTRA`, e.g. `--set BLAST_EVALUE=1e-20`.

### Both ways together

```bash
GENOMiseONT GENOMise -i reads.fastq.gz -o asm \
    --contam-fasta phix_and_human.fasta \
    --contam-taxa "Bacteria" --blast-db /db/nt --taxdump /db/taxdump
```

The order is always: contaminant FASTA → contaminant taxa → organelles. Every step is a row in `read_flow.tsv` and a column in `GENOMise_summary.tsv`. The fast minimap2 step first means fewer reads for the slow BLAST step.

---

## 12. Assembling mitochondria and plastids first

**Situation:** a plant or alga; the organelle reads are many times more abundant than nuclear reads and disturb the assembly.

```bash
GENOMiseONT GENOMise -i reads.fastq.gz -o asm \
    --assemble-organelles --organelle-taxon Viridiplantae
```

What is done:

1. Reads that align (≥ 50 % of the read, ≥ 1 kb) to the organelle references are picked with minimap2.
2. They are assembled with `flye --meta`.
3. The contigs are classified as mitochondrial or plastid, circularity is reported; written to `organelles/` (`mitochondrion.fasta`, `chloroplast.fasta`, `organelle_summary.tsv`).
4. Reads that match the organelle assembly (≥ 90 % of the read, identity ≥ 0.9) are removed from the data set, then the rest is assembled. Reads with only a partial match (NUMTs, NUPTs) stay.

**References:** `--organelle-taxon X` downloads the RefSeq organelle genomes of that taxon from NCBI (name or TaxID; at most `--organelle-max-refs`, default 20, per type; kept in `--organelle-cache`). Or give your own: `--ref-mito mito.fasta --ref-chlo chloroplast.fasta`. The assembled organelle is compared with your references afterwards.

```bash
# own references, no download:
GENOMiseONT GENOMise -i reads.fastq.gz -o asm --assemble-organelles --ref-mito mito.fasta --ref-chlo chloroplast.fasta
```

---

## 13. Assembly quality control: BUSCO, QUAST, reference

QUAST, gfastats, Inspector and BUSCO run by default.

```bash
GENOMiseONT GENOMise -i reads.fastq.gz -o asm --busco-lineage embryophyta_odb10 --busco-download-path /db/busco
GENOMiseONT GENOMise -i reads.fastq.gz -o asm --reference related_genome.fasta
GENOMiseONT GENOMise -i reads.fastq.gz -o asm --skip-busco --skip-inspector
```

* `--busco-download-path` keeps BUSCO's lineage datasets (downloaded at first use) so they can be reused, also offline.
* `--reference FILE` gives QUAST a reference to compare with.
* `--skip-quast --skip-gfastats --skip-inspector --skip-busco` switch tools off.
* A failing QC tool (for example BUSCO without internet) does not stop the run; the assembly is kept and the failure is in the log.

---

## 14. Config file, `--set`, resume, `--force`, `--dry-run`

**Precedence:** built-in defaults < config file < command line.

The config file is looked for in this order: `-c FILE`, `./GENOMiseONT.conf`, `~/.config/GENOMiseONT/GENOMiseONT.conf`, `<package>/config/GENOMiseONT.conf` (written by `install.sh`). A commented example with every setting is `config/GENOMiseONT.conf.example`; it is a plain shell file (`KEY=value`, no spaces around `=`).

```bash
GENOMiseONT cleanreads -i duplex_bams -o out --kit SQK-NBD114-24 -c my_settings.conf
GENOMiseONT GENOMise -i reads.fastq.gz -o asm --set FLYE_ITERATIONS=2 --set BUSCO_LINEAGE=fungi_odb10
```

`--set KEY=VALUE` overrides any setting for this run only (one `--set` per setting). The list of keys: Part 2, section “Config keys”.

**Resume.** Finished work is skipped when you run the same command again: duplex BAMs, cleaned samples, finished assemblies (an interrupted Flye run is resumed). A workflow skips modules that are complete (`.done_<module>`). With nested folders only the unfinished folders are run.

**`--force`** redoes everything.

**`--dry-run`** prints the plan and every command, and changes nothing:

```bash
GENOMiseONT basecalling-cleanreads-GENOMise -i pod5 -o results/run1 --kit SQK-NBD114-24 --dry-run
```

Use it to check a new command line, and to see exactly which tool is called with which options.

---

## 15. Reading the results and rebuilding the report

```
results/run1/
  01_basecalling/   duplex/<barcode>.duplex.bam    counts/duplex_counts.tsv
  02_cleanreads/    fastq/*.clean.fastq   fasta/BCnn.fasta   cleanreads_report.tsv/.html   sample_map.tsv   skipped_samples.txt
  03_GENOMise/      <sample>/assembly.fasta …   GENOMise_summary.tsv
  logs/             run_info.tsv   software_versions.tsv   <module>.log
  read_statistics.tsv   GENOMiseONT_report.html   report_tables/   report_plots/
```

Where to look first:

| question | file |
|---|---|
| How many duplex reads per barcode? | `01_basecalling/counts/duplex_counts.tsv` |
| How many reads were lost in each cleaning step? | `02_cleanreads/cleanreads_report.tsv`, or `read_statistics.tsv` |
| Which barcode became which sample? | `02_cleanreads/sample_map.tsv` |
| How good is the assembly? | `03_GENOMise/GENOMise_summary.tsv`, `<sample>/qc/qc_summary.tsv` |
| What was removed as contamination, and how much? | `GENOMise_summary.tsv` (columns `reads_removed_*`), `<sample>/read_flow.tsv`, `<sample>/contamination/` |
| Which software and version did what? | `logs/software_versions.tsv` (also in the report) |
| What exactly was the command line? | the report, section “run summary”, and `logs/run_info.tsv` |

The report `GENOMiseONT_report.html` is one self-contained file with the plots embedded. To rebuild it for a finished run (for example after you edited a table):

```bash
GENOMiseONT report -o results/run1
```

`--no-report` on a run switches the automatic report off.

---

## 16. When something goes wrong

| symptom | what to do |
|---|---|
| “unknown option” | `GENOMiseONT <module> --help` shows what that module accepts. Options are per module: for example `--contam-fasta` is a GENOMise option. |
| a tool is not found | `GENOMiseONT check`; then `./install.sh` or `./install.sh --<tool>-path /path/to/tool`; a path in `config/GENOMiseONT.conf` beats the same tool in `PATH` |
| `dorado duplex` crashes (exit 139 = segmentation fault, 137 = killed, often out of memory) | the log is `01_basecalling/logs/dorado_duplex_<barcode>.log`. A crash is retried once with `--batchsize 64`. Set `DORADO_DUPLEX_RETRY_EXTRA` to change that, or `DORADO_DUPLEX_EXTRA="--device cuda:0"` to choose a GPU |
| Flye uses fewer threads than expected | `-t` or `--flye-threads` was not given → Flye uses 12. Run with `--dry-run` and look at the Flye command line |
| the run stopped half way | run the same command again; finished work is skipped |
| a folder failed in a nested run | see its status in `unit_map.tsv` and its log; the other folders are complete; fix and rerun |
| `--contam-taxa` removes nothing | check `contamination/taxa/read_to_taxon.tsv`: are the reads assigned at all? Is the database the right one? Is the taxon spelled as in the NCBI taxonomy (or use its TaxID)? |
| too many reads removed by `--contam-fasta` | raise `--contam-min-mapq`, `--contam-min-identity` or `--contam-min-fraction`; look at `contaminant_summary.tsv`; check that the contaminant FASTA does not contain your own organism |
| BUSCO fails | usually no internet for the lineage download: use `--busco-download-path` with a folder that holds the dataset |
| the report is missing | the run was started with `--no-report`, or it failed before the end: `GENOMiseONT report -o OUTDIR` |

## 17. Writing the command from a sentence: `MakeSyntax`

`GENOMiseONT MakeSyntax "…"` turns a sentence into the complete command line (or the few command lines) that do what you describe. It **prints commands only; it
never runs anything**, and it works **offline** — there is no AI service behind it: it looks for the words people use for the options (typos are tolerated,
`organnel` is understood), reads numbers (`2000`, `2 kb`, `q10`, `10q`, `>= 10`, `10 percent`, `32 threads`) and then checks what every command needs.
**What is missing is asked for**, one question at a time, instead of printing an incomplete command. If you run it in a script (or add `--no-ask`), the open
questions are printed together with the `--answer` options that answer them, and the exit status is 2.
GENOMiseONT contains only some of the modules of the family. A sentence that needs a module this package does not have is answered with the question "Continue with the rest? (yes / no)"; with *yes* the commands of the modules it has are printed, with *no* nothing is printed and the message says which package has the module (ONTanalyzer has all of them).


Example — the sentence says nothing about the organism's genus, the kit, the paths or the BLAST database:

```bash
GENOMiseONT MakeSyntax "fastq input, reads >= 2000 len >= 10q, bacterial remove and assembled organnel, then genome, organism is a oomycete" --no-ask
```
```text
I understood:
  goal                     assembly   ("assembled")
  input kind               fastq   ("fastq")
  minimum quality          Q10   ("10q")
  minimum length           2000 bases   ("2000")
  organelles               assemble first, separately   ("organnel")
  contamination            remove Bacteria   ("bacterial")
  organism                 oomycete   ("oomycete")

I need 5 more answer(s) before I can give you a complete command:
 1. Which genus or species of oomycete? (NCBI name or TaxID - decides which organelle references are downloaded)
      Enter = use the whole group 'Oomycota' (few close references)
 2. Where is the BLAST database (e.g. /db/nt)?  (needed to find the contaminant reads)
 3. Which sequencing kit was used?  (e.g. SQK-NBD114-24, SQK-LSK114; needed to trim adapters / barcodes)
 4. Path of the FASTQ file or folder?
 5. Name of the output folder?

Rerun with the answers, e.g.:
  GENOMiseONT MakeSyntax 'fastq input, reads >= 2000 len >= 10q, bacterial remove and assembled organnel, then genome, organism is a oomycete' --answer organelle_taxon=<...> --answer blast_db=<...> --answer kit=<...> --answer input=<...> --answer outdir=<...>
(or run it in a terminal without --no-ask: it then asks the questions one by one)
```

Give the answers in advance (or answer the questions in the terminal when you do not use `--no-ask`):

```bash
GENOMiseONT MakeSyntax "fastq input, reads >= 2000 len >= 10q, bacterial remove and assembled organnel, then genome, organism is a oomycete" \
    --answer organelle_taxon=Phytophthora \
    --answer blast_db=/db/nt \
    --answer kit=SQK-LSK114 \
    --answer input=/data/run7/fastq \
    --answer outdir=asm_run7
```
```text
I understood:
  goal                     assembly   ("assembled")
  input kind               fastq   ("fastq")
  minimum quality          Q10   ("10q")
  minimum length           2000 bases   ("2000")
  organelles               assemble first, separately   ("organnel")
  contamination            remove Bacteria   ("bacterial")
  organism                 oomycete   ("oomycete")

Run these 2 commands one after the other (same output folder):

  GENOMiseONT cleanreads -i /data/run7/fastq -o asm_run7 --kit SQK-LSK114 --min-len 2000 \
        --min-q 10

  GENOMiseONT GENOMise -o asm_run7 --blast-db /db/nt --contam-taxa Bacteria --assemble-organelles \
        --organelle-taxon Phytophthora --busco-lineage stramenopiles_odb10

What the options do:
  --kit SQK-LSK114                   sequencing kit SQK-LSK114
  --min-len 2000                     keep reads of at least 2000 bases
  --min-q 10                         keep reads with an average quality of at least Q10
  --blast-db /db/nt                  BLAST database /db/nt
  --contam-taxa Bacteria             remove reads that BLAST + MEGAN assign to: Bacteria
  --assemble-organelles              assemble mitochondria / plastids first, remove their reads, then assemble the rest
  --organelle-taxon Phytophthora     download the RefSeq organelle references of Phytophthora
  --busco-lineage stramenopiles_odb10 BUSCO lineage stramenopiles_odb10

Why 2 commands: no workflow of GENOMiseONT covers all these steps. The later commands have no -i: each takes the output of the earlier one
from the same output folder.
Note: BUSCO lineage stramenopiles_odb10 was chosen from the organism (oomycete). Check the name with 'busco --list-datasets' for your BUSCO version, or delete the option to let BUSCO choose (auto-lineage).
Note: no --taxdump: the taxonomy of the contaminant taxa is asked from NCBI online (needs internet). For an offline run add  --taxdump /path/to/taxdump

Before running: 'GENOMiseONT check <module>' tests that the needed programs are installed (GENOMiseONT check cleanreads; GENOMiseONT check GENOMise); add --dry-run to any command to see the plan first.
```

Things to know

* Every command is built only from the options of **this** package; words it does not use are listed under "Words not used", so nothing is silently ignored.
* When no single workflow of the package covers everything the sentence asks for, the output is **several commands for the same output folder**, run one
  after the other; the later ones have no `-i` and take the result of the earlier one.
* `--verify` runs every printed command with `--dry-run` through the real program (needs the programs of the package, nothing is analysed) and stops with status 4
  if one of them is not accepted. `--save FILE` also writes the commands to a shell script. `--quiet` prints only the commands.
* Taught phrases: when it does not know a word you use, `--teach "PHRASE" --means "WHAT"` remembers it for you (`--means` is a list of options of this package, e.g.
  `"--contam-taxa Bacteria"`, or `concept:NAME`); `--phrasebook` lists the taught phrases and the concepts; `--forget "PHRASE"` removes one. Your phrasebook is
  `~/.config/GENOMiseONT/makesyntax_phrases.tsv`; `config/makesyntax_phrases.tsv` in the package folder (create it, same format) is shared with the whole lab.
* Names that come from the organism (the BUSCO lineage, the taxon for the organelle references) are suggestions: check the BUSCO lineage with
  `busco --list-datasets` for the version you installed, or delete the option to let BUSCO choose.
* The explanation under "What the options do" and the notes are part of the output: read them before you run the commands, and run `GENOMiseONT check` for the modules
  used.

---

# Part 2 — Reference

## Modules and workflows

| module | input → output | what it does |
|---|---|---|
| `basecalling` | pod5 folder → `01_basecalling/duplex/*.duplex.bam`, `counts/duplex_counts.tsv` | multiplexing kit: `dorado basecaller --kit-name` → `dorado demux --no-classify` → per barcode: read IDs → `pod5 subset` → `dorado duplex`. Other kits: `dorado duplex` on the whole run. Simplex calls, demux BAMs and pod5 subsets are deleted afterwards (`--keep-intermediate` keeps them). |
| `cleanreads` | duplex BAM/FASTQ → `02_cleanreads/` | remove simplex reads that contributed to duplex reads (`dx:i:-1`) → trim adapters and barcodes (multiplexed: `dorado demux --kit-name` again per barcode; otherwise `dorado trim --sequencing-kit --no-trim-primers`; primers are never trimmed) → porechop → minimum average Q (`--min-q`, 20) → minimum length (`--min-len`, 1000) → GC (0.01–0.99) → rename reads → FASTQ + FASTA. |
| `GENOMise` | FASTA/FASTQ → `<sample>/assembly.fasta` | optional removal of contaminant reads (`--contam-fasta`, `--contam-taxa`) → optional organelle assembly first → Flye with 3 polishing iterations → QUAST, gfastats, Inspector, BUSCO. |

| workflow | starts from | |
|---|---|---|
| `basecalling-cleanreads-GENOMise` (aliases `all`, `genomiseont`) | pod5 folder | the whole pipeline, one assembly per barcode |
| `basecalling-cleanreads` | pod5 folder | stops after the clean reads (= ONT2cleanDuplex) |

`-i` of a workflow is the input of its **first** module. Other chains: run the modules one after the other with the same `-o`.

## Sequencing kits

`--kit NAME` (or `KIT_NAME` in the config) is required for `basecalling` and `cleanreads`. It decides whether the run is multiplexed.

* Barcoded kits (recognized by `NBD`, `RBK`, `RAB`, `16S`, `PCB`, `MAB`, `PBK`, `PBC`, `LWB`, `RLB`, `RPB`, `BCS` in the name) → basecall, demux, duplex per barcode.
* Non-barcoded kits (`LSK`, `RAD`, `ULK`, `DCS`, `PCS`, `RNA`, `APK`, `LRK`, `CS9`) → duplex on the whole run.
* Any other kit: GENOMiseONT asks, or you give `--multiplexed yes|no`.

## Input shapes for `cleanreads`

| input | what is cleaned |
|---|---|
| one `.bam` / `.fastq` / `.fq` (`.gz` ok) | that file, one sample |
| folder with read files | all files of the folder = one sample (e.g. `barcode01/`); loose files in `-i` itself: one sample per file (`--pool`: one sample) |
| folder with sub-folders (any depth) | one analysis per folder (`--flat`: one sample per folder in one run) |

`unclassified*`, `*_fail`, `*_skip` and hidden names are skipped. Directly after `basecalling`, each barcode is cleaned on its own (unclassified is never part of it). A label containing `barcodeNN` gives the FASTA name `BCNN`.

## Nested input folders

A **unit** is any folder, at any depth, that directly holds the input files of the first module. Every unit is analysed on its own and its results go to `OUTDIR/<path below -i>/`. `-n NAME` is the run name; with nested folders each unit is called `NAME_<path with _>`. A single folder (even deep below `-i`) gives flat output in `OUTDIR`. The folders GENOMiseONT itself made in an earlier run (`01_basecalling/duplex`, `02_cleanreads/fastq` …) are not repeated in the new paths, so the output of an earlier run can be used as `-i`.

## Read statistics

The quality of a read is the **error-probability based** one: `Q = −10·log10( mean( 10^(−q/10) ) )` over the bases of the read; the mean Q of a set of reads is calculated the same way over the reads. For every unit a read-statistics funnel is written (`read_statistics.tsv`): reads, bases, mean read length, N50, mean and median read Q after every step of every module that ran (all reads of the barcode → duplex reads → cleanreads steps; GENOMise: input → after removal of contaminant reads → after organelle removal → reads used for the assembly).

## Report

At the end of every run (and with `GENOMiseONT report -o OUTDIR`) `GENOMiseONT_report.html` is written, plus `report_tables/*.tsv` and `report_plots/*.png`. Sections: run summary (command line, version, paths, the settings that differ from the defaults), read statistics, basecalling counts, cleanreads steps and histograms, GENOMise (reads removed per step, assembly statistics, organelles, QC values), software used for which part of the analysis (with versions), paths of all result files. Nested runs get one report per unit plus `combined_report.html`.

## GENOMise output, per sample

| file | content |
|---|---|
| `assembly.fasta`, `assembly_info.txt`, `flye.log` | the Flye assembly (3 polishing iterations; read type `nano-hq`, `--flye-reads nano-raw` for older data; threads `--flye-threads`, else `-t`, else 12) |
| `reads_used_for_assembly.<ext>.gz`, `read_flow.tsv` | the reads that went into Flye, and how many reads/bases/N50/Q were left after each removal step |
| `contamination/` | `--contam-fasta`: `hits.paf`, `contaminant_read_ids.txt`, `contaminant_summary.tsv`. `--contam-taxa`: `taxa/` with BLAST XML, MEGAN `.rma6`, `read_to_taxon.tsv`, `contaminant_read_ids.txt`, `contaminant_taxa.tsv` |
| `organelles/` | with `--assemble-organelles` |
| `qc/` | QUAST, gfastats, Inspector, BUSCO and `qc_summary.tsv` |
| `GENOMise_summary.tsv` (in the output folder) | per sample: status, input files, reads in, reads removed (contaminant FASTA / contaminant taxa / organelles), reads used, contigs, total length, largest contig, N50, circular contigs, mitochondrial and chloroplast contigs |

## Databases

GENOMiseONT installs programs, not databases. `GENOMiseONT check` tells you whether the databases are found.

| database | needed for | how to get it |
|---|---|---|
| Dorado models | basecalling | downloaded by dorado at first use (internet) |
| BUSCO lineage datasets | BUSCO | downloaded by BUSCO at first use; `--busco-download-path DIR` keeps them |
| Organelle references | `--assemble-organelles --organelle-taxon` | fetched from NCBI at run time and cached (`--organelle-cache`); or `--ref-mito` / `--ref-chlo` |
| BLAST database (`nt` or your own) | `--contam-taxa` only | `./install.sh --with-nt DIR` (> 300 GB, resumable), or `update_blastdb.pl --decompress nt`; give it with `--blast-db` or `BLAST_DB` |
| NCBI taxonomy | `--contam-taxa` only | online (Entrez), or offline: unpacked `taxdump.tar.gz` with `--taxdump DIR` |

## Software

The table of programs, what uses them, where `install.sh` gets them and how to point to your own copy is in the README (“Software needed”). Rule for every program: a path you give (`--<tool>-path`, or `<TOOL>_BIN=` in the config) is used and nothing is installed for it; otherwise `install.sh` installs it and writes its path into `config/GENOMiseONT.conf`. A path in the config always beats the same program found in `PATH`.

BLAST+ and MEGAN are only used by `--contam-taxa`; leave them out with `./install.sh --skip-tool blast --skip-megan`.

## Resume, `--force`, `--dry-run`

Finished work is skipped on rerun; `--force` redoes everything; `--dry-run` shows the plan. An interrupted Flye run is resumed.

## Config keys

Every setting of `config/GENOMiseONT.conf` can also be given for one run with `--set KEY=VALUE`. A key that is commented out (`#`) in the example has no default value of its own (the built-in default applies; see the comment).

| key | example / default | meaning |
|---|---|---|
| `THREADS` | `32` | default: all available cores |
| `INCLUDE_FAIL_SKIP` | `1` | also analyse `*_fail` / `*_skip` folders (or --include-fail-skip) |
| `FLAT` | `1` | cleanreads onwards: ONE run, one sample per sub-folder, as before (or --flat); not for basecalling |
| `POOL` | `1` | merge the reads into ONE sample (with --flat: of all folders) (or --pool) |
| `KIT_NAME` | `SQK-NBD114-24` | sequencing / barcoding kit of the run (or --kit on the command line) |
| `MULTIPLEXED` | `auto` | auto = look the kit up (unknown kit -> GENOMiseONT asks); yes / no to force |
| `DORADO_MODEL` | `sup` | 'sup' = automatically chosen super-accuracy model (needs internet the first time, or: `dorado download --model sup`) |
| `DORADO_EXTRA` | `""` | extra options for dorado basecaller / duplex |
| `DORADO_DUPLEX_EXTRA` | `""` | extra options for dorado duplex only, e.g. "--device cuda:0" |
| `DORADO_DUPLEX_RETRY_EXTRA` | `"--batchsize 64"` | after a crash (segmentation fault ...) dorado duplex is run once more with these added; "" = no retry |
| `DORADO_DEMUX_EXTRA` | `""` | extra options for dorado demux |
| `INCLUDE_UNCLASSIFIED` | `0` | 1 = also run duplex on the reads dorado could not assign to a barcode |
| `KEEP_INTERMEDIATE` | `0` | 1 = keep simplex calls, demux BAMs and pod5 subsets (large) |
| `USE_PORECHOP` | `1` | 0 = skip the porechop adapter-cleanup step |
| `MIN_Q` | `20` | minimum mean read quality |
| `MIN_LEN` | `1000` | minimum read length |
| `MIN_GC` | `0.01` | minimum GC fraction |
| `MAX_GC` | `0.99` | maximum GC fraction |
| `CLEAN_POOL` | `1` | loose files of the input folder are ONE sample instead of one sample per file |
| `FLYE_ITERATIONS` | `3` | polishing iterations after assembly (flye -i); or --flye-iterations |
| `FLYE_META` | `0` | 1 = metagenome mode (flye --meta); or --meta on the command line |
| `FLYE_THREADS` | `12` | default: your -t / THREADS if you set one, otherwise 12; or --flye-threads |
| `FLYE_READ_TYPE` | `nano-hq` | nano-hq (duplex / Q20+ reads) / nano-raw / nano-corr |
| `FLYE_CLEAN_INPUT` | `fastq` | what the assembly reads after cleanreads: fastq or fasta (both hold all clean reads) |
| `FLYE_PER_FILE` | `1` | every file of a folder is assembled on its own instead of all files together |
| `FLYE_EXTRA` | `""` | any extra flye options |
| `CONTAM_FASTA` | `/path/contaminants.fasta` | or --contam-fasta |
| `CONTAM_MIN_MAPQ` | `20` | a hit counts when its mapping quality is >= this               (--contam-min-mapq) |
| `CONTAM_MIN_IDENTITY` | `0.85` | ... and matches / alignment length >= this; 0 = no identity filter, minimap2 then runs without -c (faster) |
| `CONTAM_MIN_FRACTION` | `0.5` | a read is removed when the hits cover >= this fraction of it   (--contam-min-fraction) |
| `KEEP_CONTAM_READS` | `1` | also save the removed reads in &lt;sample&gt;/contamination/        (--keep-contam-reads) |
| `CONTAM_TAXA` | `"Bacteria,Homo sapiens,9606"` | or --contam-taxa |
| `CONTAM_TAXDUMP` | `/path/taxdump` | unpacked taxdump.tar.gz (nodes.dmp, names.dmp): no internet needed; or --taxdump |
| `ASSEMBLE_ORGANELLES` | `1` | or --assemble-organelles; needs ORGANELLE_TAXON and/or REF_MITO / REF_CHLO (they can be combined) |
| `ORGANELLE_TAXON` | `"Zea mays"` | NCBI RefSeq organelle genomes of this taxon (name or TaxID) are downloaded (a higher rank is used when it has none) |
| `REF_MITO` | `/path/to/mito.fasta` | your own references (--ref-mito / --ref-chlo); the assembly is compared with them afterwards |
| `REF_CHLO` | `/path/to/chloroplast.fasta` |  |
| `ORGANELLE_MAX_REFS` | `20` | most genomes downloaded per organelle type |
| `ORGANELLE_CACHE` | `/path/to/cache` | default: <output>/organelle_references |
| `ORGANELLE_BAIT_MIN_FRAC` | `0.5` | a read is bait when this fraction of it aligns to a reference ... |
| `ORGANELLE_BAIT_MIN_ALN` | `1000` | ... with at least this many aligned bases |
| `ORGANELLE_EXCLUDE_MIN_FRAC` | `0.9` | a read leaves the genome data set when this fraction of it aligns to the assembled organelles ... |
| `ORGANELLE_EXCLUDE_MIN_IDENT` | `0.9` | ... with at least this identity (partly matching reads - NUMTs / NUPTs - stay) |
| `GENOMISE_QUAST` | `1` | --skip-quast |
| `GENOMISE_GFASTATS` | `1` | --skip-gfastats |
| `GENOMISE_INSPECTOR` | `1` | --skip-inspector |
| `GENOMISE_BUSCO` | `1` | --skip-busco |
| `QUAST_REFERENCE` | `/path/ref.fasta` | optional reference for QUAST (--reference) |
| `BUSCO_LINEAGE` | `fungi_odb10` | a BUSCO dataset name (--busco-lineage); empty = BUSCO --auto-lineage |
| `BUSCO_DOWNLOAD_PATH` | `/path/busco_downloads` | where BUSCO keeps its datasets (--busco-download-path); downloaded at first use |
| `BLAST_DB` | `/db/nt` | BLAST database for `--contam-taxa` (or `--blast-db`) |
| `BLAST_THREADS` | `4` | blastn threads (or `--blast-threads`) |
| `BLAST_EVALUE` | `10e-30` | e-value cut-off of the BLAST search |
| `BLAST_MAX_TARGET_SEQS` | `10` | hits kept per read |
| `BLAST_EXTRA` | `""` | extra blastn options |

Program locations (`DORADO_BIN`, `SAMTOOLS_BIN`, `NANOFILT_BIN`, `PORECHOP_BIN`, `FLYE_BIN`, `MINIMAP2_BIN`, `SEQKIT_BIN`, `QUAST_BIN`, `GFASTATS_BIN`, `INSPECTOR_BIN`, `BUSCO_BIN`, `BLASTN_BIN`, `BLASTDBCMD_BIN`, `MEGAN_DIR`, `ENV_BIN`, `BUSCO_ENV_BIN`) are written into the config by `install.sh`; set them by hand to use your own copy.


# Part 3 — Complete option reference (the full text of every help page)

This is the complete, detailed text of every help page of version 1.0.1 (the output of `GENOMiseONT --help-all` with the full wording), page by page. The `--help` pages of the program may be shorter than this; whatever they leave out is here.

## Main page — `GENOMiseONT --help`

```text
GENOMiseONT 1.0.1 - nanopore pod5 data -> duplex reads -> clean reads -> genome assembly (Flye) with quality reports

USAGE
  GENOMiseONT <module|workflow> -i INPUT -o OUTDIR [options]
  GENOMiseONT <module|workflow> --help        the options of that part only (see below)

MODULES (each can be run on its own)
  basecalling   pod5 folder -> duplex BAM per barcode (or for the whole run) + duplex count table
  cleanreads    duplex BAM/FASTQ -> clean FASTQ + FASTA + report of the reads left after every step
  GENOMise      FASTA/FASTQ -> removal of contaminant reads (minimap2 / BLAST + MEGAN) -> organelles -> Flye assembly -> QC

WORKFLOWS (modules chained; the output of one is the input of the next)
    basecalling-cleanreads-GENOMise    pod5 folder -> duplex BAMs -> clean reads -> one assembly per barcode      ('all' is an alias)
    basecalling-cleanreads                  pod5 folder -> duplex BAMs -> clean reads (stops before the assembly)
  Run one as:  GENOMiseONT basecalling-cleanreads-GENOMise -i POD5_DIR -o OUTDIR --kit KIT        (-i = input of the FIRST module)
  Other combinations: run the modules one after the other with the same -o (a module without -i reads the previous module's output).
  Several kinds of nanopore analyses (BLAST + MEGAN, phylogenetic trees ...) are in the multi-purpose package ONTanalyzer;
  all packages: https://github.com/ONT-sequence-analyses

HELP FOR ONE PART  (lists only the options that part understands, plus the options every part understands)
  GENOMiseONT basecalling --help             GENOMiseONT basecalling-cleanreads-GENOMise --help
  GENOMiseONT cleanreads --help              GENOMiseONT basecalling-cleanreads --help
  GENOMiseONT GENOMise --help
  GENOMiseONT --help-all                     every page one after the other

OTHER COMMANDS
  check [module|workflow]   verify tools, GPU, databases    (default: everything)
  report -o OUTDIR          rebuild the HTML report(s) of a finished run   (a report is written automatically at the end of every run)
  workflows                 list the workflows
  version

OPTIONS EVERY MODULE AND WORKFLOW UNDERSTANDS
  -i, --input PATH      input of the first module (what it must be: see the page of the module)
  -o, --outdir DIR      output folder
  -n, --name NAME       run name used in file names (default: name of the output folder)
  -c, --config FILE     config file (default: ./GENOMiseONT.conf, ~/.config/GENOMiseONT/GENOMiseONT.conf, <bundle>/config/GENOMiseONT.conf)
  -t, --threads N       threads
  --set KEY=VALUE       override any config setting for this run
  --no-report | --force | --dry-run
  -h, --help            help (this page, or the page of the module / workflow it follows)     --option=value is accepted everywhere

EXAMPLES
  GENOMiseONT check
  GENOMiseONT basecalling-cleanreads-GENOMise -i /data/run1/pod5 -o /data/results/run1 --kit SQK-NBD114-24 --busco-lineage fungi_odb10
  GENOMiseONT basecalling -i /data/run1/pod5 -o /data/results/run1 --kit SQK-LSK114
  GENOMiseONT cleanreads -i /data/run1/duplex_bams -o /data/results/run1 --kit SQK-NBD114-24
  GENOMiseONT GENOMise -i /data/clean_reads.fastq -o /data/asm --contam-fasta contaminants.fasta --assemble-organelles --organelle-taxon Viridiplantae
  GENOMiseONT report -o /data/results/run1
```

## `GENOMiseONT basecalling --help`

```text
GENOMiseONT 1.0.1 - basecalling

USAGE
  GENOMiseONT basecalling -i INPUT -o OUTDIR [options]
  GENOMiseONT basecalling --help

WHAT IT DOES
  pod5 folder -> duplex BAM per barcode (or for the whole run) + duplex count table
    multiplexing kit : dorado basecaller --kit-name -> dorado demux -> pod5 subset per barcode -> dorado duplex
    other kits       : dorado duplex on the whole run

GENERAL OPTIONS (every module and workflow understands them)
  -i, --input PATH      input of the first module (basecalling)   (also: --pod5)
                          a pod5 folder, or a parent folder: every folder (any depth) that holds .pod5 files is analysed on its own
  -o, --outdir DIR      output folder; creates in it: 01_basecalling logs
  -n, --name NAME       run name used in file names (default: name of the output folder; nested folders: NAME_<folder path>)
  -c, --config FILE     config file (default: ./GENOMiseONT.conf, ~/.config/GENOMiseONT/GENOMiseONT.conf, <bundle>/config/GENOMiseONT.conf)
  -t, --threads N       threads (default: all cores)
  --set KEY=VALUE       override any config setting for this run (one KEY=VALUE per --set), e.g. --set FLYE_CLEAN_INPUT=fasta
  --no-report           do not write the HTML report at the end
  --force               redo work even if outputs already exist
  --dry-run             show what would be run, change nothing
  -h, --help            this page            (--option=value is accepted everywhere)

NESTED INPUT FOLDERS
  Give a folder with sub-folders and EVERY folder (any depth) that directly holds .pod5 files is analysed on its own. Its results
  go to OUTDIR/<path below -i>/; every result folder holds input_path.txt and OUTDIR/unit_map.tsv lists input folder -> result
  folder -> status. A failing folder does not stop the others (exit status 1); rerun to resume. OUTDIR also gets
  combined_read_statistics.tsv and combined_report.html over all folders.
  --include-fail-skip   also analyse folders called *_fail / *_skip (left out by default, like hidden folders)
  (--flat and --pool are not available when the run starts with basecalling: every folder that holds .pod5 files is analysed
   on its own. They work from cleanreads on, e.g. GENOMiseONT cleanreads --help)

BASECALLING OPTIONS
  --kit NAME            sequencing kit, e.g. SQK-NBD114-24 (or KIT_NAME in the config). Required: it decides whether the run is
                        multiplexed (barcoded)
  --multiplexed yes|no  override the kit lookup. A kit that is not in the built-in list makes GENOMiseONT ask.
  --model NAME          dorado model: sup (default), hac, fast, or a path to a model
  --keep-intermediate   keep the simplex calls, demux BAMs and pod5 subsets
  --include-unclassified  also run duplex on the unclassified reads
  More (config file or --set KEY=VALUE): DORADO_EXTRA, DORADO_DUPLEX_EXTRA, DORADO_DEMUX_EXTRA = extra dorado options

EXAMPLES
  GENOMiseONT basecalling -i /data/run1/pod5 -o /data/results/run1 --kit SQK-NBD114-24
  GENOMiseONT basecalling -i /data/run1/pod5 -o /data/results/run1 --kit SQK-LSK114 --model hac
```

## `GENOMiseONT cleanreads --help`

```text
GENOMiseONT 1.0.1 - cleanreads

USAGE
  GENOMiseONT cleanreads -i INPUT -o OUTDIR [options]
  GENOMiseONT cleanreads --help

WHAT IT DOES
  duplex BAM/FASTQ -> clean FASTQ + FASTA + a report of the reads left after every step
    remove simplex reads that contributed to duplex reads -> dorado demux again (multiplexed) or dorado trim --no-trim-primers
    (not multiplexed) -> porechop -> NanoFilt (average Q, length, GC) -> rename the reads

GENERAL OPTIONS (every module and workflow understands them)
  -i, --input PATH      input of the first module (cleanreads)   (also: --bam --fastq)
                          one BAM/FASTQ file (= 1 sample); or a folder with BAM/FASTQ files (1 sample per file; a nested folder
                          with files = 1 sample). unclassified*, *_fail and *_skip are left out
                        Without -i a module takes the output of the previous module from -o OUTDIR (see: GENOMiseONT --help).
  -o, --outdir DIR      output folder; creates in it: 02_cleanreads logs
  -n, --name NAME       run name used in file names (default: name of the output folder; nested folders: NAME_<folder path>)
  -c, --config FILE     config file (default: ./GENOMiseONT.conf, ~/.config/GENOMiseONT/GENOMiseONT.conf, <bundle>/config/GENOMiseONT.conf)
  -t, --threads N       threads (default: all cores)
  --set KEY=VALUE       override any config setting for this run (one KEY=VALUE per --set), e.g. --set FLYE_CLEAN_INPUT=fasta
  --no-report           do not write the HTML report at the end
  --force               redo work even if outputs already exist
  --dry-run             show what would be run, change nothing
  -h, --help            this page            (--option=value is accepted everywhere)

NESTED INPUT FOLDERS
  Give a folder with sub-folders and EVERY folder (any depth) that directly holds the input files is analysed on its own. Its
  results go to OUTDIR/<path below -i>/; every result folder holds input_path.txt and OUTDIR/unit_map.tsv lists input folder ->
  result folder -> status. A failing folder does not stop the others (exit status 1); rerun to resume. OUTDIR also gets
  combined_read_statistics.tsv and combined_report.html over all folders. --flat gives the old behaviour (one run).
  --flat                no splitting of a nested input folder: ONE run, results together in OUTDIR (a folder with sub-folders =
                        one sample per sub-folder; GENOMise: one assembly per sub-folder)
  --pool                merge the reads of the files into ONE sample (with --flat: the reads of all folders)
  --include-fail-skip   also analyse folders called *_fail / *_skip (left out by default, like hidden folders)

CLEANREADS OPTIONS
  --kit NAME            sequencing kit, e.g. SQK-NBD114-24 (or KIT_NAME in the config). Required: it decides whether the run is
                        multiplexed (barcoded)
  --multiplexed yes|no  override the kit lookup. A kit that is not in the built-in list makes GENOMiseONT ask.
  --min-q N             minimum average read Q (default 20)       Q of a read = error-probability based, never an arithmetic mean
  --min-len N           minimum read length (default 1000)
  More (config file or --set KEY=VALUE): USE_PORECHOP=0 (skip porechop), MIN_GC, MAX_GC (default 0.01 / 0.99)

EXAMPLES
  GENOMiseONT cleanreads -i /data/run1/duplex_bams -o /data/results/run1 --kit SQK-NBD114-24
  GENOMiseONT cleanreads -i /data/run1/duplex_bams -o /data/results/run1 --kit SQK-NBD114-24 --min-q 18 --min-len 500
```

## `GENOMiseONT GENOMise --help`

```text
GENOMiseONT 1.0.1 - GENOMise

USAGE
  GENOMiseONT GENOMise -i INPUT -o OUTDIR [options]
  GENOMiseONT GENOMise --help

WHAT IT DOES
  FASTA/FASTQ -> removal of contaminant reads (optional) -> organelle assembly (optional) -> genome assembly with Flye
  (+ polishing) -> assembly quality reports (QUAST, gfastats, Inspector, BUSCO)

GENERAL OPTIONS (every module and workflow understands them)
  -i, --input PATH      input of the first module (GENOMise)   (also: --fasta --fastq)
                          one FASTA/FASTQ file; or a folder of them (assembled together, or one by one with --flye-per-file)
                        Without -i a module takes the output of the previous module from -o OUTDIR (see: GENOMiseONT --help).
  -o, --outdir DIR      output folder: the assemblies are written directly into it (<outdir>/<sample>/); in a chain they go to
                        <outdir>/03_GENOMise. Without -o: ./GENOMise_out (./metaGENOMise_out with --meta)
  -n, --name NAME       run name used in file names (default: name of the output folder; nested folders: NAME_<folder path>)
  -c, --config FILE     config file (default: ./GENOMiseONT.conf, ~/.config/GENOMiseONT/GENOMiseONT.conf, <bundle>/config/GENOMiseONT.conf)
  -t, --threads N       threads (default: all cores)
  --set KEY=VALUE       override any config setting for this run (one KEY=VALUE per --set), e.g. --set FLYE_CLEAN_INPUT=fasta
  --no-report           do not write the HTML report at the end
  --force               redo work even if outputs already exist
  --dry-run             show what would be run, change nothing
  -h, --help            this page            (--option=value is accepted everywhere)

NESTED INPUT FOLDERS
  Give a folder with sub-folders and EVERY folder (any depth) that directly holds the input files is analysed on its own. Its
  results go to OUTDIR/<path below -i>/; every result folder holds input_path.txt and OUTDIR/unit_map.tsv lists input folder ->
  result folder -> status. A failing folder does not stop the others (exit status 1); rerun to resume. OUTDIR also gets
  combined_read_statistics.tsv and combined_report.html over all folders. --flat gives the old behaviour (one run).
  --flat                no splitting of a nested input folder: ONE run, results together in OUTDIR (a folder with sub-folders =
                        one sample per sub-folder; GENOMise: one assembly per sub-folder)
  --pool                merge the reads of the files into ONE sample (with --flat: the reads of all folders)
  --include-fail-skip   also analyse folders called *_fail / *_skip (left out by default, like hidden folders)

GENOMISE OPTIONS
  Assembly (Flye):
    --flye-reads nano-hq (default) | nano-raw | nano-corr          --flye-iterations N   polishing iterations (default 3)
    --meta                metagenome mode of Flye (default off)    --flye-threads N      (default: -t if given, else 12)
    --flye-per-file       every file of a folder is assembled on its own instead of all together
    Extra Flye options: --set FLYE_EXTRA="--genome-size 100m --asm-coverage 40"       (-t / --flye-threads also drive minimap2,
    QUAST, Inspector and BUSCO)
  Removal of contaminant reads before the assembly (two ways, they can be combined; order: FASTA, taxa, organelles):
    --contam-fasta FILE   FASTA with the contaminant genomes: minimap2 -x map-ont, a read is removed if the hits (MAPQ and identity
                          as below) cover >= 50 % of it. Needs minimap2 and seqkit. The IDs of the removed reads and a table per
                          contaminant sequence are written to <sample>/contamination/
      --contam-min-mapq N       minimum mapping quality of a hit (default 20)
      --contam-min-identity F   minimum identity = matches / alignment length (default 0.85; 0 = no identity filter, then minimap2
                                runs without -c, which is faster)
      --contam-min-fraction F   fraction of the read that the hits must cover (default 0.5)
      --keep-contam-reads       also save the removed reads (<sample>/contamination/contaminant_reads.<fastq|fasta>.gz)
    --contam-taxa LIST    contaminant taxa, names or TaxIDs separated by commas, e.g. "Bacteria,Homo sapiens,9606": blastn of EVERY
                          read against --blast-db (slow!), MEGAN assignment (long-read LCA); reads assigned to one of the taxa or to
                          anything below them are removed (reads MEGAN assigns higher up, e.g. 'cellular organisms', stay).
                          Needs --blast-db, MEGAN_DIR (config) and the NCBI taxonomy: online (Entrez) or --taxdump DIR
      --taxdump DIR             NCBI taxonomy dump (unpacked taxdump.tar.gz: nodes.dmp, names.dmp): no internet needed
      --blast-db PATH, --blast-threads N   the BLAST database and blastn threads used by --contam-taxa
  Organelles first (mitochondrion / plastid):
    --assemble-organelles    assemble the organelles first (sub-folder organelles/), remove their reads, assemble the rest.
                             Needs references: --organelle-taxon and/or --ref-mito / --ref-chlo
    --organelle-taxon X      NCBI taxon (name or TaxID): download the RefSeq organelle genomes of that taxon as references
    --ref-mito FILE / --ref-chlo FILE   your own mitochondrial / chloroplast reference (can be combined with --organelle-taxon);
                             the assembled organelle is compared with it afterwards
    --organelle-max-refs N   most references downloaded per organelle type (default 20)
    --organelle-cache DIR    where the downloaded references are kept (default: <output>/organelle_references)
  Assembly quality (QUAST, gfastats, Inspector, BUSCO):
    --busco-lineage NAME     BUSCO dataset, the full name, e.g. fungi_odb10 or stramenopiles_odb10; without it BUSCO runs --auto-lineage
    --busco-download-path DIR   where BUSCO keeps its datasets          --reference FILE    reference for QUAST
    --skip-quast  --skip-gfastats  --skip-inspector  --skip-busco

EXAMPLES
  GENOMiseONT GENOMise -i clean.fastq.gz -o asm --busco-lineage fungi_odb10
  GENOMiseONT GENOMise -i clean.fastq.gz -o asm --contam-fasta bacteria_and_human.fasta --assemble-organelles --organelle-taxon Viridiplantae
  GENOMiseONT GENOMise -i clean.fastq.gz -o asm --contam-taxa "Bacteria,Homo sapiens" --blast-db /db/nt --taxdump /db/taxdump
  GENOMiseONT GENOMise -i clean.fastq.gz -o asm --flye-threads 64 --set FLYE_EXTRA="--genome-size 100m --asm-coverage 40"
```

## `GENOMiseONT basecalling-cleanreads-GENOMise --help`

```text
GENOMiseONT 1.0.1 - workflow basecalling-cleanreads-GENOMise
(alias: all, GENOMiseONT)

USAGE
  GENOMiseONT basecalling-cleanreads-GENOMise -i INPUT -o OUTDIR [options]
  GENOMiseONT basecalling-cleanreads-GENOMise --help

WHAT IT DOES
  the modules run one after the other, the output of one is the input of the next:  basecalling -> cleanreads -> GENOMise
  [basecalling]
  pod5 folder -> duplex BAM per barcode (or for the whole run) + duplex count table
    multiplexing kit : dorado basecaller --kit-name -> dorado demux -> pod5 subset per barcode -> dorado duplex
    other kits       : dorado duplex on the whole run
  [cleanreads]
  duplex BAM/FASTQ -> clean FASTQ + FASTA + a report of the reads left after every step
    remove simplex reads that contributed to duplex reads -> dorado demux again (multiplexed) or dorado trim --no-trim-primers
    (not multiplexed) -> porechop -> NanoFilt (average Q, length, GC) -> rename the reads
  [GENOMise]
  FASTA/FASTQ -> removal of contaminant reads (optional) -> organelle assembly (optional) -> genome assembly with Flye
  (+ polishing) -> assembly quality reports (QUAST, gfastats, Inspector, BUSCO)

GENERAL OPTIONS (every module and workflow understands them)
  -i, --input PATH      input of the first module (basecalling)   (also: --pod5)
                          a pod5 folder, or a parent folder: every folder (any depth) that holds .pod5 files is analysed on its own
  -o, --outdir DIR      output folder; creates in it: 01_basecalling 02_cleanreads 03_GENOMise logs
  -n, --name NAME       run name used in file names (default: name of the output folder; nested folders: NAME_<folder path>)
  -c, --config FILE     config file (default: ./GENOMiseONT.conf, ~/.config/GENOMiseONT/GENOMiseONT.conf, <bundle>/config/GENOMiseONT.conf)
  -t, --threads N       threads (default: all cores)
  --set KEY=VALUE       override any config setting for this run (one KEY=VALUE per --set), e.g. --set FLYE_CLEAN_INPUT=fasta
  --no-report           do not write the HTML report at the end
  --force               redo work even if outputs already exist
  --dry-run             show what would be run, change nothing
  -h, --help            this page            (--option=value is accepted everywhere)

NESTED INPUT FOLDERS
  Give a folder with sub-folders and EVERY folder (any depth) that directly holds .pod5 files is analysed on its own. Its results
  go to OUTDIR/<path below -i>/; every result folder holds input_path.txt and OUTDIR/unit_map.tsv lists input folder -> result
  folder -> status. A failing folder does not stop the others (exit status 1); rerun to resume. OUTDIR also gets
  combined_read_statistics.tsv and combined_report.html over all folders.
  --include-fail-skip   also analyse folders called *_fail / *_skip (left out by default, like hidden folders)
  (--flat and --pool are not available when the run starts with basecalling: every folder that holds .pod5 files is analysed
   on its own. They work from cleanreads on, e.g. GENOMiseONT cleanreads --help)

BASECALLING OPTIONS
  --kit NAME            sequencing kit, e.g. SQK-NBD114-24 (or KIT_NAME in the config). Required: it decides whether the run is
                        multiplexed (barcoded)
  --multiplexed yes|no  override the kit lookup. A kit that is not in the built-in list makes GENOMiseONT ask.
  --model NAME          dorado model: sup (default), hac, fast, or a path to a model
  --keep-intermediate   keep the simplex calls, demux BAMs and pod5 subsets
  --include-unclassified  also run duplex on the unclassified reads
  More (config file or --set KEY=VALUE): DORADO_EXTRA, DORADO_DUPLEX_EXTRA, DORADO_DEMUX_EXTRA = extra dorado options

CLEANREADS OPTIONS (the kit options above apply here as well)
  --min-q N             minimum average read Q (default 20)       Q of a read = error-probability based, never an arithmetic mean
  --min-len N           minimum read length (default 1000)
  More (config file or --set KEY=VALUE): USE_PORECHOP=0 (skip porechop), MIN_GC, MAX_GC (default 0.01 / 0.99)

GENOMISE OPTIONS
  Assembly (Flye):
    --flye-reads nano-hq (default) | nano-raw | nano-corr          --flye-iterations N   polishing iterations (default 3)
    --meta                metagenome mode of Flye (default off)    --flye-threads N      (default: -t if given, else 12)
    --flye-per-file       every file of a folder is assembled on its own instead of all together
    Extra Flye options: --set FLYE_EXTRA="--genome-size 100m --asm-coverage 40"       (-t / --flye-threads also drive minimap2,
    QUAST, Inspector and BUSCO)
  Removal of contaminant reads before the assembly (two ways, they can be combined; order: FASTA, taxa, organelles):
    --contam-fasta FILE   FASTA with the contaminant genomes: minimap2 -x map-ont, a read is removed if the hits (MAPQ and identity
                          as below) cover >= 50 % of it. Needs minimap2 and seqkit. The IDs of the removed reads and a table per
                          contaminant sequence are written to <sample>/contamination/
      --contam-min-mapq N       minimum mapping quality of a hit (default 20)
      --contam-min-identity F   minimum identity = matches / alignment length (default 0.85; 0 = no identity filter, then minimap2
                                runs without -c, which is faster)
      --contam-min-fraction F   fraction of the read that the hits must cover (default 0.5)
      --keep-contam-reads       also save the removed reads (<sample>/contamination/contaminant_reads.<fastq|fasta>.gz)
    --contam-taxa LIST    contaminant taxa, names or TaxIDs separated by commas, e.g. "Bacteria,Homo sapiens,9606": blastn of EVERY
                          read against --blast-db (slow!), MEGAN assignment (long-read LCA); reads assigned to one of the taxa or to
                          anything below them are removed (reads MEGAN assigns higher up, e.g. 'cellular organisms', stay).
                          Needs --blast-db, MEGAN_DIR (config) and the NCBI taxonomy: online (Entrez) or --taxdump DIR
      --taxdump DIR             NCBI taxonomy dump (unpacked taxdump.tar.gz: nodes.dmp, names.dmp): no internet needed
      --blast-db PATH, --blast-threads N   the BLAST database and blastn threads used by --contam-taxa
  Organelles first (mitochondrion / plastid):
    --assemble-organelles    assemble the organelles first (sub-folder organelles/), remove their reads, assemble the rest.
                             Needs references: --organelle-taxon and/or --ref-mito / --ref-chlo
    --organelle-taxon X      NCBI taxon (name or TaxID): download the RefSeq organelle genomes of that taxon as references
    --ref-mito FILE / --ref-chlo FILE   your own mitochondrial / chloroplast reference (can be combined with --organelle-taxon);
                             the assembled organelle is compared with it afterwards
    --organelle-max-refs N   most references downloaded per organelle type (default 20)
    --organelle-cache DIR    where the downloaded references are kept (default: <output>/organelle_references)
  Assembly quality (QUAST, gfastats, Inspector, BUSCO):
    --busco-lineage NAME     BUSCO dataset, the full name, e.g. fungi_odb10 or stramenopiles_odb10; without it BUSCO runs --auto-lineage
    --busco-download-path DIR   where BUSCO keeps its datasets          --reference FILE    reference for QUAST
    --skip-quast  --skip-gfastats  --skip-inspector  --skip-busco

EXAMPLES
  GENOMiseONT basecalling-cleanreads-GENOMise -i /data/run1/pod5 -o /data/results/run1 --kit SQK-NBD114-24 --busco-lineage fungi_odb10
```

## `GENOMiseONT basecalling-cleanreads --help`

```text
GENOMiseONT 1.0.1 - workflow basecalling-cleanreads

USAGE
  GENOMiseONT basecalling-cleanreads -i INPUT -o OUTDIR [options]
  GENOMiseONT basecalling-cleanreads --help

WHAT IT DOES
  the modules run one after the other, the output of one is the input of the next:  basecalling -> cleanreads
  [basecalling]
  pod5 folder -> duplex BAM per barcode (or for the whole run) + duplex count table
    multiplexing kit : dorado basecaller --kit-name -> dorado demux -> pod5 subset per barcode -> dorado duplex
    other kits       : dorado duplex on the whole run
  [cleanreads]
  duplex BAM/FASTQ -> clean FASTQ + FASTA + a report of the reads left after every step
    remove simplex reads that contributed to duplex reads -> dorado demux again (multiplexed) or dorado trim --no-trim-primers
    (not multiplexed) -> porechop -> NanoFilt (average Q, length, GC) -> rename the reads

GENERAL OPTIONS (every module and workflow understands them)
  -i, --input PATH      input of the first module (basecalling)   (also: --pod5)
                          a pod5 folder, or a parent folder: every folder (any depth) that holds .pod5 files is analysed on its own
  -o, --outdir DIR      output folder; creates in it: 01_basecalling 02_cleanreads logs
  -n, --name NAME       run name used in file names (default: name of the output folder; nested folders: NAME_<folder path>)
  -c, --config FILE     config file (default: ./GENOMiseONT.conf, ~/.config/GENOMiseONT/GENOMiseONT.conf, <bundle>/config/GENOMiseONT.conf)
  -t, --threads N       threads (default: all cores)
  --set KEY=VALUE       override any config setting for this run (one KEY=VALUE per --set), e.g. --set FLYE_CLEAN_INPUT=fasta
  --no-report           do not write the HTML report at the end
  --force               redo work even if outputs already exist
  --dry-run             show what would be run, change nothing
  -h, --help            this page            (--option=value is accepted everywhere)

NESTED INPUT FOLDERS
  Give a folder with sub-folders and EVERY folder (any depth) that directly holds .pod5 files is analysed on its own. Its results
  go to OUTDIR/<path below -i>/; every result folder holds input_path.txt and OUTDIR/unit_map.tsv lists input folder -> result
  folder -> status. A failing folder does not stop the others (exit status 1); rerun to resume. OUTDIR also gets
  combined_read_statistics.tsv and combined_report.html over all folders.
  --include-fail-skip   also analyse folders called *_fail / *_skip (left out by default, like hidden folders)
  (--flat and --pool are not available when the run starts with basecalling: every folder that holds .pod5 files is analysed
   on its own. They work from cleanreads on, e.g. GENOMiseONT cleanreads --help)

BASECALLING OPTIONS
  --kit NAME            sequencing kit, e.g. SQK-NBD114-24 (or KIT_NAME in the config). Required: it decides whether the run is
                        multiplexed (barcoded)
  --multiplexed yes|no  override the kit lookup. A kit that is not in the built-in list makes GENOMiseONT ask.
  --model NAME          dorado model: sup (default), hac, fast, or a path to a model
  --keep-intermediate   keep the simplex calls, demux BAMs and pod5 subsets
  --include-unclassified  also run duplex on the unclassified reads
  More (config file or --set KEY=VALUE): DORADO_EXTRA, DORADO_DUPLEX_EXTRA, DORADO_DEMUX_EXTRA = extra dorado options

CLEANREADS OPTIONS (the kit options above apply here as well)
  --min-q N             minimum average read Q (default 20)       Q of a read = error-probability based, never an arithmetic mean
  --min-len N           minimum read length (default 1000)
  More (config file or --set KEY=VALUE): USE_PORECHOP=0 (skip porechop), MIN_GC, MAX_GC (default 0.01 / 0.99)

EXAMPLES
  GENOMiseONT basecalling-cleanreads -i /data/run1/pod5 -o /data/results/run1 --kit SQK-NBD114-24
```

## `GENOMiseONT MakeSyntax --help`

```text
GENOMiseONT MakeSyntax - write the complete command line(s) from a sentence

USAGE
  GENOMiseONT MakeSyntax "what you want to do" [options]

EXAMPLES
  GENOMiseONT MakeSyntax "fastq input, reads >= 2000 len >= 10q, bacterial remove and assembled organnel, then genome, organism is a oomycete"

What is missing is ASKED (one question at a time in a terminal); in a script the open questions are printed instead.
Only commands are printed - nothing is run.

OPTIONS
  --answer KEY=VALUE   answer a question in advance (the key is printed with every question); repeatable
  --ask                always ask on standard input (for pipes and tests)
  --no-ask             never ask: print the open questions and exit with status 2
  --quiet              print only the command(s)
  --save FILE          also write the command(s) to a shell script
  --verify             test every command with --dry-run (needs the tools of the package; nothing is run)
  --teach "PHRASE" --means "WHAT"   teach a phrase: WHAT = options of this package (e.g. "--contam-taxa Bacteria")
                                     or concept:NAME (a synonym of a built-in concept, e.g. concept:contam_cue)
  --forget "PHRASE"    remove a taught phrase
  --phrasebook         list the taught phrases and the concepts that can be taught
  -h, --help           this page

Exit status: 0 = commands printed | 2 = questions are open | 3 = not possible / nothing understood

Phrasebook: /tmp/msdocrfopvm1x/.config/GENOMiseONT/makesyntax_phrases.tsv  (yours)   and  config/makesyntax_phrases.tsv in the package (shared with the lab).
Words it did not use are listed, and written to makesyntax_unrecognised.log next to your phrasebook - teach them with --teach.
```
