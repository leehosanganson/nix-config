# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{ pkgs, ... }:

{
  system.stateVersion = "25.11";

  imports =
    [
      ./variables.nix
      ./factory-worker.nix
      ../../modules/nixos/gaming.nix

      # IME
      ../../modules/ime
      ../../modules/ime/jp.nix
      ../../modules/ime/zh.nix

      ../../modules/nixos/hyprland.nix

      # Don't change
      ../../modules/common.nix
      ../../modules/ssh/authorized-keys.nix
      ../../modules/nixos/core.nix
      ./hardware-configuration.nix
    ];

  # Bootloader
  boot = {
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
      timeout = 0;
    };

    extraModprobeConfig = ''
      options iwlwifi power_save=0
      options iwlmvm power_scheme=1
    '';

    kernelPackages = pkgs.linuxPackages_latest;

    kernelModules = [
      "thunderbolt"
      "usb4"
      "amdgpu"
      "ntsync"
    ];

    initrd = {
      kernelModules = [
        "amdgpu"
        "thunderbolt"
      ];
    };

    kernelParams = [
      # Quiet boot
      "rd.systemd.show_status=false"
      "rd.udev.log_level=3"
      "udev.log_priority=3"
      "usbhid.mousepoll=2"
      "boot.shell_on_fail"
    ];

    consoleLogLevel = 0;

    # Graphical Splash boot
    plymouth.enable = true;
  };

  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = false;
    };
  };

  # Mouse
  services.ratbagd.enable = true;

  # Networking
  networking = {
    hostName = "lhs-desktop"; # Define your hostname.
    networkmanager = {
      enable = true;
      wifi.powersave = false;
    };
  };

  # Hardware
  hardware = {
    enableAllFirmware = true;
    graphics = {
      enable = true;
      enable32Bit = true;
    };
    bluetooth = {
      enable = true;
      powerOnBoot = true;
    };
  };

  # Locale
  time.timeZone = "Europe/London";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "en_GB.UTF-8";
    LC_IDENTIFICATION = "en_GB.UTF-8";
    LC_MEASUREMENT = "en_GB.UTF-8";
    LC_MONETARY = "en_GB.UTF-8";
    LC_NAME = "en_GB.UTF-8";
    LC_NUMERIC = "en_GB.UTF-8";
    LC_PAPER = "en_GB.UTF-8";
    LC_TELEPHONE = "en_GB.UTF-8";
    LC_TIME = "en_GB.UTF-8";
  };

  # Virtualisation
  virtualisation.docker = {
    enable = true;
    autoPrune.enable = true;
  };
}
