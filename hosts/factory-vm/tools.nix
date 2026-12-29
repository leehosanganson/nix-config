{ lib, pkgs, ... }:
let
  # An agent gets no environment variables of the Worker, so node tells Playwright where the browser is.
  node = pkgs.symlinkJoin {
    name = "nodejs-with-browser";
    paths = [ pkgs.nodejs_24 ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/node --set-default PLAYWRIGHT_CHROMIUM_EXECUTABLE ${lib.getExe pkgs.chromium}
    '';
  };
in
{
  # What agents need to build and test Factory.
  services.factory-worker.instances.main.extraPackages = [
    node
    pkgs.chromium
    pkgs.curl
    pkgs.gawk
    pkgs.gcc
    pkgs.gnumake
    pkgs.gnutar
    pkgs.go_1_26
    pkgs.gzip
    pkgs.jq
    pkgs.postgresql_18
    pkgs.procps
    pkgs.python3
    pkgs.ripgrep
  ];
  fonts.packages = [ pkgs.inter pkgs.dejavu_fonts ];
}
