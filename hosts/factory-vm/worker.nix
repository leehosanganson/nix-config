{ inputs, lib, pkgs, ... }:
let
  entrance = "factory-worker.homelab.leehosanganson.dev";
  cluster = "192.168.1.250";
  # Not in /etc: agents can read that.
  secrets = "/var/lib/factory-worker-secret";
  state = "/var/lib/factory-worker/main";
  gateway = "litellm.homelab.leehosanganson.dev";

  ai = "${inputs.dotfiles}/ai/.config/ai";
  # Pi's list of AI servers comes from dotfiles, but it asks HAProxy below, which adds the real key.
  noKey = "HAProxy adds the key";
  # Agents made in Factory name no model, and the sandbox hides Pi's settings, so Pi takes the first of the list.
  piDefault = "chatgpt/gpt-6.3-astra";
  piList = lib.importJSON "${inputs.dotfiles}/pi/.pi/agent/models.json";
  piOrder = lib.partition (m: m.id == piDefault) piList.providers.litellm.models;
  piModels = pkgs.writeText "pi-models.json" (builtins.toJSON (lib.recursiveUpdate piList {
    providers.litellm = {
      baseUrl = "http://127.0.0.1:4000/v1";
      apiKey = noKey;
      models = assert piOrder.right != [ ]; piOrder.right ++ piOrder.wrong;
    };
  }));
  # Codex opens a websocket first, which the gateway has not, so it gets a server entry of its own.
  codex = pkgs.writeShellScriptBin "codex" ''
    exec ${lib.getExe pkgs.codex} -c model=${piDefault} -c model_provider=litellm \
      -c 'model_providers.litellm={name="LiteLLM",base_url="http://127.0.0.1:4000/v1",env_key="CODEX_API_KEY",wire_api="responses",supports_websockets=false}' "$@"
  '';
  # Pi reads no folder for the whole machine, and the sandbox hides its own. Text-only runs ask for no skills: leave them.
  pi = pkgs.writeShellScriptBin "pi" ''
    for arg in "$@"; do
      case "$arg" in --no-skills|--list-models|--version) exec ${lib.getExe' pkgs.pi-coding-agent "pi"} "$@" ;; esac
    done
    exec ${lib.getExe' pkgs.pi-coding-agent "pi"} --append-system-prompt ${ai}/AGENTS.md --skill ${ai}/skills "$@"
  '';
  piLogin = pkgs.writeText "pi-auth.json" (builtins.toJSON { litellm = { type = "api_key"; key = noKey; }; });
in
{
  nixpkgs.config.allowUnfreePredicate = p: lib.getName p == "claude-code";

  services.factory-worker = {
    enable = true;
    instances.main = {
      environmentFiles = [ "${secrets}/agent.env" ];
      environment.PI_CODING_AGENT_DIR = "${state}/pi";
      environment.CODEX_API_KEY = "haproxy-adds-the-key";
      settings = {
        controller_base_url = "https://${entrance}";
        shared_secret_file = "${secrets}/shared";
        client_cert_file = "${secrets}/client.crt";
        client_key_file = "${secrets}/client.key";
        worker_id = "mac-mini";
        max_concurrent_jobs = 3;
        require_harness_credentials = true;
        repositories.local = "${state}/checkouts/local";
        projects_folder = "${state}/projects";
        harness_profiles.claude = {
          adapter = "claude";
          executable = lib.getExe pkgs.claude-code;
          repositories = [ "local" ];
        };
        harness_profiles.pi = {
          adapter = "pi";
          executable = lib.getExe pi;
          repositories = [ "local" ];
        };
        harness_profiles.codex = {
          adapter = "codex";
          executable = lib.getExe codex;
          repositories = [ "local" ];
        };
        host_sandbox.enabled = true;
        limits = {
          job_timeout = "2h";
          harness_output_bytes = 1048576;
        };
      };
    };
  };

  # Factory wants real files that only the Worker can read, not links.
  systemd.services.factory-worker-main.preStart = ''
    ${pkgs.coreutils}/bin/install -d -m 700 ${state}/pi
    ${pkgs.coreutils}/bin/install -m 600 ${piModels} ${state}/pi/models.json
    ${pkgs.coreutils}/bin/install -m 600 ${piLogin} ${state}/pi/auth.json
  '';

  # The only way into the home network. Agents run as the same user as the Worker, so a plain opening to the
  # cluster would show them every application there. HAProxy passes on connections for Factory's Worker
  # entrance, and to three addresses of the AI gateway. It is the only user that may open them. HAProxy writes the
  # gateway's name and key into each request itself, so an agent can use the gateway but cannot read the key or reach
  # another application through it.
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

      frontend models
        mode http
        bind 127.0.0.1:4000
        timeout client 30m
        http-request deny unless { path /v1/chat/completions /v1/responses /v1/models }
        http-request del-header x-litellm-api-key
        http-request del-header api-key
        http-request del-header x-api-key
        http-request set-header Host ${gateway}
        http-request set-header Authorization "Bearer %[env(LITELLM_API_KEY)]"
        default_backend gateway
      backend gateway
        mode http
        timeout server 30m
        server gateway ${cluster}:443 ssl verify required ca-file /etc/ssl/certs/ca-bundle.crt sni str(${gateway}) verifyhost ${gateway}
    '';
  };
  # The key arrives from the Mac (secrets.nix). Without it the gateway refuses Pi, and the Worker still connects.
  systemd.services.haproxy.serviceConfig.EnvironmentFile = "-${secrets}/gateway.env";
  # After configuration.nix has made the chain: put this above its REJECT line.
  networking.firewall.extraCommands = lib.mkAfter ''
    iptables -I mac-host -d ${cluster} -p tcp --dport 443 -m owner --uid-owner haproxy -j RETURN
  '';
}
