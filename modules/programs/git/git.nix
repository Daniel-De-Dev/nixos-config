# Purpose: Configures Git version control and injects signing identities.
# Scope: User-space Git CLI and SSH signing configuration.
_: {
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
      options.my.programs.git.enable = lib.mkEnableOption "Git version control";

      config = lib.mkIf config.my.programs.git.enable {
        users.users.${opUsername}.packages = [ wm-eval.config.wrappers.git.wrapped ];

        warnings = lib.mkIf (opEmail == "operator@localhost") [
          "Git: Privacy data missing! Commits will be authored as 'operator@localhost'."
        ];
      };
    };
}
