{ pkgs, lib, ... }:

let
  theme = pkgs.stdenvNoCC.mkDerivation {
    pname = "sddm-theme-quickshell";
    version = "1.0";
    src = ./.;
    dontBuild = true;
    installPhase = ''
      mkdir -p $out/share/sddm/themes/quickshell
      cp -r . $out/share/sddm/themes/quickshell
      rm -f $out/share/sddm/themes/quickshell/nixos.nix
    '';
  };
in
{
  environment.systemPackages = [ theme pkgs.hyprshutdown ];
  services.displayManager.sddm.theme = lib.mkForce "quickshell";

  security.sudo.extraRules = [
    {
      users = [ "tom" ];
      commands = [
        { command = "/run/current-system/sw/bin/chvt"; options = [ "NOPASSWD" ]; }
        { command = "${pkgs.kbd}/bin/chvt"; options = [ "NOPASSWD" ]; }
      ];
    }
  ];
}
