# Copyright (C) Archit Gupta <archit@accelbread.com>
# SPDX-License-Identifier: AGPL-3.0-or-later
{
  stdenvNoCC,
  fetchFromGitHub,
  adwaita-icon-theme,
}:
stdenvNoCC.mkDerivation (final: {
  pname = "gnome-accent-directories";
  version = "0-unstable-2026-11-29";

  src = fetchFromGitHub {
    owner = "taiwbi";
    repo = final.pname;
    rev = "abc393c2f0c341ffcb1f9a2ae7b0fdc551c64ab4";
    hash = "sha256-x9sIl8bzGq+KAibjxcjYnIY4aY06glXRcTjhXW/CRQY=";
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -d $out/share/icons/
    cp -r icons/* $out/share/icons/

    runHook postInstall
  '';
})
