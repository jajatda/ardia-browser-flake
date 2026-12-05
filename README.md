# ardia-browser-flake

A Nix Flake packaging official Linux (`x86_64-linux`) release binaries of [Ardia Browser](https://github.com/ardia-browser/ardia) for declarative installation on NixOS and other Nix environments.

> **Note:** This flake wraps official upstream release tarballs (`.tar.xz` / `.tar.gz`, including nightly/pre-release builds) without compiling from source, and currently supports **`x86_64-linux`** only.

## Features

- **Prebuilt binaries:** Fetches official `ardia-browser/ardia` release archives and patches runtime dependencies using `autoPatchelfHook`, `wrapGAppsHook3`, and `addDriverRunpath`.
- **Desktop integration:** Installs `.desktop` entries and application icons.
- **Automatic Wayland support:** Automatically passes `--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations` when both `NIXOS_OZONE_WL` and `WAYLAND_DISPLAY` are set.
- **Custom CLI flags:** Supports a `commandLineArgs` parameter via `.override` to append custom command-line arguments.
- **Single `nixpkgs` input:** Supports `inputs.nixpkgs.follows = "nixpkgs"` so consumer flakes avoid pulling a separate `nixpkgs` copy.
- **Daily auto-update:** Includes a GitHub Actions workflow (`.github/workflows/update.yml`) that checks for new upstream releases daily at `03:00 UTC` (or manually via `workflow_dispatch`), updates `package.nix`, verifies `nix build .#default`, and commits the update.

---

## Try Without Installing

Run Ardia Browser directly with `nix run`:

```bash
nix run github:jajatda/ardia-browser-flake
```

---

## Usage on NixOS

Add `ardia-browser` to the `inputs` in your NixOS system `flake.nix`:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    ardia-browser = {
      url = "github:jajatda/ardia-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, ... }@inputs: {
    nixosConfigurations.<hostname> = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit inputs; };
      modules = [
        ./configuration.nix
      ];
    };
  };
}
```

Then install it using one of the options below.

### Option 1: Using `overlays.default` (Recommended)

Apply the overlay in your NixOS configuration (e.g., `configuration.nix`) and add `pkgs.ardia-browser`:

```nix
{ pkgs, inputs, ... }:
{
  nixpkgs.overlays = [
    inputs.ardia-browser.overlays.default
  ];

  environment.systemPackages = with pkgs; [
    ardia-browser
  ];
}
```

### Option 2: Using `packages` directly

If you prefer not to use an overlay, reference the package output directly in `configuration.nix`:

```nix
{ inputs, ... }:
{
  environment.systemPackages = [
    inputs.ardia-browser.packages.x86_64-linux.default
  ];
}
```

### Using with Home Manager

If you use Home Manager (with `inputs` passed via `extraSpecialArgs`), add it to `home.packages`:

```nix
{ pkgs, inputs, ... }:
{
  home.packages = [
    # Using packages directly:
    inputs.ardia-browser.packages.x86_64-linux.default

    # Or, if nixpkgs.overlays is enabled:
    # pkgs.ardia-browser
  ];
}
```

---

## Additional Configuration

### Wayland / XWayland Support

On non-GPUI builds, the wrapper automatically enables Ozone Wayland flags when both `NIXOS_OZONE_WL` and `WAYLAND_DISPLAY` are set. On GPUI builds (`libardia_app.so`, `0.2.50-nightly.5`+), upstream currently runs through XWayland (`--ozone-platform=x11`), so the wrapper avoids injecting conflicting Ozone Wayland flags.

If you want `NIXOS_OZONE_WL` enabled system-wide on NixOS anyway, add the following to `configuration.nix`:

```nix
{
  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
  };
}
```

### Passing Custom CLI Arguments (`commandLineArgs`)

You can pass extra flags to `ardia` by overriding the package:

```nix
{ pkgs, ... }:
{
  environment.systemPackages = [
    (pkgs.ardia-browser.override {
      commandLineArgs = "--enable-features=VaapiVideoDecoder";
    })
  ];
}
```

*(Note: calling `.override` on `pkgs.ardia-browser` assumes `overlays.default` is enabled; otherwise, call `.override` on `inputs.ardia-browser.packages.x86_64-linux.ardia-browser`.)*

### Updating on NixOS

To update your system flake lockfile to the latest version in this repository:

```bash
nix flake update ardia-browser
sudo nixos-rebuild switch --flake .#<hostname>
```

---

## Flake Outputs

| Output | Description |
| --- | --- |
| `packages.x86_64-linux.ardia-browser` | Ardia Browser package (`ardia`) |
| `packages.x86_64-linux.default` | Alias for `packages.x86_64-linux.ardia-browser` |
| `overlays.default` | Overlay exposing `pkgs.ardia-browser` |

## Local Development & Build

Clone this repository, build the package, and verify the binary:

```bash
git clone https://github.com/jajatda/ardia-browser-flake.git
cd ardia-browser-flake
nix build .#default
./result/bin/ardia --version
```

To manually check for or pull the latest upstream release into `package.nix`:

```bash
./update.sh           # Check, update package.nix, and verify build
./update.sh --check   # Check for updates without modifying files
./update.sh --no-build # Update package.nix without running nix build
```

## Repository Structure

- `flake.nix` — Flake inputs and outputs (`packages` and `overlays`).
- `package.nix` — `stdenv.mkDerivation` packaging definition for Ardia Browser.
- `update.sh` — Manual update script to fetch the latest upstream release and update `package.nix`.
- `.github/workflows/update.yml` — GitHub Actions workflow for automated updates from `ardia-browser/ardia` releases.
