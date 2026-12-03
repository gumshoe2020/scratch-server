# Diagnostic only (M1/M2 of dev/CODEX_PROMPT-bertie1362.md); not part of any check.
# Builds the bertie-tls receipt exactly as nix/coverage.nix does, with F* single-job, but
# keeps the F* logs, records the tool versions, and re-checks every failed module once more
# with bertie CI's own toolchain: the prebuilt F* v2025.10.06 Linux-x86_64 release and its
# bundled Z3 (run here under the Docker VM's x86_64 emulation), on the identical extraction.
# Run: nixrun.sh <worktree> build --impure -L --no-link --print-out-paths -f dev/diag/bertie1362-fstar-diag.nix receipt
let
  flake = builtins.getFlake (toString ../..);
  formal-coverage = flake.inputs.formal-coverage;
  system = "aarch64-linux";
  pkgs = formal-coverage.inputs.nixpkgs.legacyPackages.${system};
  pkgsX86 = import formal-coverage.inputs.nixpkgs { system = "x86_64-linux"; };
  fstarCiTarball = pkgs.fetchurl {
    url = "https://github.com/FStarLang/FStar/releases/download/v2025.10.06/fstar-v2025.10.06-Linux-x86_64.tar.gz";
    sha256 = "940c187d7a6dc3e95d17fd5159b5eaec17d62981c7f135a7e6c531ce3b59442d";
  };
  x86Libs = pkgs.lib.makeLibraryPath [ pkgsX86.glibc pkgsX86.gmp pkgsX86.stdenv.cc.cc.lib ];
  fstarCi = pkgs.runCommand "fstar-v2025.10.06-Linux-x86_64" { nativeBuildInputs = [ pkgs.patchelf ]; } ''
    mkdir -p $out
    tar -xzf ${fstarCiTarball} -C $out --strip-components=2
    chmod -R u+w $out
    for exe in $out/bin/fstar.exe $out/lib/fstar/z3-4.13.3/bin/z3; do
      patchelf --set-interpreter ${pkgsX86.glibc}/lib/ld-linux-x86-64.so.2 --set-rpath ${x86Libs} $exe
    done
  '';
  verify = ''
    set +e
    diag=$out/diag; mkdir -p $diag/native $diag/ci-x86_64
    { echo "uname -m: $(uname -m)"; echo "FSTAR_JOBS=$FSTAR_JOBS"; command -v fstar.exe z3 z3-4.13.3
      fstar.exe --version; z3 --version; } > $diag/native/tools.txt 2>&1
    rc=0
    python3 scripts/verify-fstar.py 2>&1 | tee $diag/native/verify-stdout.txt || true
    rc=$(python3 -c 'import json,sys; m=json.load(open(sys.argv[1]))["modules"]; print(int(any(x["exit_code"] for x in m)))' target/ci-logs/fstar/fstar.log.evidence.json || echo 1)
    cp target/ci-logs/fstar/*.log target/ci-logs/fstar/*.json $diag/native/ || true
    ( cd target/ci-logs/fstar
      export PATH=${fstarCi}/bin:${fstarCi}/lib/fstar/z3-4.13.3/bin:${pkgs.coreutils}/bin
      { echo "uname -m: $(uname -m)"; command -v fstar.exe z3; fstar.exe --version; z3 --version; } > $diag/ci-x86_64/tools.txt 2>&1
      ${pkgs.python3}/bin/python3 - $diag/ci-x86_64 <<'PY'
    import json, subprocess, sys, time
    out = sys.argv[1]
    for m in json.load(open('fstar.log.evidence.json'))['modules']:
        if m['exit_code'] == 0:
            continue
        name = m['file'].split('/')[-1]
        start = time.time()
        with open(f'{out}/{name}.log', 'wb') as log:
            rc = subprocess.run(m['command'], stdout=log, stderr=subprocess.STDOUT).returncode
        print(f'ci-x86_64 {name}: exit {rc} ({time.time() - start:.0f}s) command: {" ".join(m["command"])}', flush=True)
        open(f'{out}/{name}.exit', 'w').write(f'{rc}\n')
    PY
    ) || true
    exit $rc
  '';
  coverage = pkgs.callPackage ../../nix/coverage.nix {
    inherit formal-coverage;
    verus = flake.packages.${system}.verus;
    receiptArgs = { inherit verify; fstarJobs = 1; };
  };
in { receipt = coverage.receipt; inherit fstarCi; }
