{
  lib,
  apple-sdk_27,
  jq,
  open-apple-macros,
  stdenv,
  swift,
  swiftpm,
  topBarKit,
}:

/**
  Build a top bar from Swift sources that use TopBarKit.

  This is `stdenv.mkDerivation` with the following differences, so phases, hooks, `patches`, and other attributes work
  as usual, starting in the directory of the bar's sources.

  # Inputs

  `name`, or `pname` and `version`
  : `name` or `pname` is also the name of the executable.

  `src`
  : A Swift file, or a directory of them, containing the `@main` `TopBar`. A `Package.swift` in the directory is
    replaced.

  `swiftpmFlags` (optional)
  : Additional flags for `swift build`.
*/
lib.extendMkDerivation {
  constructDrv = stdenv.mkDerivation;

  extendDrvArgs =
    finalAttrs:
    {
      nativeBuildInputs ? [ ],
      buildInputs ? [ ],
      swiftpmFlags ? [ ],
      meta ? { },
      ...
    }@args:
    let
      executable = finalAttrs.pname or finalAttrs.name;
    in
    {
      strictDeps = true;
      __structuredAttrs = true;

      nativeBuildInputs = [
        jq
        swift
        swiftpm
      ]
      ++ nativeBuildInputs;

      buildInputs = [
        apple-sdk_27
        # Replaces the SwiftUI macro plugins, which Apple ships only with Xcode.
        open-apple-macros
      ]
      ++ buildInputs;

      # Tried only for sources that stdenv can't unpack by itself.
      unpackCmd =
        args.unpackCmd or ''
          [[ "$curSrc" == *.swift ]] && install -Dm644 "$curSrc" "source/$(stripHash "$curSrc")"
        '';

      configurePhase =
        args.configurePhase or ''
          runHook preConfigure

          # SwiftPM rejects a package that supports older systems than its dependencies do.
          minimumMacOS=$(
            swift package --disable-sandbox --package-path ${topBarKit} --scratch-path "$TMPDIR/topbarkit" dump-package |
              jq -er '.platforms[] | select(.platformName == "macos").version'
          )

          cat > Package.swift <<EOF
          // swift-tools-version: 6.0

          import PackageDescription

          let package = Package(
              name: "${executable}",
              platforms: [.macOS("$minimumMacOS")],
              products: [
                  .executable(name: "${executable}", targets: ["${executable}"])
              ],
              dependencies: [
                  .package(name: "TopBarKit", path: "${topBarKit}")
              ],
              targets: [
                  .executableTarget(
                      name: "${executable}",
                      dependencies: [
                          .product(name: "TopBarKit", package: "TopBarKit"),
                          .product(name: "TopBarKitBuiltins", package: "TopBarKit"),
                      ],
                      path: "."
                  )
              ]
          )
          EOF

          runHook postConfigure
        '';

      # SwiftPM's default build system links without DEVELOPER_DIR in the environment, which makes the clang of nixpkgs
      # fall back to its default SDK and record that SDK's version in the executable.
      swiftpmFlags = [
        "--build-system"
        "native"
      ]
      ++ swiftpmFlags;

      meta = {
        mainProgram = executable;
        platforms = [ "aarch64-darwin" ];
      }
      // meta;
    };
}
