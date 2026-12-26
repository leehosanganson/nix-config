{ config, lib, pkgs, ... }:
# Runs the Factory Worker's Linux machine (hosts/factory-vm) on this Mac and hands it the secrets it needs.
let
  home = "${config.home.homeDirectory}/factory-vm";
  token = config.sops.secrets."anthropic-oat".path;

  machine = pkgs.writeShellApplication {
    name = "factory-vm";
    runtimeInputs = [ pkgs.lima ];
    text = ''
      if [[ ! -d "$LIMA_HOME/factory" ]]; then
        limactl create --tty=false --name=factory ${./factory-vm.yaml}
      fi
      exec limactl start --tty=false --foreground factory
    '';
  };

  sendToken = pkgs.writeShellApplication {
    name = "factory-send-claude-token";
    runtimeInputs = [ pkgs.openssh ];
    text = ''
      [[ -s ${token} ]] || { echo "sops has not decrypted the token yet"; exit 1; }
      ssh -p 60022 -o BatchMode=yes -o ConnectTimeout=20 -o HostKeyAlias=factory-vm \
        -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=${home}/known_hosts \
        ansonlee@127.0.0.1 sudo factory-receive-claude-token < ${token}
    '';
  };

  waitForStore = program: [ "/bin/sh" "-c" "/bin/wait4path /nix/store && exec ${lib.getExe program}" ];
in
{
  sops.secrets."anthropic-oat" = { };

  launchd.agents = {
    factory-vm = {
      enable = true;
      config = {
        Label = "io.factory.worker-vm";
        ProgramArguments = waitForStore machine;
        EnvironmentVariables = {
          LIMA_HOME = "${home}/state";
          PATH = "/usr/bin:/bin:/usr/sbin:/sbin";
        };
        RunAtLoad = true;
        KeepAlive = true;
        ThrottleInterval = 30;
        ExitTimeOut = 120;
        ProcessType = "Interactive";
        StandardOutPath = "${home}/vm.log";
        StandardErrorPath = "${home}/vm.log";
      };
    };

    # Every hour, so a new token reaches the machine by itself. The machine keeps the old file when nothing changed.
    factory-secrets = {
      enable = true;
      config = {
        Label = "io.factory.worker-secrets";
        ProgramArguments = waitForStore sendToken;
        RunAtLoad = true;
        StartInterval = 3600;
        ProcessType = "Background";
        StandardOutPath = "${home}/secrets.log";
        StandardErrorPath = "${home}/secrets.log";
      };
    };
  };
}
