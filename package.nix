{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  wrapGAppsHook3,
  makeShellWrapper,
  addDriverRunpath,
  adwaita-icon-theme,
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  atk,
  cairo,
  coreutils,
  cups,
  dbus,
  expat,
  fontconfig,
  freetype,
  gdk-pixbuf,
  glib,
  gnugrep,
  gsettings-desktop-schemas,
  gtk3,
  libdrm,
  libexif,
  libgbm,
  libglvnd,
  libkrb5,
  libpulseaudio,
  libsecret,
  libva,
  libx11,
  libxcb,
  libxcomposite,
  libxcursor,
  libxdamage,
  libxext,
  libxfixes,
  libxi,
  libxkbcommon,
  libxrandr,
  libxrender,
  libxscrnsaver,
  libxshmfence,
  libxtst,
  nspr,
  nss,
  pango,
  pciutils,
  pipewire,
  systemdLibs,
  util-linux,
  vulkan-loader,
  wayland,
  xdg-utils,
  commandLineArgs ? "",
}:

let
  pname = "ardia-browser";
  version = "0.2.50-nightly.5";
  url = "https://github.com/ardia-browser/ardia/releases/download/v0.2.50-nightly.5/Ardia-0.2.50-nightly.5-linux-x64.tar.xz";
  hash = "sha256-2/k5o+GFeujg+ZLianp6lMZ/0NBt4EG920mfqNv1CiQ=";

  runtimeLibs = [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    atk
    cairo
    cups
    dbus
    expat
    fontconfig
    freetype
    gdk-pixbuf
    glib
    gtk3
    libdrm
    libexif
    libgbm
    libglvnd
    libkrb5
    libpulseaudio
    libsecret
    libva
    libx11
    libxcb
    libxcomposite
    libxcursor
    libxdamage
    libxext
    libxfixes
    libxi
    libxkbcommon
    libxrandr
    libxrender
    libxscrnsaver
    libxshmfence
    libxtst
    nspr
    nss
    pango
    pciutils
    pipewire
    stdenv.cc.cc.lib
    systemdLibs
    vulkan-loader
    wayland
  ];
in
stdenv.mkDerivation {
  inherit pname version;

  src = fetchurl {
    inherit url hash;
  };

  dontConfigure = true;
  dontBuild = true;
  doInstallCheck = true;

  nativeBuildInputs = [
    autoPatchelfHook
    (wrapGAppsHook3.override { makeWrapper = makeShellWrapper; })
    addDriverRunpath
  ];

  buildInputs = [
    adwaita-icon-theme
    gsettings-desktop-schemas
  ] ++ runtimeLibs;

  appendRunpaths = [
    "${addDriverRunpath.driverLink}/lib"
  ];

  # Qt theme shims are optional (only dlopen'd under KDE Plasma)
  autoPatchelfIgnoreMissingDeps = [
    "libQt5Core.so.5"
    "libQt5Gui.so.5"
    "libQt5Widgets.so.5"
    "libQt6Core.so.6"
    "libQt6Gui.so.6"
    "libQt6Widgets.so.6"
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/bin $out/lib $out/share/applications

    cp -a bin/ardia $out/bin/ardia
    chmod 0755 $out/bin/ardia

    cp -a lib/ardia $out/lib/ardia

    cp -a share/applications/ardia*.desktop $out/share/applications/
    substituteInPlace $out/share/applications/ardia*.desktop \
      --replace-fail "Exec=ardia " "Exec=$out/bin/ardia "

    if [ -d share/icons ]; then
      cp -a share/icons $out/share/icons
    fi

    runHook postInstall
  '';

  preFixup = ''
    gappsWrapperArgs+=(
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs}
      --prefix XDG_DATA_DIRS : "${addDriverRunpath.driverLink}/share"
      --suffix PATH : ${
        lib.makeBinPath [
          coreutils
          gnugrep
          util-linux
          xdg-utils
        ]
      }
      ${lib.optionalString (commandLineArgs != "") "--add-flags ${lib.escapeShellArg commandLineArgs}"}
    )
    # GPUI builds (libardia_app.so) force XWayland (--ozone-platform=x11) in ardia-launch;
    # avoid injecting conflicting Wayland Ozone flags on those builds.
    if [ ! -f "$out/lib/ardia/libardia_app.so" ]; then
      gappsWrapperArgs+=(
        --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations}}"
      )
    fi
  '';

  installCheckPhase = ''
    runHook preInstallCheck
    $out/lib/ardia/chrome --version
    runHook postInstallCheck
  '';

  meta = {
    description = "Ardia Browser packaged from official Linux release binaries";
    homepage = "https://github.com/ardia-browser/ardia";
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "ardia";
  };
}
