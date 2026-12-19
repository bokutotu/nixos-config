{
  description = "Hikaru's NixOS configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-hazkey = {
      url = "github:aster-void/nix-hazkey";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
  };

  outputs = { self, nixpkgs, home-manager, nix-hazkey, ... }: {
    nixosModules = {
      dev-shell = { config, lib, ... }: {
        imports = [
          home-manager.nixosModules.home-manager
          ./profiles/dev-shell.nix
        ];

        home-manager.users.hikaru._module.args.configurationName =
          lib.mkDefault config.networking.hostName;
      };

      desktop = {
        imports = [ nix-hazkey.nixosModules.hazkey ./profiles/desktop.nix ];
      };
      nvidia = import ./profiles/nvidia.nix;

      gpu-vm = import ./hosts/gpu-vm {
        profiles = self.nixosModules;
      };
    };

    nixosConfigurations.laptop = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs.profiles = self.nixosModules;
      modules = [ ./hosts/laptop/configuration.nix ];
    };
  };
}
