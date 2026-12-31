# Quickshell Dots — módulo NixOS "todo en uno"
#
# Añade el escritorio completo (Hyprland + Quickshell), las aplicaciones y
# las herramientas que usan las configs de dotfiles (kitty, zsh,
# Neovim/LazyVim, yazi, btop, cava...). Es opcional: si prefieres declarar
# todo a mano, usa las listas del README.
#
# Uso, desde /etc/nixos/configuration.nix:
#
#   imports = [
#     /ruta/a/quickshell-dots/nixos/quickshell-desktop.nix
#     /ruta/a/quickshell-dots/nixos/quickshell-services.nix  # impresión/casting (opcional)
#   ];
#
# Después: sudo nixos-rebuild switch
#
# Nota: no enlaza las configs de usuario. Para eso ejecuta ./install.sh (crea
# los symlinks en ~/.config y ~/.zshrc sin tocar /usr).
{ pkgs, ... }:

{
  programs.hyprland.enable = true;

  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  networking.networkmanager.enable = true;
  environment.sessionVariables.QS_WIFI_PYTHON = let
    python = pkgs.python3.withPackages (ps: [ ps.pygobject3 ]);
  in toString (pkgs.writeShellScript "quickshell-wifi-python" ''
    export GI_TYPELIB_PATH="${pkgs.networkmanager}/lib/girepository-1.0:${pkgs.glib}/lib/girepository-1.0''${GI_TYPELIB_PATH:+:$GI_TYPELIB_PATH}"
    exec ${python}/bin/python3 "$@"
  '');
  hardware.bluetooth.enable = true;
  services.power-profiles-daemon.enable = true;

  # Fuente usada por la barra y kitty.
  fonts.packages = with pkgs; [
    nerd-fonts.jetbrains-mono
  ];

  environment.systemPackages = with pkgs; [
    # Escritorio
    quickshell
    hyprland
    qt6.qt5compat
    qt6.qtdeclarative
    qt6.qtsvg
    kitty
    zsh

    # Utilidades del shell
    brightnessctl
    swww
    mpvpaper
    wf-recorder
    slurp
    grim
    swappy
    hyprsunset
    cliphist
    wl-clipboard
    libnotify
    translate-shell
    networkmanager
    bluez
    power-profiles-daemon

    # Aplicaciones abiertas desde la config (yazi, mpv, previsualización)
    btop
    cava
    yazi
    imv
    zathura
    mpv
    papirus-icon-theme

    # Neovim / LazyVim: runtime y herramientas que esperan los plugins
    neovim
    ripgrep
    fd
    unzip
    gcc
    gnumake
    git
    nodejs
    npm
    lazygit
    tree-sitter
  ];
}
