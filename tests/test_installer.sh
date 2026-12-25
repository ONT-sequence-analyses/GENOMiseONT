#!/usr/bin/env bash
# Tests of install.sh with a stand-in conda (mamba) and stand-in tools: no network, nothing is downloaded or built.
# Checks the choice "your executable / conda / skip", the config file, the BUSCO environment of its own, the install record and --dry-run.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; SRC="$HERE/.."
T=$(mktemp -d); trap '[ -n "${KEEP:-}" ] || rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/own"
for t in samtools minimap2 flye; do printf '#!/usr/bin/env bash\necho "%s own 1.0"\n' $t > "$T/own/$t"; chmod +x "$T/own/$t"; done
mkdir -p "$T/ownblast"; for t in blastn blastdbcmd update_blastdb.pl; do printf '#!/usr/bin/env bash\necho %s\n' $t > "$T/ownblast/$t"; chmod +x "$T/ownblast/$t"; done
cat > "$T/bin/mamba" <<STUB
#!/usr/bin/env bash
echo "mamba \$*" >> $T/calls.log
if [ "\$1" = env ] && { [ "\$2" = create ] || [ "\$2" = update ]; }; then
  [ -n "\${STUB_FAIL:-}" ] && { echo "stub: solver failed" >&2; exit 1; }
  [ -n "\${STUB_FAIL_BUSCO:-}" ] && grep -q busco "\${@: -1}" && { echo "stub: busco solver failed" >&2; exit 1; }
  while [ \$# -gt 0 ]; do case "\$1" in -p) d="\$2";; -n) d="$T/named_\$2";; -f) y="\$2";; esac; shift; done
  mkdir -p "\$d/bin"; cp "\$y" "$T/yaml.\$(basename "\$d")"
  printf '#!/usr/bin/env bash\nif [ "\$1" = -m ] && [ "\$2" = pip ]; then touch "\$(dirname "\$0")/pod5"; chmod +x "\$(dirname "\$0")/pod5"; fi\n' > "\$d/bin/python"; chmod +x "\$d/bin/python"
  for pkg in \$(grep -oE '^  - [A-Za-z0-9_.-]+' "\$y" | awk '{print \$2}'); do
    case "\$pkg" in python) continue;; blast) names="blastn blastdbcmd update_blastdb.pl";; nanofilt) names=NanoFilt;; cd-hit) names=cd-hit-est;;
      raxml-ng) names=raxml-ng;; mrbayes) names=mb;; quast) names=quast.py;; inspector) names=inspector.py;; *) names="\$pkg";; esac
    for n in \$names; do printf '#!/usr/bin/env bash\necho "\$n from conda"\n' > "\$d/bin/\$n"; chmod +x "\$d/bin/\$n"; done
  done
fi
exit 0
STUB
chmod +x "$T/bin/mamba"
cat > "$T/bin/curl" <<STUB
#!/usr/bin/env bash
echo "curl \$*" >> $T/downloads.log
url="\${@: -1}"; out=""; while [ \$# -gt 0 ]; do [ "\$1" = -o ] && out="\$2"; shift; done
case "\$url" in
  */MEGAN_Community_unix_*.sh)    # a stand-in for the MEGAN installer: 'sh installer -q -dir DIR' makes DIR/tools/blast2rma
    [ -n "\${STUB_NO_MEGAN:-}" ] && exit 22
    printf '#!/bin/sh\\n[ "\$1" = -q ] && [ "\$2" = -dir ] || exit 3\\nmkdir -p "\$3/tools" && printf "#!/bin/sh\\\\necho blast2rma\\\\n" > "\$3/tools/blast2rma" && chmod +x "\$3/tools/blast2rma"\\n' > "\$out"; exit 0;;
  *) exit 22;;
esac
STUB
chmod +x "$T/bin/curl"
printf '#!/usr/bin/env bash\necho "wget $*" >> %s/downloads.log\nexit 22\n' "$T" > "$T/bin/wget"; chmod +x "$T/bin/wget"   # no real downloads, except the stand-in MEGAN installer
fail=0
ck() { if eval "$2"; then echo "  ok    $1"; else echo "  FAIL  $1"; fail=$((fail+1)); fi; }
run() {  # run NAME args...  (a fresh copy of the package so the real config is not touched)
  local n="$1"; shift; rm -rf "$T/b$n"; cp -r "$SRC" "$T/b$n"; rm -rf "$T/b$n/tools" "$T/b$n/config/GENOMiseONT.conf"
  : > "$T/calls.log"
  ( cd "$T/b$n" && PATH="$T/bin:/usr/bin:/bin" ./install.sh --prefix "$T/b$n/tools" --skip-tool dorado --skip-tool porechop "$@" > "$T/out$n.txt" 2>&1 ); echo "rc=$?" >> "$T/out$n.txt"
}


