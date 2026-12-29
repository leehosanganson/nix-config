{ inputs, pkgs, ... }:
let
  ai = "${inputs.dotfiles}/ai/.config/ai";
in
{
  # The folders for the whole machine of Claude Code and Codex. Agents in the Worker's sandbox can read /etc and not
  # change it, so they get the skills and instructions of dotfiles/ai, and nothing else of the owner's setup. Pi has no
  # such folder; its wrapper in worker.nix names the same files.
  environment.etc = {
    "claude-code/CLAUDE.md".source = "${ai}/AGENTS.md";
    "claude-code/.claude/skills".source = "${ai}/skills";
    "claude-code/.claude/agents".source = "${ai}/agents";
    "codex/skills".source = "${ai}/skills";
    "codex/config.toml".source = (pkgs.formats.toml { }).generate "codex-config.toml" {
      developer_instructions = builtins.readFile "${ai}/AGENTS.md";
    };
  };
}
