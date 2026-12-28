{
  description = "NixOS Config";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    # TODO: Migrate the custom desktop shell to upstream AGS v3.
    # AGS/Astal were removed from nixpkgs. Port the existing widgets,
    # bundling and TypeScript tooling to the upstream flake.
    # Until then, retain the isolated AGS/Astal v2 compatibility pin.

    # AGS v2 and Astal were removed from nixpkgs. Keep their last working
    # package set isolated until the custom shell is migrated to upstream AGS v3.
    nixpkgs-ags.url = "github:nixos/nixpkgs/3ec636362e1816bc2f0888fa0fa2c69f1bc9e504";

    flake-parts.url = "github:hercules-ci/flake-parts";

    import-tree.url = "github:denful/import-tree";

    wrapper-manager.url = "git+https://codeberg.org/viperML/wrapper-manager";

    standards = {
      url = "github:Daniel-De-Dev/nixos-standards";
      inputs = {
        flake-parts.follows = "flake-parts";
        nixpkgs.follows = "nixpkgs";
      };
    };

    spicetify-nix = {
      url = "github:Gerg-L/spicetify-nix";
      inputs = {
        nixpkgs.follows = "nixpkgs";
      };
    };
    # TODO: mkae the change of brightness and volume status display updates actually show some kind of notifiaction (like a bar or something)

    # TODO: add gh actions based of flake-base template
    # TODO: look into switching to structure similar to rust. {module}.nix ./{module}/ rather than {module}/default.nix
    # TODO: Review the general project structure and if things might need reorganizing
    # TODO: refine the documentation for the project (per file and docs/)
    # TODO: Replace the hibernation lockdown exception with authenticated resume when upstream supports it.

    privacy = {
      url = "git+ssh://git@github.com/Daniel-De-Dev/nixos-privacy.git?ref=main";
      flake = false;
    };

    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "x86_64-linux" ];
      imports = [
        inputs.standards.flakeModules.default
        (inputs.import-tree ./modules)
      ];
    };

  # TODO: decide if moving the configs as extenal repos makes sense and just
  # referenced as a dir

  # TODO: decide if needed to add documentation for the program configs to also
  # establish spec and where the docs should live
}
