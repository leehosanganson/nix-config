# Moonlight with microphone sharing to lhs-apollo.
#
# Apollo/Moonlight cannot send the client microphone, so the default mic is sent
# separately over VBAN (UDP 6980) to Voicemeeter on lhs-apollo. The sender runs
# only while Moonlight is open; start it by hand with
# `systemctl --user start vban-mic`.
{ pkgs, ... }:
let
  apolloIp = "192.168.30.33";

  vbanConf = pkgs.writeText "vban-mic.conf" ''
    context.properties = { log.level = 0 }
    context.spa-libs = {
      audio.convert.* = audioconvert/libspa-audioconvert
      support.*       = support/libspa-support
    }
    context.modules = [
      { name = libpipewire-module-rt args = {} flags = [ ifexists nofail ] }
      { name = libpipewire-module-protocol-native }
      { name = libpipewire-module-client-node }
      { name = libpipewire-module-adapter }
      { name = libpipewire-module-vban-send
        args = {
          destination.ip   = "${apolloIp}"
          destination.port = 6980
          # Stream name to enter in Voicemeeter's incoming VBAN stream.
          sess.name        = "lhs-desktop-mic"
          audio.format     = "S16LE"
          audio.rate       = 48000
          audio.channels   = 2
          audio.position   = [ FL FR ]
          stream.props = {
            # Capture stream, so WirePlumber links it to the default mic.
            media.class      = "Stream/Input/Audio"
            node.name        = "vban-mic-send"
            node.description = "Mic to lhs-apollo (VBAN)"
            # Wait for a mic instead of failing when none is plugged in.
            node.linger      = true
          }
        }
      }
    ]
  '';

  moonlight = pkgs.symlinkJoin {
    name = "moonlight-qt-with-mic";
    paths = [ pkgs.moonlight-qt ];
    postBuild = ''
      rm $out/bin/moonlight
      cat > $out/bin/moonlight <<EOF
      #!${pkgs.runtimeShell}
      systemctl --user start vban-mic.service || true
      trap 'systemctl --user stop vban-mic.service' EXIT
      ${pkgs.moonlight-qt}/bin/moonlight "\$@"
      EOF
      chmod +x $out/bin/moonlight
    '';
  };
in
{
  home.packages = [ moonlight ];

  systemd.user.services.vban-mic = {
    Unit = {
      Description = "Send microphone to lhs-apollo over VBAN";
      After = [ "pipewire.service" "wireplumber.service" ];
      BindsTo = [ "pipewire.service" ];
    };
    Service = {
      ExecStart = "${pkgs.pipewire}/bin/pipewire -c ${vbanConf}";
      Restart = "on-failure";
      RestartSec = 2;
    };
  };
}
