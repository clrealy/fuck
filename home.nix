{ pkgs, ... }:

{
  home.username = "clearly124";
  home.homeDirectory = "/home/clearly124";
  home.stateVersion = "26.11";

  programs.kitty = {
    enable = true;
   themeFile = "Box";
   settings = {
      background_opacity = "0.75";
      background_blur = 16;
      confirm_os_window_close = 0;
      enable_audio_bell = false;
    };
  };

programs.neovim = {
  enable = true;
  defaultEditor = true;
  viAlias = true;
  vimAlias = true;

  # Tools LazyVim expects on your PATH (replaces Mason on NixOS)
  extraPackages = with pkgs; [
    git
    ripgrep
    fd
    gcc
    gnumake
    unzip
    curl
    lazygit
    tree-sitter
    # Nix language server & formatter for editing your NixOS configs
    nixd
    alejandra
  ];
};

xdg.desktopEntries."com.anthropic.Claude" = {
  name = "Claude";
  genericName = "Claude Desktop";
  exec = "claude-desktop --force-device-scale-factor=1 %U";
  icon = "claude-desktop";
  terminal = false;
  categories = [ "Network" "Utility" ];
  mimeType = [ "x-scheme-handler/claude" ];
};


  programs.home-manager.enable = true;
}

