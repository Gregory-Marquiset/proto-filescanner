{
  description = "proto-filescanner : générer et servir notre propre base exav";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs { inherit system; };
      in
      {
        # nix develop
        devShells.default = pkgs.mkShell {
          packages = with pkgs; [
            kind
            kubectl
            k9s
            kubernetes-helm
            podman-compose
            curl
            jq
            clamav
          ];

          shellHook = ''
            export KIND_EXPERIMENTAL_PROVIDER=podman
            echo "proto-filescanner : kind $(kind version -q 2>/dev/null), kubectl $(kubectl version --client -o json 2>/dev/null | jq -r .clientVersion.gitVersion)"
          '';
        };
      });
}
