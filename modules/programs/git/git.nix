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

      # TODO: Test stock Delta 0.25.0 against this fork (0.19.2). Supply a
      # temporary GIT_CONFIG_GLOBAL with distinctive Delta settings and compare
      # --show-config and real Git pager/diffFilter output in and outside a repo.
      # Upstream support is not yet proven for this exact build:
      # https://github.com/dandavison/delta/issues/1113
      # If it works, remove this override and use pkgs.delta; otherwise test
      # an explicit --config path before keeping or rebasing the fork.
      #
      # TODO: Evaluate Delta's native TUI (delta rgi / interactive workflows),
      # config precedence and line-ending rendering; see the 0.25 release:
      # https://github.com/dandavison/delta/releases/tag/0.25.0
      # Keep Difftastic for structural diffs if it serves a distinct purpose.
      myDelta = pkgs.delta.overrideAttrs (
        finalAttrs: _prevAttrs: {
          version = "0.19.2";
          src = pkgs.fetchFromGitHub {
            owner = "Daniel-De-Dev";
            repo = "delta";
            rev = "2802eb488b96a90f098443f61efbba1bddc8eba5";
            hash = "sha256-T85KFtYDyt6KfO49KSNb1VTTlnDS0mcgDA4lrCkE5ok=";
          };

          cargoHash = "sha256-CC2ncgujdcn1CJxU16beCjfQ1HR2+f6D8qYbZULEm7g=";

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
