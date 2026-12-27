# Factory Worker on the Mac mini

`mac-mini` runs a small Linux virtual machine, `factory-vm`, in which [Factory](https://github.com/leehosanganson/factory) lets AI agents work. Factory's sandbox needs Linux, and on macOS itself an agent could read the owner's files and keys.

| Part | Where |
| --- | --- |
| Start the machine at login and keep it running | `hosts/mac-mini/factory-worker.nix`, `hosts/mac-mini/factory-vm.yaml` |
| The machine: SSH, sandbox, Worker | `hosts/factory-vm/` |
| Tools agents can use to build and test (Go, Node, Chromium, PostgreSQL) | `hosts/factory-vm/tools.nix` |
| Skills, sub-agents and instructions for Claude | `ai/.config/ai` in the `dotfiles` repository |
| The Claude token | `anthropic-oat` in sops |
| Pi's list of models | `pi/.pi/agent/models.json` in the `dotfiles` repository |
| The key of the AI gateway for Pi | `litellm-pi-api-key` in sops |

## Secrets

The Mac decrypts `anthropic-oat` and `litellm-pi-api-key` and sends only these two values into the machine, at login and then every hour. The age key never enters the machine. After changing one, run `./rebuild.sh --update-secrets` on the Mac.

Agents see the Claude token, because Claude Code needs it. They never see the gateway key: Pi asks HAProxy inside the machine, and HAProxy adds the key. It passes on only `/v1/chat/completions`, `/v1/responses` and `/v1/models`. Every agent on the machine can use the gateway this way, so set a spending limit on that key in the gateway.

The Worker's own Factory credentials were put in `/var/lib/factory-worker-secret` inside the machine by hand. A rebuild does not touch them; a new machine needs them again.

## Updates

Every ten minutes the machine looks for a new commit on `main` of this repository and of `dotfiles`, and for a new Factory `dev` build. It builds first, waits until no agent is working, switches, and goes back if the Worker does not stay up. So a change to `hosts/factory-vm/` needs no `./rebuild.sh`; a change to `hosts/mac-mini/` does.

A switch on the Mac restarts the machine only when `launchd` sees a change in how it is started. That stops a working agent, so do it when none works. A new version of Lima is used from the next start on.

## A new machine

When `~/factory-vm/state/factory` is gone, the Mac creates a machine from a plain image. Then:

1. On the Mac, remove `~/factory-vm/known_hosts`, because the new machine has a new key.
2. Sign in with `ssh -p 60022 127.0.0.1` and run `sudo nixos-rebuild switch --flake github:leehosanganson/nix-config#factory-vm`.
3. Put `client.crt`, `client.key` and `shared` back in `/var/lib/factory-worker-secret`, owned by `factory-worker` and with mode 400.
4. On the Mac, run `factory-send-secrets`.

## Look inside

On the Mac: `ssh -p 60022 127.0.0.1`, then `systemctl status factory-worker-main factory-update`. The Mac's own logs are `~/factory-vm/vm.log` and `~/factory-vm/secrets.log`.
