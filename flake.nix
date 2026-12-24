{
  description = "Build macOS top bars written with TopBarKit";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, treefmt-nix, ... }:
    let
      system = "aarch64-darwin";
      pkgs = nixpkgs.legacyPackages.${system};
      inherit (pkgs.lib) fileset;
    in
    {
      lib.buildTopBar = pkgs.callPackage ./nix/build-top-bar.nix {
        topBarKit = fileset.toSource {
          root = ./.;
          # SwiftPM requires the sources of every target in Package.swift, even those the bar does not use.
          fileset = fileset.unions [
            ./Package.swift
            ./Sources
            ./Examples
            ./Tests
          ];
        };
      };

      formatter.${system} = treefmt-nix.lib.mkWrapper pkgs {
        projectRootFile = "flake.nix";
        programs = {
          nixfmt.enable = true;
          swift-format.enable = true;
        };
      };
    };
}
