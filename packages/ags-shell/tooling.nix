{
  lib,
  ags,
  astal,
  buildNpmPackage,
  makeWrapper,
  nodejs_24,
  symlinkJoin,
  glib,
  gobject-introspection,
  gtk4,
  vscode-langservers-extracted,
}:
let
  # Generate declarations from the same GTK4/Astal GIRs used by the bundle.
  dependenciesOf =
    package:
    [ (lib.getDev package) ]
    ++ lib.concatMap dependenciesOf (package.propagatedBuildInputs or [ ]);
  girFiles = symlinkJoin {
    name = "ags-shell-gir-files";
    paths = lib.unique (
      lib.concatMap dependenciesOf [
        astal.astal4
        astal.io
        glib
        gobject-introspection
        gtk4
      ]
    );
  };
in
buildNpmPackage {
  pname = "ags-shell-tooling";
  version = "0.2.0";
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./package.json
      ./package-lock.json
      ./generate-types.mjs
    ];
  };
  nodejs = nodejs_24;
  npmDepsHash = "sha256-j+fYmqSJQrrKn8+IMp3BhjaJXTyCfT5IDaPmqrdbvSQ=";
  nativeBuildInputs = [ makeWrapper ];
  dontNpmBuild = true;

  buildPhase = ''
    runHook preBuild
    node generate-types.mjs ${ags.jsPackage} ${girFiles}/share/gir-1.0
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/bin"
    cp -R node_modules "$out/node_modules"
    for command in tsc eslint typescript-language-server; do
      makeWrapper "$out/node_modules/.bin/$command" "$out/bin/$command" \
        --prefix PATH : ${lib.makeBinPath [ nodejs_24 ]}
    done
    ln -s ${nodejs_24}/bin/node "$out/bin/node"
    ln -s ${vscode-langservers-extracted}/bin/vscode-eslint-language-server \
      "$out/bin/vscode-eslint-language-server"
    runHook postInstall
  '';
}
