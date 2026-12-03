{
  description = "Nix Flake for Ardia Browser (x86_64-linux)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };
      ardia-browser = pkgs.callPackage ./package.nix { };
    in
    {
      packages.${system} = {
        inherit ardia-browser;
        default = ardia-browser;
      };

      overlays.default = final: _prev: {
        ardia-browser = final.callPackage ./package.nix { };
      };
    };
}
