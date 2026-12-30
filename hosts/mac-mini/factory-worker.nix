{ config, lib, pkgs, ... }:
# Runs the Factory Worker's Linux machine (homelab nixos/factory-worker/vm) on this Mac and hands it the secrets it needs.
let
  home = "${config.home.homeDirectory}/factory-vm";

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

  sendSecrets = pkgs.writeShellApplication {
    name = "factory-send-secrets";
    runtimeInputs = [ pkgs.openssh ];
    text = ''
      failed=0
      send() {
        [[ -s $2 ]] || { echo "sops has not decrypted $1 yet"; failed=1; return; }
        ssh -p 60022 -o BatchMode=yes -o ConnectTimeout=20 -o ServerAliveInterval=30 -o HostKeyAlias=factory-vm \
          -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=${home}/known_hosts \
          ansonlee@127.0.0.1 sudo "factory-receive-$1" < "$2" || { echo "$1 was not sent"; failed=1; }
      }
      send claude-token ${config.sops.secrets."anthropic-oat".path}
      send gateway-key ${config.sops.secrets."litellm-pi-api-key".path}
      exit "$failed"
    '';
  };

  # A path that stays the same, so an update of lima or of a script does not make launchd restart the machine.
  run = program:
    let path = "${config.home.profileDirectory}/bin/${program.name}";
    in [ "/bin/sh" "-c" "/bin/wait4path ${path} && exec ${path}" ];
in
{
  sops.secrets."anthropic-oat" = { };
  sops.secrets."litellm-pi-api-key" = { };

  home.packages = [ machine sendSecrets ];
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

    # Every hour, so a new key reaches the machine by itself. The machine keeps the old file when nothing changed.
    factory-secrets = {
      enable = true;
      config = {
        Label = "io.factory.worker-secrets";
        ProgramArguments = run sendSecrets;
        RunAtLoad = true;
        StartInterval = 3600;
        ProcessType = "Background";
        StandardOutPath = "${home}/secrets.log";
        StandardErrorPath = "${home}/secrets.log";
      };
    };
  };
}