echo "A: conda ok; some programs given by the user"
run A --samtools-path "$T/own/samtools" --minimap2-path $T/own/minimap2 --flye-path $T/own/flye
CONF="$T/bA/config/GENOMiseONT.conf"; Y="$T/yaml.env"
ck "rc 0" 'grep -q "rc=0" $T/outA.txt'
ck "the programs you gave are not in the environment file" '! grep -qE "samtools|minimap2|flye" $Y'
ck "conf: your programs are written to the config" 'grep -qx "SAMTOOLS_BIN=$T/own/samtools" $CONF && grep -qx MINIMAP2_BIN=$T/own/minimap2 $CONF && grep -qx FLYE_BIN=$T/own/flye $CONF'
ck "env yaml has nanofilt quast gfastats inspector seqkit" 'for p in nanofilt quast gfastats inspector seqkit; do grep -q "$p" $Y || exit 1; done'
ck "BLAST+ is in the environment; the tools of the other pipelines are NOT" 'grep -q "blast" $Y && ! grep -qE "mafft|fastme|cd-hit|raxml|mrbayes" $Y'
ck "BUSCO has its own environment (env_busco), not in the main one" '! grep -q busco $Y && grep -q busco $T/yaml.env_busco && [ -x $T/bA/tools/env_busco/bin/busco ]'
ck "conf BUSCO_ENV_BIN" 'grep -qx "BUSCO_ENV_BIN=$T/bA/tools/env_busco/bin" $CONF'
for v in "FLYE_BIN:flye" "NANOFILT_BIN:NanoFilt" "SEQKIT_BIN:seqkit" "QUAST_BIN:quast.py" "GFASTATS_BIN:gfastats" "INSPECTOR_BIN:inspector.py"; do
  case "$v" in FLYE_BIN*) continue;; esac
  ck "conf ${v%%:*} from the environment" 'grep -qx "${v%%:*}=$T/bA/tools/env/bin/${v#*:}" $CONF'
done
ck "BUSCO datasets are not downloaded and --contam-taxa hint is printed" 'grep -q "contam-taxa" $T/outA.txt && grep -qi "busco" $T/outA.txt'
ck "no Kraken2 anywhere in the installer output, yaml or config" '! grep -qi kraken $T/outA.txt $Y $CONF'
ck "conf BLASTN_BIN / BLASTDBCMD_BIN from the environment" 'grep -qx "BLASTN_BIN=$T/bA/tools/env/bin/blastn" $CONF && grep -qx "BLASTDBCMD_BIN=$T/bA/tools/env/bin/blastdbcmd" $CONF'
ck "MEGAN is downloaded and installed unattended into tools/megan, and MEGAN_DIR is in the config" '[ -x $T/bA/tools/megan/tools/blast2rma ] && grep -qx "MEGAN_DIR=$T/bA/tools/megan" $CONF && grep -q "MEGAN_Community_unix_6_25_10.sh" $T/downloads.log'
ck "--with-nt and --megan-dir are offered" 'cd $T/bA && ./install.sh --help | grep -q -- "--with-nt" && ./install.sh --help | grep -q -- "--megan-dir"'

echo "B: BUSCO environment fails alone"
STUB_FAIL_BUSCO=1 run B --skip-tool pod5
ck "rc 0, the main environment is there" 'grep -q "rc=0" $T/outB.txt && [ -x $T/bB/tools/env/bin/flye ]'
ck "no BUSCO_ENV_BIN in the config; problem listed" '! grep -q "^BUSCO_ENV_BIN" $T/bB/config/GENOMiseONT.conf && grep -q "BUSCO environment could not be created" $T/outB.txt'
echo "B2: --busco-path / --skip-busco"
printf '#!/usr/bin/env bash\necho busco own\n' > "$T/own/busco"; chmod +x "$T/own/busco"
run B2 --skip-env --busco-path "$T/own/busco" --skip-tool pod5
ck "conf BUSCO_BIN = own" 'grep -qx "BUSCO_BIN=$T/own/busco" $T/bB2/config/GENOMiseONT.conf'
run B3 --skip-busco --skip-tool pod5
ck "no BUSCO environment with --skip-busco" '[ ! -e $T/bB3/tools/env_busco ] && ! grep -q busco $T/yaml.env'
ck "POD5_BIN (pip into env)" 'grep -qx "POD5_BIN=$T/bA/tools/env/bin/pod5" $CONF'
ck "ENV_BIN" 'grep -qx "ENV_BIN=$T/bA/tools/env/bin" $CONF'
ck "install record exists with the package folder" 'grep -qx "bundle=$T/bA" $T/bA/tools/.GENOMiseONT_install'

