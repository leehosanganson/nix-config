{ lib, pkgs, ... }:
let
  entrance = "factory-worker.homelab.leehosanganson.dev";
  cluster = "192.168.1.250";
  # Not in /etc: agents can read that.
  secrets = "/var/lib/factory-worker-secret";
  state = "/var/lib/factory-worker/main";
in
{
  nixpkgs.config.allowUnfreePredicate = p: lib.getName p == "claude-code";

  services.factory-worker = {
    enable = true;
    instances.main = {
      environmentFiles = [ "${secrets}/agent.env" ];
      settings = {
        controller_base_url = "https://${entrance}";
        shared_secret_file = "${secrets}/shared";
        client_cert_file = "${secrets}/client.crt";
        client_key_file = "${secrets}/client.key";
        worker_id = "mac-mini";
        max_concurrent_jobs = 1;
        require_harness_credentials = true;
        repositories.local = "${state}/checkouts/local";
        projects_folder = "${state}/projects";
        harness_profiles.claude = {
          adapter = "claude";
          executable = lib.getExe pkgs.claude-code;
          repositories = [ "local" ];
        };
        host_sandbox.enabled = true;
        limits = {
          job_timeout = "30m";
          harness_output_bytes = 1048576;
        };
      };
    };
  };

  # The only way into the home network. Agents run as the same user as the Worker, so a plain opening to the
  # cluster would show them every application there. HAProxy passes on connections for Factory's Worker
  # entrance only, and it is the only user that may open them.
  networking.hosts."127.0.0.1" = [ entrance ];
  services.haproxy = {
    enable = true;
    config = ''
      defaults
        mode tcp
        timeout connect 5s
        timeout client 2m
        timeout server 2m
      frontend worker
        bind 127.0.0.1:443
        tcp-request inspect-delay 5s
        tcp-request content accept if { req.ssl_sni -i ${entrance} }
        tcp-request content reject
        default_backend cluster
      backend cluster
        server cluster ${cluster}:443
    '';
  };
  # After configuration.nix has made the chain: put this above its REJECT line.
  networking.firewall.extraCommands = lib.mkAfter ''
    iptables -I mac-host -d ${cluster} -p tcp --dport 443 -m owner --uid-owner haproxy -j RETURN
  '';
}
