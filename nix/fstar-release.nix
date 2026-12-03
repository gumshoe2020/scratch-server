# The F* that bertie-tls's own CI runs (.github/actions/setup-hax): the upstream prebuilt
# v2025.10.06 Linux-x86_64 release, which bundles Z3 4.13.3 in lib/fstar/z3-4.13.3 and finds
# it there before anything on PATH. Same F* commit as formal-coverage's source build, but
# Tls13formats.Rfc8446_spec only verifies with these x86_64 binaries (dev/NOTES.md, bertie
# 1362c09). The binaries are unmodified apart from their loader and library path, which point
# at x86_64 glibc, gmp and libstdc++ from nixpkgs. An aarch64-linux builder runs them through
# the host's x86_64 emulation (binfmt).
{ pkgs }:
let
  pkgsX86 = import pkgs.path { localSystem = "x86_64-linux"; };
  tarball = pkgs.fetchurl {
    url = "https://github.com/FStarLang/FStar/releases/download/v2025.10.06/fstar-v2025.10.06-Linux-x86_64.tar.gz";
    sha256 = "940c187d7a6dc3e95d17fd5159b5eaec17d62981c7f135a7e6c531ce3b59442d";
  };
  libraryPath = pkgs.lib.makeLibraryPath [ pkgsX86.glibc pkgsX86.gmp pkgsX86.stdenv.cc.cc.lib ];
in
pkgs.runCommand "fstar-v2025.10.06-Linux-x86_64" { nativeBuildInputs = [ pkgs.patchelf ]; } ''
  mkdir -p $out
  # The archive's top level is ./fstar/; CI strips the same two components.
  tar -xzf ${tarball} -C $out --strip-components=2
  chmod -R u+w $out
  for exe in $out/bin/fstar.exe $out/lib/fstar/z3-4.13.3/bin/z3; do
    patchelf --set-interpreter ${pkgsX86.glibc}/lib/ld-linux-x86-64.so.2 --set-rpath ${libraryPath} $exe
  done
''
