# Project Plan: Ardia Browser Nix Flake

## 1. Goal & Scope
Membuat repositori Nix Flake mandiri (`ardia-browser-flake`) untuk membungkus binary rilis siap pakai (`.tar.xz` atau `.tar.gz`) dari upstream `ardia-browser/ardia` agar dapat diinstal secara deklaratif di NixOS (`x86_64-linux`).

## 2. Technical Constraints & Requirements
* **No Source Compilation:** Ekstrak dan bungkus binary rilis resmi dari GitHub Releases (`ardia-browser/ardia`), jangan compile dari source code.
* **Binary Patching & Runtime:** Gunakan `autoPatchelfHook` dan `wrapGAppsHook3` untuk menyuntikkan dynamic linker serta shared libraries standar Chromium/Electron (GTK3, NSS, NSPR, ALSA, PulseAudio, Mesa, DRM, libX11/XCB, Wayland, systemd).
* **Wayland Compatibility:** Pastikan wrapper binary menyertakan flag Ozone Wayland (`--ozone-platform-hint=auto` dan `--enable-features=WaylandWindowDecorations`) saat `NIXOS_OZONE_WL` dan `WAYLAND_DISPLAY` aktif.
* **Desktop Integration:** Sertakan `.desktop` entry dan instalasi ikon aplikasi ke `$out/share/icons/hicolor/` jika tersedia di dalam arsip.
* **Flake Outputs:**
  * `packages.x86_64-linux.ardia-browser` dan `packages.x86_64-linux.default`.
  * `overlays.default` yang mengekspos `pkgs.ardia-browser`.
  * Gunakan `nixpkgs` tunggal sebagai input agar flake konsumen dapat memakai `inputs.nixpkgs.follows = "nixpkgs"` tanpa menarik salinan nixpkgs terpisah.

## 3. Repository Structure
* `flake.nix` — Definisi input dan output flake.
* `package.nix` — Definisi derivasi `stdenv.mkDerivation` untuk Ardia Browser.
* `.github/workflows/update.yml` — Otomasi pengecekan dan pembaruan versi rilis.

## 4. Automation Requirements (GitHub Actions)
Buat workflow `.github/workflows/update.yml` yang berjalan setiap hari (cron) dan dapat dipicu manual (`workflow_dispatch`) dengan alur berikut:
1. Kueri GitHub Releases API untuk `ardia-browser/ardia` (sertakan pre-release/nightly karena build Linux x64 sering dipublikasikan di kanal tersebut).
2. Filter rilis terbaru yang memiliki aset tarball Linux `x64` / `x86_64` (`.tar.xz` atau `.tar.gz`).
3. Bandingkan versi upstream dengan `version` saat ini di `package.nix`; hentikan job jika sudah sama.
4. Hitung SRI `sha256` hash baru menggunakan `nix-prefetch-url` dan `nix hash convert`, lalu perbarui `version`, `url`, dan `hash` di `package.nix`.
5. Jalankan `nix build .#default` untuk memverifikasi derivasi berhasil di-build sebelum melakukan commit dan push otomatis ke repositori.

## 5. Execution & Verification Steps
1. Periksa rilis terbaru di `https://github.com/ardia-browser/ardia/releases` untuk memastikan nama aset tarball Linux x64, struktur direktori hasil ekstrak, dan nama file binary utama yang akurat.
2. Implementasikan `package.nix`, `flake.nix`, dan `.github/workflows/update.yml` sesuai batasan di atas.
3. Inisialisasi Git (`git init && git add .`), lalu jalankan `nix build` secara lokal untuk memverifikasi tidak ada error *missing shared library* atau path executable yang meleset.
4. Berikan ringkasan cara mengintegrasikan flake ini ke `flake.nix` sistem NixOS utama.
