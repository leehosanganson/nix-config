{ pkgs, ... }: {
  programs.git = {
    enable = true;
    signing.format = "ssh";
    settings = {
      user.name = "Anson Lee";
      user.email = "leehosanganson@gmail.com";
      init.defaultBranch = "main";
      init.defaultObjectFormat = "sha256";
      pull.rebase = false;
      fetch.prune = true;
    };
  };

  home.sessionVariables = {
    EDITOR = "vim";
    VISUAL = "vim";
    TERM = "xterm-256color";
  };

  home.packages = with pkgs; [
    vim
    wget
    git
    fd
    fzf
    curl
    jq
    direnv
    tmux
    gh
    tldr
    opencode
    claude-code
    antigravity-cli
    hunk
    uv
    gnumake
    pi-coding-agent
  ];
}
