# alc256-jack-fix.nix — Re-sondeo del códec Realtek ALC256 al arrancar.
#
# Problema: en esta Acer Nitro Lite 16 (NL16-71G), si los auriculares están
# conectados al encender, el ALC256 (vía SOF/skl_hda_dsp) clasifica mal el jack
# durante el arranque en frío: el audio suena apagado/lejano y las voces casi
# desaparecen. Desconectar y volver a conectar el jack lo arregla porque obliga
# al códec a re-clasificar la clavija.
#
# El kernel tiene un fixup upstream para este mismo defecto en otras Acer con
# ALC256 (ALC256_FIXUP_ACER_COLDBOOT, commit "ALSA: hda/realtek: fix ..."),
# pero solo aplica a un SSID concreto y no está en 6.18.57. Este servicio
# reproduce ese fixup desde userspace: re-sondea el códec una vez, tarde
# (cuando la detección analógica ya se ha estabilizado) y antes de que se
# inicie PipeWire, liberando y volviendo a inicializar el driver (shutup +
# init), que es lo mismo que hace internamente el fixup.
#
# Resultado: /var/lib/alc256-jack-fix/last-run.log (+ volcados del códec).
{ config, pkgs, lib, ... }:

let
  stateDir = "/var/lib/alc256-jack-fix";
in
{
  systemd.services.alc256-jack-fix = {
    description = "ALC256: re-sondear el codec para corregir el jack en arranque en frio";
    wantedBy = [ "multi-user.target" ];
    after = [ "sound.target" "systemd-udev-settle.service" ];
    wants = [ "systemd-udev-settle.service" ];
    # Antes de que SDDM arranque la sesión y, por tanto, antes de PipeWire.
    before = [ "display-manager.service" ];

    path = with pkgs; [ coreutils gnused ];

    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      StateDirectory = "alc256-jack-fix";
      StateDirectoryMode = "0755";
      # El servicio necesita escribir en /sys/class/sound.
      ProtectKernelTunables = false;
      ProtectSystem = false;
      PrivateDevices = false;
    };

    script = ''
      set -u
      LOG="${stateDir}/last-run.log"
      exec >>"$LOG" 2>&1

      echo "==== $(date -Is) ===="

      # Esperar a que aparezca la tarjeta SOF (skl_hda_dsp_generic).
      card=""
      for _ in $(seq 1 100); do
        for c in /sys/class/sound/card[0-9]*; do
          [ -e "$c" ] || continue
          case "$(readlink -f "$c")" in
            *skl_hda_dsp_generic*)
              card="$(basename "$c" | sed 's/^card//')"
              break 2
              ;;
          esac
        done
        sleep 0.2
      done

      if [ -z "$card" ]; then
        echo "No se encontro la tarjeta SOF (skl_hda_dsp_generic)."
        exit 0
      fi

      hw="/sys/class/sound/hwC''${card}D0"
      codec="/proc/asound/card''${card}/codec#0"
      echo "Tarjeta SOF: card''${card} | codec hwdep: $hw"

      if [ ! -e "$hw/reconfig" ]; then
        echo "No existe $hw/reconfig; nada que hacer."
        exit 0
      fi

      # Volcado del códec ANTES del re-sondeo (para comparar con el estado sano).
      [ -r "$codec" ] && cp "$codec" "${stateDir}/codec-before.txt"

      ok=0
      for pass in 1 2; do
        echo "Re-sondeo del codec, pasada $pass..."
        if echo 1 > "$hw/reconfig"; then
          echo "Pasada $pass: OK"
          ok=1
        else
          echo "Pasada $pass: FALLO (rc=$?)"
        fi
        sleep 1
      done

      # Volcado DESPUÉS del re-sondeo.
      [ -r "$codec" ] && cp "$codec" "${stateDir}/codec-after.txt"

      if [ "$ok" -eq 0 ]; then
        echo "AVISO: el re-sondeo por sysfs fallo en todas las pasadas."
        echo "Habra que aplicar el fixup ALC256_FIXUP_ACER_COLDBOOT en el kernel."
      fi

      echo "Fin."
    '';
  };
}
