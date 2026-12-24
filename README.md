# TopBarKit

## Building with Nix

The flake provides `lib.buildTopBar`, which builds a bar from your Swift sources without Xcode or a `Package.swift`.
It supports Apple silicon only.

```nix
{
  inputs.topbarkit.url = "github:ryota2357/TopBarKit";

  outputs =
    { topbarkit, ... }:
    {
      packages.aarch64-darwin.mybar = topbarkit.lib.buildTopBar {
        name = "mybar"; # The executable is installed as `bin/mybar`.
        src = ./mybar.swift; # Or a directory of Swift files.
      };
    };
}
```

`TopBarKit` and `TopBarKitBuiltins` are available to import. `buildTopBar` also accepts the attributes of
`stdenv.mkDerivation`, such as `version`, `patches`, and `postPatch`, which apply to your sources.
