{
  description = "Best. Flake. Ever.";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";

    nur = {
      url = "github:nix-community/NUR";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-06cb-009a-fingerprint-sensor.url = "github:ahbnr/nixos-06cb-009a-fingerprint-sensor";
    claude-code.url = "github:sadjow/claude-code-nix";
   gurt.url = "github:clrealy/GURT";
   claude-desktop.url = "github:aaddrick/claude-desktop-debian";
  };

  outputs = {
    self,
    nixpkgs,
    nur,
    home-manager,
    nixos-06cb-009a-fingerprint-sensor,
    claude-code,
    claude-desktop,
    ...
  }@inputs: {
    nixosConfigurations.pompompurin = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit inputs; };
      modules = [
        ./configuration.nix
        nur.modules.nixos.default
        nixos-06cb-009a-fingerprint-sensor.nixosModules."06cb-009a-fingerprint-sensor"
        inputs.gurt.nixosModules.default

        ({ pkgs, ... }: {
          nixpkgs.config.allowUnfree = true;
          nixpkgs.overlays = [ claude-code.overlays.default ];
          environment.systemPackages = [
            pkgs.claude-code
            claude-desktop.packages.x86_64-linux.claude-desktop-fhs
          ];
        }) 

        home-manager.nixosModules.home-manager
        {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.users.clearly124 = import ./home.nix;
        }
      ];
    };
  };
}

