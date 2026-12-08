{ pkgs, ... }: {
  home.packages = with pkgs; [
    # Neovim
    neovim
    lua-language-server
    stylua
    selene
    vscode-json-languageserver
    prettierd

    # k8s
    helm-ls
    yaml-language-server
    kube-linter
    prettier

    # Nix
    nixd
    statix
    nixpkgs-fmt

    # Go
    gopls

    # Python
    pyright

    # plugins
    tree-sitter
    gdu
  ];
}
