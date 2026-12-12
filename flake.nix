{
  description = "Shokado GPU compiler infrastructure and the Bento compiler";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.zst";
  };

  outputs = inputs: let
    # The programs make builds, named as the Makefile names them: src/bin/skd_NAME.c is skd-NAME and
    # bto_NAME.c is bto-NAME, except the host glue each program links.
    programs = builtins.filter (name: name != null) (map (file: let
      parts = builtins.match "(skd|bto)_(.*)\\.c" file;
    in
      if parts == null || builtins.elemAt parts 1 == "host"
      then null
      else "${builtins.elemAt parts 0}-${builtins.elemAt parts 1}")
    (builtins.attrNames (builtins.readDir ./src/bin)));
  in {
    # nix run .#skd-opt -- ... runs any of the programs; nix run alone runs bto-c.
    apps = builtins.mapAttrs (system: packages:
      builtins.listToAttrs (map (name: {
        inherit name;
        value = {
          type = "app";
          program = "${packages.shokado}/bin/${name}";
          meta.description = "Shokado's ${name}";
        };
      }) programs))
    inputs.self.packages;

    packages = builtins.mapAttrs (system: pkgs: {
      shokado = pkgs.stdenv.mkDerivation {
        pname = "shokado";
        version = pkgs.lib.fileContents ./VERSION;

        # Only what the build reads, so edits to docs, tests or editors don't rebuild it.
        src = pkgs.lib.fileset.toSource {
          root = ./.;
          fileset = pkgs.lib.fileset.unions [
            ./Makefile
            ./src
            ./std
            ./tools
          ];
        };

        # A release build on x86_64 Linux runs tools/glibc.py on each program.
        nativeBuildInputs = [ pkgs.python3 ];

        makeFlags = [ "RELEASE=1" ];
        enableParallelBuilding = true;

        # make install copies every skd-* and bto-* program to the top of the tree; it takes no PREFIX.
        installPhase = ''
          runHook preInstall
          make $makeFlags install
          install -Dm755 -t $out/bin skd-* bto-*
		  install -Dm644 -t $out/bin .build/*/std.sbc
          runHook postInstall
        '';

        meta = {
          description = "GPU compiler infrastructure: an IR, verifier, linker, optimizer, code generators and VM";
          homepage = "https://shokado.org";
          mainProgram = "bto-c";
        };
      };

      default = inputs.self.packages.${system}.shokado;
    }) inputs.nixpkgs.legacyPackages;
  };
}
