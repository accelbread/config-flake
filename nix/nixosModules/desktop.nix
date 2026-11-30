# Copyright (C) Archit Gupta <archit@accelbread.com>
# SPDX-License-Identifier: AGPL-3.0-or-later
{
  config,
  pkgs,
  lib,
  inputs,
  flake,
  ...
}:
let
  inherit (lib)
    attrValues
    escapeShellArgs
    getExe
    optional
    singleton
    ;

  desktopBackgrounds = pkgs.writeTextFile {
    name = "desktop-backgrounds";
    text = ''
      <?xml version="1.0"?>
      <!DOCTYPE wallpapers SYSTEM "gnome-wp-list.dtd">
      <wallpapers>
        <wallpaper>
          <name>Catbox</name>
          <filename>${flake.src + /assets/desktop.svg}</filename>
          <options>scaled</options>
          <shade_type>solid</shade_type>
          <pcolor>#7767B2</pcolor>
        </wallpaper>
      </wallpapers>
    '';
    destination = "/share/gnome-background-properties/custom_backgrounds.xml";
  };
in
{
  imports = [
    inputs.self.nixosModules.common
    inputs.self.nixosModules.home
    inputs.self.nixosModules.syncthing
    inputs.self.nixosModules.dconf
  ];

  nix = {
    settings = {
      keep-outputs = true;
      extra-sandbox-paths =
        let
          inherit (config.programs) ccache;
        in
        optional ccache.enable ccache.cacheDir;
    };
    daemonCPUSchedPolicy = "idle";
  };

  system.extraDependencies = attrValues flake.outputs'.devShells;

  hardware = {
    graphics.enable = true;
    bluetooth.settings.General = {
      Experimental = true;
      KernelExperimental = true;
      Privacy = "limited-device";
    };
    steam-hardware.enable = true;
  };

  boot = {
    kernelParams = [
      "quiet"
      "rd.udev.log_level=3"
    ];
    kernelModules = [ "ntsync" ];
    consoleLogLevel = 3;
    plymouth = {
      enable = true;
      font = "${pkgs.adwaita-fonts}/share/fonts/Adwaita/AdwaitaSans-Regular.ttf";
      extraConfig = ''
        UseSimpledrm=1
        DeviceScale=2
      '';
      logo =
        pkgs.runCommand "boot_logo.png" { }
          "${getExe pkgs.resvg} ${flake.src + /assets/boot_logo.svg} $out";
    };
    binfmt.emulatedSystems = [ "aarch64-linux" ];
  };

  services = {
    pipewire = {
      enable = true;
      pulse.enable = true;
      alsa.enable = true;
    };
    desktopManager.gnome.enable = true;
    displayManager.gdm.enable = true;
    clight.settings = {
      backlight = {
        no_smooth_transition = true;
        ac_timeouts = [
          10
          10
          10
        ];
      };
      keyboard.disabled = true;
      gamma.disabled = true;
      dimmer.disabled = true;
      dpms.disabled = true;
      screen.disabled = true;
    };
    flatpak.enable = true;
    # uaccess rules must come before 73-seat-late.rules
    udev.packages = lib.singleton (
      pkgs.writeTextFile {
        name = "usb-disk-udev-rules";
        destination = "/etc/udev/rules.d/70-usb-disks.rules";
        text = ''
          SUBSYSTEMS=="usb", SUBSYSTEM=="block", TAG+="uaccess"
        '';
      }
    );
    gnome = {
      gcr-ssh-agent.enable = false;
      tinysparql.enable = false;
      localsearch.enable = false;
      gnome-browser-connector.enable = false;
      gnome-initial-setup.enable = false;
      gnome-remote-desktop.enable = false;
      gnome-user-share.enable = false;
      rygel.enable = false;
    };
    dleyna.enable = false;
    orca.enable = false;
    xserver.xkb.options = "terminate:ctrl_alt_bksp,compose:caps";
  };

  systemd = {
    packages = [ pkgs.usbguard-notifier ];
    user.services = {
      usbguard-notifier = {
        wantedBy = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
      };
      "org.gnome.SettingsDaemon.UsbProtection".enable = false;
    };
    tmpfiles.settings.preservation = {
      "/var/lib/colord".d = {
        user = "colord";
        group = "colord";
        mode = "0755";
      };
      "/home/archit".d = {
        user = "archit";
        group = "users";
        mode = "0755";
      };
    };
    services = {
      colord.path = [ pkgs.argyllcms ];
      # Remove when bluez removes AF_ALG use
      bluetooth-generate-irk = {
        description = "Generate missing Bluetooth IRKs";
        wantedBy = [ "bluetooth.service" ];
        before = [ "bluetooth.service" ];
        after = [ "local-fs.target" ];
        path = [ pkgs.bluez ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
        };
        script = ''
          shopt -s nullglob
          for dev in /sys/class/bluetooth/hci*; do
            hci=$(basename "$dev")
            mac=$(hciconfig "$hci" | grep -oP 'BD Address: \K[0-9A-F:]+')
            if [[ -z "$mac" ]]; then
              echo "Could not get address for $hci"
              continue
            fi
            adapter="/var/lib/bluetooth/$mac"
            identity="$adapter/identity"
            if [[ -f "$identity" ]]; then
              continue
            fi
            mkdir -p "$adapter"
            irk=$(${pkgs.coreutils}/bin/head -c 16 /dev/urandom | \
                    ${pkgs.xxd}/bin/xxd -p -c 32)
            echo "[General]"$'\n'"IdentityResolvingKey=$irk" > "$identity"
            chmod 600 "$identity"
            echo "Generated IRK for $mac"
          done
        '';
      };
    };
  };

  security = {
    polkit.extraConfig = builtins.readFile ./misc/polkit-udisks2.js;
    wrappers.poop = {
      owner = "root";
      group = "root";
      source = "${pkgs.poop}/bin/poop";
      capabilities = "cap_perfmon+p";
    };
    pam.loginLimits = [
      {
        domain = "@audio";
        item = "memlock";
        type = "-";
        value = "unlimited";
      }
      {
        domain = "@audio";
        item = "rtprio";
        type = "-";
        value = "95";
      }
      {
        domain = "@audio";
        item = "nice";
        type = "-";
        value = "-19";
      }
    ];
  };

  programs = {
    ccache.enable = true;
    bash.enableLsColors = false;
    wireshark = {
      enable = true;
      package = pkgs.wireshark;
    };
    yubikey-touch-detector = {
      enable = true;
      unixSocket = false;
    };
  };

  xdg.portal.xdgOpenUsePortal = true;

  i18n.inputMethod.ibus.waylandFrontend = true;

  location.provider = "geoclue2";

  qt = {
    enable = true;
    platformTheme = "gnome";
    style = "adwaita-dark";
  };

  environment = {
    gnome.excludePackages = [
      pkgs.epiphany
      pkgs.gnome-backgrounds
      pkgs.gnome-music
      pkgs.gnome-tour
      pkgs.simple-scan
    ];
    sessionVariables = {
      # Used by nautilus thumbnailing
      GST_PLUGIN_SYSTEM_PATH_1_0 =
        lib.makeSearchPathOutput "lib" "lib/gstreamer-1.0"
          [
            pkgs.gst_all_1.gst-plugins-base
            pkgs.gst_all_1.gst-plugins-good
            pkgs.gst_all_1.gst-plugins-ugly
            pkgs.gst_all_1.gst-plugins-bad
            pkgs.gst_all_1.gst-plugins-rs
            pkgs.gst_all_1.gst-libav
          ];
      QT_QPA_PLATFORM = "wayland";
      QT_WAYLAND_DECORATION = "adwaita";
    };
    systemPackages = [
      pkgs.gnome-accent-directories
      pkgs.adw-gtk3
      pkgs.qadwaitadecorations
      pkgs.qadwaitadecorations-qt6
      pkgs.gnome-epub-thumbnailer
      desktopBackgrounds
    ];
    extraSetup = ''
      icon_source=${pkgs.morewaita-icon-theme}/share/icons/MoreWaita
      icon_target=$out/share/icons/MoreWaita
      install -Dm644 "$icon_source/index.theme" "$icon_target/index.theme"
      {
        find -L "$out" ${escapeShellArgs config.users.users.archit.packages} \
          -maxdepth 3 -path '*/share/applications/*.desktop' -type f \
          -exec sed -n 's/^Icon=//p' {} +
        echo com.valvesoftware.Steam
      } | while IFS= read -r icon; do
        for file in "$icon_source"/{scalable,symbolic}/apps/{"$icon","$icon-symbolic"}.svg; do
          if [ -f "$file" ]; then
            install -Dm644 "$file" "$icon_target/''${file#"$icon_source/"}"
          fi
        done
      done
    '';
    wordlist = {
      enable = true;
      lists.WORDLIST = [
        "${pkgs.scowl}/share/dict/words.txt"
        "${pkgs.miscfiles}/share/web2"
      ];
    };
    etc = {
      "nixos/flake.nix".source = pkgs.runCommandLocal "flake-symlink" { } ''
        ln -s "/home/archit/Projects/config-flake/flake.nix" $out
      '';
      "flatpak/remotes.d/flathub.flatpakrepo".source = pkgs.fetchurl {
        url = "https://dl.flathub.org/repo/flathub.flatpakrepo";
        hash = "sha256-M3HdJQ5h2eFjNjAHP+/aFTzUQm9y9K+gwzc64uj+oDo=";
      };
    };
  };

  ab = {
    desktop = true;
    dconf = with lib.gvariant; {
      gdm."org/gnome/login-screen".logo = "${flake.src + /assets/boot_logo.svg}";
      all = {
        "org/gnome/desktop/interface" = {
          clock-format = "12h";
          clock-show-weekday = true;
          color-scheme = "prefer-dark";
          gtk-theme = "adw-gtk3-dark";
          locate-pointer = true;
          accent-color = "purple";
          icon-theme = "Adwaita-Purple";
        };
        "org/gnome/desktop/media-handling" = {
          automount = false;
          autorun-never = true;
        };
        "org/gnome/desktop/peripherals/mouse" = {
          accel-profile = "flat";
        };
        "org/gnome/desktop/peripherals/touchpad" = {
          natural-scroll = true;
        };
        "org/gnome/desktop/session" = {
          idle-delay = mkUint32 180;
        };
        "org/gnome/settings-daemon/plugins/color" = {
          night-light-enabled = true;
          night-light-temperature = mkUint32 4226;
          night-light-schedule-automatic = false;
          night-light-schedule-from = 20.0;
          night-light-schedule-to = 8.0;
        };
      };
    };
  };

  preservation.preserveAt = {
    state.files = singleton {
      file = "/var/lib/colord/mapping.db";
      user = "colord";
      group = "colord";
    };
    cache.directories = [
      {
        directory = "/var/lib/bluetooth/";
        mode = "0700";
      }
      {
        directory = "/var/cache/ccache";
        mode = "0770";
        group = "nixbld";
      }
      {
        directory = "/var/lib/flatpak";
        mode = "0755";
      }
    ];
  };
}
