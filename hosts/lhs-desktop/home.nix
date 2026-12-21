{ pkgs, inputs, ... }:

{
  programs.home-manager.enable = true;
  home = {
    username = "ansonlee";
    stateVersion = "25.11";
    homeDirectory = "/home/ansonlee";
  };

  xdg.userDirs = {
    enable = true;
    createDirectories = true;
    setSessionVariables = true;
  };

  imports = [
    ../../modules/home/core
    ./variables.nix
    ./sops.nix

    # Applications
    ../../modules/home/apps/yazi.nix
    ../../modules/home/apps/dev.nix
    ../../modules/home/apps/herdr.nix
    ../../modules/home/apps/k8s.nix
    ../../modules/home/apps/syncthing.nix
    ../../modules/home/apps/moonlight-mic.nix

    # Desktop
    ../../modules/home/desktop/hyprland
    ../../modules/home/gui/hyprland-gui.nix
  ];

  # Applications
  home.packages = with pkgs; [
    ghostty
    (google-chrome.override { commandLineArgs = "--disable-background-timer-throttling --disable-renderer-backgrounding"; })
    discord
    (obsidian.override { electron = electron_43; }) # Electron 45 crashes Obsidian 1.15 (frame.origin)
    piper
    bitwarden-desktop
    steam
    inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.default
    pear-desktop
    feishin
    devpod
    github-copilot-cli
    runelite
    zathura
    vlc
    gthumb
  ];
}
