{ ... }:

{
  home = {
    username = "ansonlee";
    homeDirectory = "/Users/ansonlee";
    stateVersion = "25.11";
  };

  programs.home-manager.enable = true;

  imports = [
    ./factory-worker.nix
    ./sops.nix
    ../../modules/home/apps/dev.nix
    ../../modules/home/apps/herdr.nix
    ../../modules/home/apps/k8s.nix
    ../../modules/home/core
  ];
}
