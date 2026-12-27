{ inputs, ... }:
{
  imports = [
    "${inputs.nixos-lima}/lima.nix"
    inputs.factory.nixosModules.factory-worker
    ./machine.nix
    ./tools.nix
    ./worker.nix
    ./agents.nix
    ./secrets.nix
    ./update.nix
  ];
}
