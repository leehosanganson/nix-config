{ inputs, ... }:
let
  ai = "${inputs.dotfiles}/ai/.config/ai";
in
{
  # Claude Code's folder for the whole machine. Agents in the Worker's sandbox can read /etc and not change it, so they
  # get the skills, sub-agents and instructions of dotfiles/ai, and nothing else of the owner's setup.
  environment.etc = {
    "claude-code/CLAUDE.md".source = "${ai}/AGENTS.md";
    "claude-code/.claude/skills".source = "${ai}/skills";
    "claude-code/.claude/agents".source = "${ai}/agents";
  };
}
