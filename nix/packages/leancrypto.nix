# Copyright (C) Archit Gupta <archit@accelbread.com>
# SPDX-License-Identifier: AGPL-3.0-or-later
{
  lib,
  stdenv,
  fetchFromGitHub,
  meson,
  ninja,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "leancrypto";
  version = "1.9.1";

  src = fetchFromGitHub {
    owner = "smuellerDD";
    repo = "leancrypto";
    tag = "v${finalAttrs.version}";
    hash = "sha256-7+GWgGJsclKUegFKByVIlQ+71AwRljUwQrsqA5r2iZQ=";
  };

  outputs = [
    "out"
    "dev"
  ];

  strictDeps = true;
  nativeBuildInputs = [
    meson
    ninja
  ];

  postPatch = "patchShebangs .";
  mesonFlags = [ "-Dapps=disabled" ];

  doCheck = true;
  mesonCheckFlags = [ "--suite=regression" ];

  postInstall = ''
    ${lib.optionalString (!stdenv.hostPlatform.isStatic) ''
      rm "$out/lib/libleancrypto.a" "$out/lib/libleancrypto-fips.a"
    ''}
  '';

  meta = {
    description = "Cryptographic library providing post-quantum algorithms";
    homepage = "https://leancrypto.org";
    # Using the BSD grants for dual-licensed code.
    license =
      with lib.licenses;
      AND [
        bsd2
        bsd3
        asl20
        cc0
        isc
        mit
      ];
    platforms = lib.platforms.linux;
  };
})
