{
  description = "My NixOs Config";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    zen-browser.url = "github:youwen5/zen-browser-flake";
    stylix.url = "github:nix-community/stylix";
    sops-nix.url = "github:Mic92/sops-nix";
    secrets = {
      url = "git+ssh://git@github.com/leehosanganson/sops.git";
      flake = false;
    };

    # The Factory Worker's machine. It is on a stable release and updates itself (hosts/factory-vm/update.nix).
    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixos-lima = {
      url = "github:nixos-lima/nixos-lima/v0.2.2";
      inputs.nixpkgs.follows = "nixpkgs-stable";
    };
    factory = {
      url = "github:leehosanganson/factory";
      inputs.nixpkgs.follows = "nixpkgs-stable";
    };
    dotfiles = {
      url = "github:leehosanganson/dotfiles";
      flake = false;
    };
  };
  outputs = { nixpkgs, home-manager, nix-darwin, secrets, ... }@inputs: {
    nixosConfigurations.lhs-desktop = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit inputs; };
      modules = [
        ./hosts/lhs-desktop
        inputs.stylix.nixosModules.stylix
        home-manager.nixosModules.home-manager
        {
          home-manager = {
            users.ansonlee = ./hosts/lhs-desktop/home.nix;
            extraSpecialArgs = {
              inherit inputs;
              secretsPath = secrets;
            };
            useGlobalPkgs = true;
            useUserPackages = true;
            backupFileExtension = "bak";
          };
        }
      ];
    };
    nixosConfigurations.factory-vm = inputs.nixpkgs-stable.lib.nixosSystem {
      system = "aarch64-linux";
      specialArgs = { inherit inputs; };
      modules = [ ./hosts/factory-vm ];
    };
    darwinConfigurations."mac-mini" = nix-darwin.lib.darwinSystem {
      system = "aarch64-darwin";
      specialArgs = { inherit inputs; secretsPath = secrets; };
      modules = [
        ./hosts/mac-mini
        home-manager.darwinModules.home-manager
        {
          home-manager = {
            users.ansonlee = ./hosts/mac-mini/home.nix;
            useGlobalPkgs = true;
            useUserPackages = true;
            backupFileExtension = "bak";
            extraSpecialArgs = { inherit inputs; secretsPath = secrets; };
          };
        }
      ];
    };
    darwinConfigurations."lhs-mbp" = nix-darwin.lib.darwinSystem {
      system = "aarch64-darwin";
      specialArgs = { inherit inputs; secretsPath = secrets; };
      modules = [
        ./hosts/lhs-mbp
        home-manager.darwinModules.home-manager
        {
          home-manager = {
            users.ansonlee = ./hosts/lhs-mbp/home.nix;
            useGlobalPkgs = true;
            useUserPackages = true;
            backupFileExtension = "bak";
            extraSpecialArgs = { inherit inputs; secretsPath = secrets; };
          };
        }
        {
          nixpkgs.overlays = [
            (final: prev: { direnv = prev.direnv.overrideAttrs (old: { doCheck = false; }); })
          ];
        }
      ];
    };
  };
}
