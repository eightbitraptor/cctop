{
  description = "cctop - Monitor AI coding sessions from the macOS menu bar";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  };

  outputs = { self, nixpkgs }:
  let
    version = "0.6.6";

    sources = {
      aarch64-darwin = {
        url = "https://github.com/st0012/cctop/releases/download/v${version}/cctop-macOS-arm64.zip";
        hash = "sha256-/781ZoZ69WAzh2TMWVqKn3L0kKUMjUrX8YWtrx5mR5A=";
      };
      x86_64-darwin = {
        url = "https://github.com/st0012/cctop/releases/download/v${version}/cctop-macOS-x86_64.zip";
        hash = "sha256-FJMhx8RNErhbFlQCbDpbcBqrzOZh7/rFxe73DL2eOfY=";
      };
    };

    supportedSystems = [ "aarch64-darwin" "x86_64-darwin" ];
    forEachSystem = nixpkgs.lib.genAttrs supportedSystems;

    mkPackage = system:
    let
      pkgs = nixpkgs.legacyPackages.${system};
      src = sources.${system};
    in
    pkgs.stdenvNoCC.mkDerivation {
      pname = "cctop";
      inherit version;

      src = pkgs.fetchurl {
        inherit (src) url hash;
      };

      sourceRoot = ".";

      nativeBuildInputs = [ pkgs.unzip ];

      installPhase = ''
        runHook preInstall

        mkdir -p $out/Applications $out/bin
        cp -R cctop.app $out/Applications/cctop.app
        ln -s $out/Applications/cctop.app/Contents/MacOS/cctop-hook $out/bin/cctop-hook

        runHook postInstall
      '';

      meta = {
        description = "Monitor AI coding sessions from the macOS menu bar";
        homepage = "https://github.com/st0012/cctop";
        license = pkgs.lib.licenses.mit;
        platforms = supportedSystems;
        mainProgram = "cctop-hook";
      };
    };
  in
  {
    packages = forEachSystem (system: rec {
      cctop = mkPackage system;
      default = cctop;
    });

    homeManagerModules.default = { config, lib, pkgs, ... }:
    let
      cfg = config.programs.cctop;
      system = pkgs.stdenv.hostPlatform.system;
    in
    {
      options.programs.cctop = {
        enable = lib.mkEnableOption "cctop menubar app for monitoring AI coding sessions";

        package = lib.mkOption {
          type = lib.types.package;
          default = self.packages.${system}.default;
          defaultText = lib.literalExpression "inputs.cctop.packages.\${system}.default";
          description = "The cctop package to install.";
        };

        enableClaudeCodePlugin = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = ''
            Install the Claude Code plugin for cctop.
            This manages files in ~/.claude/plugins/cache/cctop/.
            Remove any existing plugin installed via `claude plugin install`
            before enabling this to avoid conflicts.
          '';
        };
      };

      config = lib.mkIf cfg.enable {
        home.packages = [ cfg.package ];

        home.file."Applications/cctop.app".source =
          "${cfg.package}/Applications/cctop.app";

        home.file.".claude/plugins/cache/cctop" = lib.mkIf cfg.enableClaudeCodePlugin {
          source = "${self}/plugins/cctop";
          recursive = true;
        };
      };
    };

};
}
