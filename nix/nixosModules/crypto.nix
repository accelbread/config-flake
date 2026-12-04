# Copyright (C) Archit Gupta <archit@accelbread.com>
# SPDX-License-Identifier: AGPL-3.0-or-later
{ lib, pkgs, ... }:
let
  cryptoEnvironment = {
    GNUTLS_SYSTEM_PRIORITY_FILE = pkgs.writeText "gnutls.config" ''
      [priorities]
      SYSTEM = ${
        lib.concatStringsSep ":" [
          "PFS"
          "-GROUP-ALL"
          "+GROUP-X448"
          "+GROUP-SECP521R1"
          "+GROUP-SECP384R1"
          "+GROUP-X25519"
          "+GROUP-SECP256R1"
        ]
      }

      [overrides]
      default-priority-string = @SYSTEM
      disabled-version = tls1.0
      disabled-version = tls1.1
      disabled-version = dtls1.0
    '';
    # Preserve upstream initialization and providers before adding TLS policy.
    OPENSSL_CONF = pkgs.writeText "openssl.cnf" ''
      .include ${pkgs.openssl.out}/etc/ssl/openssl.cnf

      [openssl_init]
      ssl_conf = ssl_configuration

      [ssl_configuration]
      system_default = tls_policy

      [tls_policy]
      Groups = ${
        lib.concatStringsSep "/" [
          "SecP384r1MLKEM1024:*X25519MLKEM768:SecP256r1MLKEM768"
          "X448:P-521:*P-384"
          "X25519:P-256"
        ]
      }
    '';
  };
in
{
  environment.sessionVariables = cryptoEnvironment;
  systemd.globalEnvironment = cryptoEnvironment;

  services.openssh.settings = {
    Ciphers = [ "aes256-gcm@openssh.com" ];
    KexAlgorithms = [ "mlkem768x25519-sha256" ];
  };

  programs.ssh.extraConfig = ''
    Ciphers aes256-gcm@openssh.com
    KexAlgorithms mlkem768x25519-sha256
  '';
}
