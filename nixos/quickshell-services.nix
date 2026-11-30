# Servicios del sistema que necesitan las herramientas del sidebar:
#   - CUPS: impresión USB/red y drivers libres.
#   - Avahi: descubrimiento mDNS/zeroconf (necesario para Miracast).
#   - Puertos de Wi-Fi Display / Miracast.
#
# Se importa desde /etc/nixos/configuration.nix:
#   imports = [ ./quickshell-services.nix ];
#
# Después: sudo nixos-rebuild switch
{ pkgs, ... }:

{
  services.printing = {
    enable = true;
    openFirewall = true;
    drivers = with pkgs; [
      gutenprint
      hplip
      brlaser
      splix
      foomatic-db-ppds
    ];
  };

  services.avahi = {
    enable = true;
    nssmdns4 = true;
    nssmdns6 = true;
    openFirewall = true;
    publish = {
      enable = true;
      addresses = true;
      workstation = false;
    };
  };

  environment.systemPackages = with pkgs; [
    cups
    system-config-printer
    avahi
    usbutils
    wvkbd
    cliphist
    wl-clipboard
  ];

  # Miracast / Wi-Fi Display (RTSP y RTP).
  networking.firewall.allowedTCPPorts = [ 631 7236 7250 ];
  networking.firewall.allowedUDPPorts = [ 631 7236 7250 ];
}
