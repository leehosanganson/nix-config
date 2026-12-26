# Factory Worker on the Mac mini

`mac-mini` runs a small Linux virtual machine, `factory-vm`, in which [Factory](https://github.com/leehosanganson/factory) lets AI agents work. Factory's sandbox needs Linux, and on macOS itself an agent could read the owner's files and keys.

| Part | Where |
| --- | --- |
| Start the machine at login and keep it running | `hosts/mac-mini/factory-worker.nix`, `hosts/mac-mini/factory-vm.yaml` |
| The machine: SSH, sandbox, Worker | `hosts/factory-vm/` |
| Skills, sub-agents and instructions for Claude | `ai/.config/ai` in the `dotfiles` repository |
| The Claude token | `anthropic-oat` in sops |

## Secrets

The Mac decrypts `anthropic-oat` and sends only that value into the machine, at login and then every hour. The age key never enters the machine. After changing the secret, run `./rebuild.sh --update-secrets` on the Mac.

The Worker's own Factory credentials were put in `/var/lib/factory-worker-secret` inside the machine by hand. A rebuild does not touch them; a new machine needs them again.

## Updates

Every ten minutes the machine looks for a new commit on `main` of this repository and of `dotfiles`, and for a new Factory `dev` build. It builds first, waits until no agent is working, switches, and goes back if the Worker does not stay up. So a change to `hosts/factory-vm/` needs no `./rebuild.sh`; a change to `hosts/mac-mini/` does.

A switch on the Mac restarts the machine only when `launchd` sees a change in how it is started. That stops a working agent, so do it when none works. A new version of Lima is used from the next start on.

## A new machine

When `~/factory-vm/state/factory` is gone, the Mac creates a machine from a plain image. Then:

1. On the Mac, remove `~/factory-vm/known_hosts`, because the new machine has a new key.
2. Sign in with `ssh -p 60022 127.0.0.1` and run `sudo nixos-rebuild switch --flake github:leehosanganson/nix-config#factory-vm`.
3. Put `client.crt`, `client.key` and `shared` back in `/var/lib/factory-worker-secret`, owned by `factory-worker` and with mode 400.
4. On the Mac, run `factory-send-claude-token`.

## Look inside

On the Mac: `ssh -p 60022 127.0.0.1`, then `systemctl status factory-worker-main factory-update`. The Mac's own logs are `~/factory-vm/vm.log` and `~/factory-vm/secrets.log`.
