{ pkgs, ... }:
# The Mac decrypts the secrets and sends each one here (hosts/mac-mini/factory-worker.nix). The age key stays on the
# Mac, because agents work on this machine.
let
  quiet = pkgs.callPackage ./quiet.nix { };
  receive = pkgs.writeShellApplication {
    name = "factory-receive-claude-token";
    runtimeInputs = [ pkgs.coreutils pkgs.diffutils pkgs.systemd quiet ];
    text = ''
      file=/var/lib/factory-worker-secret/agent.env
      umask 077
      new=$(mktemp "$file.XXXXXX")
      trap 'rm -f "$new"' EXIT
      IFS= read -r token || [[ -n $token ]]
      [[ $token =~ ^[A-Za-z0-9_-]{20,}$ ]] || { echo "this is not a token; nothing was changed" >&2; exit 1; }
      printf 'CLAUDE_CODE_OAUTH_TOKEN=%s\n' "$token" > "$new"
      if cmp -s "$new" "$file"; then exit 0; fi
      chown factory-worker "$new"
      chmod 400 "$new"
      factory-wait-quiet || { echo "an agent is working; trying again later" >&2; exit 1; }
      mv "$new" "$file"
      systemctl restart factory-worker-main.service
      echo "the Claude token is new"
    '';
  };
in
{
  environment.systemPackages = [ receive ];
}
