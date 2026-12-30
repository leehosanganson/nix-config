{ config, inputs, lib, pkgs, ... }:
let
  gatewayPort = 14000;
  tls = "/var/lib/factory-worker-tls";
  worker = "factory-worker-main.service";
  gatewayRule = "OUTPUT -d 127.0.0.1 -p tcp --dport ${toString gatewayPort} -m owner ! --uid-owner factory-worker -j REJECT";
in
{
  imports = [
    inputs.factory-worker.nixosModules.self-update
    inputs.sops-nix.nixosModules.sops
    (inputs.factory-worker.lib.worker { inherit gatewayPort; privateAgentConfig = true; })
  ];

  sops = {
    defaultSopsFile = "${inputs.secrets}/secrets.yaml";
    age.keyFile = config.home-manager.users.ansonlee.sops.age.keyFile;
    age.sshKeyPaths = [ ];
    gnupg.sshKeyPaths = [ ];
    secrets = {
      factory-remote-worker-secret = {
        owner = "factory-worker";
        restartUnits = [ worker ];
      };
      anthropic-oat = { };
      litellm-pi-api-key = { };
    };
    templates."factory-agent.env" = {
      content = "CLAUDE_CODE_OAUTH_TOKEN=${config.sops.placeholder.anthropic-oat}\n";
      restartUnits = [ worker ];
    };
    templates."factory-gateway.env" = {
      content = "LITELLM_API_KEY=${config.sops.placeholder.litellm-pi-api-key}\n";
      restartUnits = [ "haproxy.service" ];
    };
  };

  services.factory-worker.instances.main = {
    environmentFiles = [ config.sops.templates."factory-agent.env".path ];
    settings = {
      worker_id = "lhs-desktop";
      max_concurrent_jobs = 1;
      shared_secret_file = config.sops.secrets.factory-remote-worker-secret.path;
      client_cert_file = "${tls}/client.crt";
      client_key_file = "${tls}/client.key";
    };
  };

  # The entrance must trust this machine's public certificate. Never copy the Mac's key.
  systemd.services.factory-worker-tls = {
    description = "Create the Factory Worker client identity once";
    serviceConfig = {
      Type = "oneshot";
      StateDirectory = "factory-worker-tls";
      WorkingDirectory = tls;
      UMask = "0077";
    };
    script = ''
      if [ ! -e client.key ] && [ ! -e client.crt ]; then
        ${pkgs.openssl}/bin/openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc \
          -keyout new.key -out new.crt -days 365 -subj /CN=lhs-desktop \
          -addext basicConstraints=critical,CA:FALSE -addext extendedKeyUsage=clientAuth
        mv new.key client.key
        mv new.crt client.crt
      fi
      chmod 0600 client.key
      chown factory-worker:factory-worker client.key
      chmod 0644 client.crt
    '';
  };

  systemd.services.factory-worker-main = {
    requires = [ "factory-worker-tls.service" ];
    wants = [ "haproxy.service" ];
    after = [ "factory-worker-tls.service" "haproxy.service" ];
    serviceConfig = {
      ProtectHome = lib.mkForce true;
      CPUWeight = 20;
      IOWeight = 20;
      Nice = 10;
      CPUQuota = "200%";
      MemoryHigh = "6G";
      MemoryMax = "8G";
      MemorySwapMax = 0;
      # Stay below the module's five starts per five minutes during an outage.
      RestartSec = lib.mkForce "70s";
    };
  };

  systemd.services.haproxy.serviceConfig.EnvironmentFile = config.sops.templates."factory-gateway.env".path;

  # Other desktop users must not be able to spend the gateway allowance.
  networking.firewall = {
    extraCommands = ''
      iptables -C ${gatewayRule} 2>/dev/null || \
        iptables -I ${gatewayRule}
    '';
    extraStopCommands = ''
      iptables -D ${gatewayRule} || true
    '';
  };
}