echo "C: conda solve fails -> no crash, config written, problems listed"
STUB_FAIL=1 run C --skip-tool pod5
ck "rc 0 and the problem is reported" 'grep -q "rc=0" $T/outC.txt && grep -q "conda environment creation failed" $T/outC.txt'
ck "config written anyway" '[ -f $T/bC/config/GENOMiseONT.conf ]'

echo "D: bad paths"
run D --flye-path "$T/own/nonexistent"
ck "stops with a clear message" 'grep -q "not an executable" $T/outD.txt'

echo "A2: BLAST+ given by the user, MEGAN skipped / given by the user, NT database"
mkdir -p "$T/ownmegan/tools"; printf '#!/bin/sh\necho own\n' > "$T/ownmegan/tools/blast2rma"; chmod +x "$T/ownmegan/tools/blast2rma"
run A2 --blast-path "$T/ownblast" --skip-megan
CONF2="$T/bA2/config/GENOMiseONT.conf"
ck "own BLAST+ is used" 'grep -qx "BLASTN_BIN=$T/ownblast/blastn" $CONF2 && grep -qx "BLASTDBCMD_BIN=$T/ownblast/blastdbcmd" $CONF2 && grep -qx "UPDATE_BLASTDB_BIN=$T/ownblast/update_blastdb.pl" $CONF2'
ck "blast is not in the environment file" '! grep -q blast $T/yaml.env'
ck "--skip-megan: no MEGAN installed, no MEGAN_DIR" '[ ! -e $T/bA2/tools/megan ] && ! grep -q "^MEGAN_DIR" $CONF2'
run A3 --blast-path "$T/ownblast" --megan-dir "$T/ownmegan" --with-nt "$T/ntdb"
CONF3="$T/bA3/config/GENOMiseONT.conf"
ck "--megan-dir: MEGAN_DIR = your folder, nothing downloaded" 'grep -qx "MEGAN_DIR=$T/ownmegan" $CONF3 && [ ! -e $T/bA3/tools/megan ]'
ck "--with-nt: update_blastdb.pl ran in the folder and BLAST_DB is set" '[ -d $T/ntdb ] && grep -qx "BLAST_DB=$T/ntdb/nt" $CONF3'
STUB_NO_MEGAN=1 run A4 --blast-path "$T/ownblast"
ck "MEGAN download fails: reported as a problem, rc 0, no MEGAN_DIR" 'grep -q "MEGAN download failed" $T/outA4.txt && grep -q "rc=0" $T/outA4.txt && ! grep -q "^MEGAN_DIR" $T/bA4/config/GENOMiseONT.conf'
run A5 --blast-path "$T/ownblast" --dry-run
ck "dry run: MEGAN installer shown, nothing installed or written" 'grep -q "sh .*MEGAN_Community_unix.*-q -dir" $T/outA5.txt && [ ! -e $T/bA5/tools/megan ] && [ ! -e $T/bA5/config/GENOMiseONT.conf ]'

echo "E: other pipelines' options are unknown to the installer"
run E --mafft-path "$T/own/mafft"
ck "--mafft-path refused" 'grep -q "unknown option" $T/outE.txt'
run E2 --raxml-ng-path "$T/own/raxml-ng"
ck "--raxml-ng-path refused" 'grep -q "unknown option" $T/outE2.txt'

echo "F: dry run writes nothing; unknown --skip-tool"
run F --dry-run
ck "rc 0; no env, no yaml, no record" 'grep -q "rc=0" $T/outF.txt && [ ! -e $T/bF/tools/env ] && [ ! -e $T/bF/tools/environment.generated.yml ] && [ ! -e $T/bF/tools/.GENOMiseONT_install ]'
run F2 --skip-tool nosuch
ck "rejected" 'grep -q "unknown tool" $T/outF2.txt'

echo "G: named environments (--env-name) and --link-bin are recorded"
run G --env-name myenv --link-bin "$T/linkdir" --skip-tool pod5
ck "named env created by name" 'grep -q "env create" $T/calls.log && grep -q -- "-n myenv" $T/calls.log'
ck "record has the env name and the link" 'R=$T/bG/tools/.GENOMiseONT_install; grep -qx "env_name=myenv" $R && grep -qx "link_bin=$T/linkdir/GENOMiseONT" $R'
ck "link made" '[ -L $T/linkdir/GENOMiseONT ]'

echo; [ "$fail" = 0 ] && echo "ALL INSTALLER TESTS PASSED" || { echo "$fail INSTALLER TESTS FAILED"; exit 1; }
