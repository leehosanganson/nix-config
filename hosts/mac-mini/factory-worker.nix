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
      ssh -p 60022 -o BatchMode=yes -o ConnectTimeout=20 -o ServerAliveInterval=30 -o HostKeyAlias=factory-vm \
        -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=${home}/known_hosts \
        ansonlee@127.0.0.1 sudo factory-receive-claude-token < ${token}
    '';
  };

  # A path that stays the same, so an update of lima or of a script does not make launchd restart the machine.
  run = program:
    let path = "${config.home.profileDirectory}/bin/${program.name}";
    in [ "/bin/sh" "-c" "/bin/wait4path ${path} && exec ${path}" ];
in
{
  sops.secrets."anthropic-oat" = { };

  home.packages = [ machine sendToken ];
  home.file."factory-vm/.keep".text = "";

  launchd.agents = {
    factory-vm = {
      enable = true;
      config = {
        Label = "io.factory.worker-vm";
        ProgramArguments = run machine;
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
        ProgramArguments = run sendToken;
        RunAtLoad = true;
        StartInterval = 3600;
        ProcessType = "Background";
        StandardOutPath = "${home}/secrets.log";
        StandardErrorPath = "${home}/secrets.log";
      };
    };
  };
}
