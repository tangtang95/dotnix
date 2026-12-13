{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixos-hardware = {
      url = "github:NixOS/nixos-hardware";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    stylix = {
      url = "github:nix-community/stylix/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    dotnixvim.url = "github:tangtang95/dotnixvim";
    nixos-wsl.url = "github:nix-community/NixOS-WSL/release-26.11";
    nix-gl-host.url = "github:tangtang95/nix-gl-host-rs";
    rust-overlay.url = "github:oxalica/rust-overlay";
    zig-overlay.url = "github:mitchellh/zig-overlay";
    steam-config-nix = {
      url = "github:different-name/steam-config-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      nixpkgs-unstable,
      home-manager,
      nixos-hardware,
      stylix,
      dotnixvim,
      nixos-wsl,
      nix-gl-host,
      rust-overlay,
      zig-overlay,
      steam-config-nix,
      ...
    }:
    let
      system = "x86_64-linux";
      config = {
        allowUnfree = true;
      };
      username = "tangtang";
      ownOverlay = final: prev: {
        myPackages = {
          iroga = prev.callPackage ./packages/iroga.nix { };
        };
      };
      unstable = import nixpkgs-unstable {
        inherit system config;
      };
      pkgs = import nixpkgs {
        inherit system config;
        overlays = [
          ownOverlay
          rust-overlay.overlays.default
          zig-overlay.overlays.default
          nix-gl-host.overlays.default
          (_final: prev: { inherit unstable; })
        ];
      };
    in
    {
      # packages
      packages.${system}.iroga = pkgs.myPackages.iroga;
      # home config for steamdeck
      homeConfigurations.deck = home-manager.lib.homeManagerConfiguration {
        inherit pkgs;
        extraSpecialArgs = {
          username = "deck";
          installGui = false;
        };
        modules = [
          ./home/deck.nix
        ];
      };
      nixosConfigurations.nixos-wsl = nixpkgs.lib.nixosSystem {
        inherit system pkgs;
        specialArgs = {
          hostname = "nixos-wsl";
          inherit username;
          inherit stylix;
        };
        modules = [
          nixos-wsl.nixosModules.default
          home-manager.nixosModules.home-manager
          stylix.nixosModules.stylix
          dotnixvim.nixosModules.default
          ./systems/wsl/configuration.nix
        ];
      };
      nixosConfigurations.tower-nixos = nixpkgs.lib.nixosSystem {
        inherit system pkgs;
        specialArgs = {
          username = "tangtang-tower";
        };
        modules = [
          home-manager.nixosModules.home-manager
          stylix.nixosModules.stylix
          dotnixvim.nixosModules.default
          ./systems/tower/configuration.nix
        ];
      };
      # beelink server
      nixosConfigurations.mini-server = nixpkgs.lib.nixosSystem {
        inherit system pkgs;
        specialArgs = {
          username = "tangtang";
        };
        modules = [
          home-manager.nixosModules.home-manager
          stylix.nixosModules.stylix
          dotnixvim.nixosModules.default
          steam-config-nix.nixosModules.default
          ./systems/beelink/configuration.nix
        ];
      };
      # raspberry-pi4b as home server
      nixosConfigurations.home-server =
        let
          system = "aarch64-linux";
        in
        nixpkgs.lib.nixosSystem {
          inherit system;
          pkgs = import nixpkgs {
            inherit system;
            overlays = [
              (_final: prev: {
                unstable = import nixpkgs-unstable {
                  localSystem = prev.stdenv.hostPlatform;
                };
              })
            ];
          };
          specialArgs = {
            hostname = "home-server";
            inherit username;
          };
          modules = [
            nixos-hardware.nixosModules.raspberry-pi-4
            ./systems/pi4b/configuration.nix
          ];
        };
    };
}
