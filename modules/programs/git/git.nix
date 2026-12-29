# Purpose: Configures Git version control and injects signing identities.
# Scope: User-space Git CLI and SSH signing configuration.
{ self, ... }: {
  flake.nixosModules.programs-git =
    {
      pkgs,
      config,
      inputs,
      lib,
      ...
    }:
    let
      opName = config.my.operator.fullName;
      opEmail = config.my.operator.email;
      opSigningKey = config.my.operator.signingKey;
      opUsername = config.my.operator.username;

      myDelta =
        assert pkgs.lib.assertMsg (pkgs.delta.version == "0.25.0")
          "Delta has been updated to ${pkgs.delta.version} in Nixpkgs. Re-evaluate whether the custom override is still necessary. (if upstream now respects the git env variables)";

        (pkgs.delta.override { libgit2 = pkgs.libgit2_2; }).overrideAttrs (
          finalAttrs: _prevAttrs: {
            version = "0.25.0";

            src = pkgs.fetchFromGitHub {
              owner = "dandavison";
              repo = "delta";
              rev = "239ba4bb15fd586a7a6c240fe5c9f0874b63ecc0";
              hash = "sha256-FcXnMtkPJbO0XrvRXNYPChEt7GwMxOOE+eeRlxXm3A0=";
            };

            cargoHash = "sha256-bzAb9cvyPTD3fASsn3iplolsE8s8+TfMfL+q45PwkKE=";

            cargoDeps = pkgs.rustPlatform.fetchCargoVendor {
              inherit (finalAttrs) pname src version;
              hash = finalAttrs.cargoHash;
            };
          }
        );

      compiledGitConfig = pkgs.replaceVars ./gitconfig {
        userName = opName;
        userEmail = opEmail;
        userSshKey = opSigningKey;
        # INFO: `ssh-forge.sh` ensures to generate this when generating `sign`
        # scoped key
        allowedSignersPath = "~/.ssh/allowed_signers";
        delta = "${myDelta}/bin/delta";
        difft = "${pkgs.difftastic}/bin/difft";
        sshKeygen = lib.getExe' pkgs.openssh "ssh-keygen";
      };

      wm-eval = inputs.wrapper-manager.lib {
        inherit pkgs;
        modules = [
          {
            wrappers.git = {
              basePackage = pkgs.git;
              env.GIT_CONFIG_GLOBAL.value = toString compiledGitConfig;
            };
          }
        ];
      };
    in
    {
      imports = [ self.nixosModules.core-identity ];

      options.my.programs.git = {
        enable = lib.mkEnableOption "Git version control";
        package = lib.mkOption {
          type = lib.types.package;
          default = wm-eval.config.wrappers.git.wrapped;
          description = "Configured operator Git package, also used by integrations when enabled.";
        };
      };

      config = lib.mkIf config.my.programs.git.enable {
        assertions = [
          {
            assertion = config.users.users.${opUsername}.isNormalUser or false;
            message = "Git requires the primary operator to be a normal user; enable core-operator or define users.users for my.operator.username.";
          }
        ];
        users.users.${opUsername}.packages = [ config.my.programs.git.package ];

        programs.fish.shellAbbrs = lib.mkIf config.programs.fish.enable { g = "git"; };

        warnings = lib.mkIf (opEmail == "operator@localhost") [
          "Git: Privacy data missing! Commits will be authored as 'operator@localhost'."
        ];
      };
    };
}
