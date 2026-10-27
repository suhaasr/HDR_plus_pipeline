{
  description = "HDR+ Implementation";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.11";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs =
    {
      self,
      nixpkgs,
      flake-utils,
    }:
    flake-utils.lib.eachDefaultSystem (
      system:
      let
        pkgs = nixpkgs.legacyPackages.${system};

        hdr-plus = pkgs.stdenv.mkDerivation {
          pname = "hdr-plus";
          version = "0.1.0";

          src = ./.;

          nativeBuildInputs = with pkgs; [
            cmake
            gnumake
            pkg-config
          ];

          buildInputs = with pkgs; [
            halide
            libtiff
            libpng
            libjpeg
            zlib
            libraw
          ];

          cmakeFlags = [
            "-DCMAKE_BUILD_TYPE=Release"
          ]
          # Halide defaults to the build machine's CPU ("host"), which can emit
          # instructions other machines lack. Use runtime dispatch instead.
          ++ pkgs.lib.optional pkgs.stdenv.hostPlatform.isx86_64
            "-DHalide_TARGET=x86-64-linux-avx2-fma-f16c-sse41;x86-64-linux-sse41;x86-64-linux";

          # The build produces two binaries: hdrplus and stack_frames
          installPhase = ''
            runHook preInstall

            mkdir -p $out/bin
            cp hdrplus $out/bin/
            cp stack_frames $out/bin/

            runHook postInstall
          '';

          meta = with pkgs.lib; {
            description = "HDR+ burst photography implementation";
            homepage = "https://github.com/timothybrooks/hdr-plus";
            license = licenses.mit;
            platforms = platforms.unix;
            mainProgram = "hdrplus";
          };
        };

        # Three consecutive tripod frames (Canon EOS 6D, ISO 6400, 30 s) from
        # Zenodo record 7411889, which its authors released under CC0 1.0.
        sampleBurst =
          map
            (
              { name, hash }:
              pkgs.fetchurl {
                inherit name hash;
                url = "https://zenodo.org/records/7411889/files/${name}?download=1";
              }
            )
            [
              {
                name = "IMG_2975.CR2";
                hash = "sha256-xsKvSd6N/8pFkZi5UioFu9/PrH1VXZ0nERVBpbm3ITU=";
              }
              {
                name = "IMG_2976.CR2";
                hash = "sha256-4X3Phl4ztNyjH8o2ii/h40mDp1x2er5YjiESVrKTGMo=";
              }
              {
                name = "IMG_2977.CR2";
                hash = "sha256-dyfuAoC0TqHWM5YvSZQvN/PH7G1wTSLhCKUiNmYyfDI=";
              }
            ];
      in
      {
        checks = {
          build = hdr-plus;

          e2e =
            pkgs.runCommand "hdr-plus-e2e"
              {
                nativeBuildInputs = [
                  hdr-plus
                  pkgs.file
                ];
              }
              ''
                mkdir burst
                ${pkgs.lib.concatMapStrings (f: "ln -s ${f} burst/${f.name}\n") sampleBurst}
                hdrplus burst output.png ${pkgs.lib.concatMapStringsSep " " (f: f.name) sampleBurst}
                file burst/output.png | tee /dev/stderr \
                  | grep -q "PNG image data, 5496 x 3670, 8-bit/color RGB"
                touch $out
              '';
        };

        packages = {
          default = hdr-plus;
          hdr-plus = hdr-plus;
        };

        devShells.default = pkgs.mkShell {
          inputsFrom = [ hdr-plus ];

          packages = with pkgs; [
            clang-tools
          ];
        };
      }
    );
}
