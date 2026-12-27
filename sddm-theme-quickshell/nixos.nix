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
  systemd.services.quickshell-sddm-status = {
    description = "Publish Quickshell SDDM hardware status";
    path = [ pkgs.pciutils ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.python3}/bin/python3 ${theme}/share/sddm/themes/quickshell/status.py";
    };
  };
  systemd.timers.quickshell-sddm-status = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "1s";
      OnUnitActiveSec = "5s";
      AccuracySec = "1s";
    };
  };
  services.displayManager.sddm.settings.General.GreeterEnvironment = "QML_XHR_ALLOW_FILE_READ=1";
  services.displayManager.sddm.theme = lib.mkForce "quickshell";
}
