{
  delib,
  inputs,
  lib,
  pkgs,
  ...
}:
delib.module {
  name = "programs.voxtype";

  options.programs.voxtype = {
    enable = delib.boolOption false;
    engine = delib.enumOption ["cohere" "parakeet"] "cohere";
  };

  nixos.ifEnabled = {myconfig, ...}: {
    hardware.uinput.enable = true;
    # dotool may synthesize input; no access to raw keyboards via the input group.
    users.users.${myconfig.constants.username}.extraGroups = ["uinput"];
  };

  home.ifEnabled = {cfg, ...}: let
    packages = inputs.voxtype.packages.${pkgs.stdenv.hostPlatform.system};
    voxtype = packages.onnx;
    models = import ../../files/voxtype/models.nix {inherit lib pkgs;};
    isCohere = cfg.engine == "cohere";
    meetingConfig = (pkgs.formats.toml {}).generate "voxtype-meeting.toml" {
      engine = cfg.engine;
      state_file = "auto";
      hotkey.enabled = false;
      osd.enabled = false;
      audio = {
        device = "default";
        sample_rate = 16000;
      };
      ${cfg.engine} =
        {
          model = toString (
            if isCohere
            then models.cohere
            else models.meeting
          );
          on_demand_loading = true;
        }
        // (
          if isCohere
          then {language = "en";}
          else {streaming = false;}
        );
      meeting = {
        enabled = true;
        chunk_duration_secs = 30;
        max_duration_mins = 180;
        retain_audio = false;
        audio = {
          mic_device = "default";
          loopback_device = "@DEFAULT_MONITOR@";
        };
        diarization = {
          enabled = true;
          backend = "simple";
        };
        summary.backend = "disabled";
      };
    };
    # Based on orual's profile: isolate control sockets, not the desktop's audio sockets.
    meetingLauncher = pkgs.writeShellApplication {
      name = "voxtype-meeting";
      runtimeInputs = [pkgs.pulseaudio];
      text = ''
        umask 077
        desktop_runtime="''${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR must be set}"
        export PULSE_SERVER="''${PULSE_SERVER:-unix:$desktop_runtime/pulse/native}"
        export PIPEWIRE_RUNTIME_DIR="''${PIPEWIRE_RUNTIME_DIR:-$desktop_runtime}"
        export XDG_RUNTIME_DIR="$desktop_runtime/voxtype-meeting"
        mkdir -p "$XDG_RUNTIME_DIR"
        chmod 700 "$XDG_RUNTIME_DIR"
        if [[ $# -eq 0 ]]; then
          set -- daemon
        fi
        if [[ "$1" == daemon ]]; then
          exec ${voxtype}/bin/voxtype --config ${meetingConfig} "$@"
        fi
        exec ${voxtype}/bin/voxtype --config ${meetingConfig} meeting "$@"
      '';
    };
  in
    {
      assertions = [
        {
          assertion = pkgs.stdenv.hostPlatform.isLinux;
          message = "programs.voxtype requires Linux.";
        }
      ];
    }
    // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
      home.packages = [packages.osd-gtk4 meetingLauncher];
      xdg.configFile."voxtype/meeting.toml".source = meetingConfig;
      xdg.dataFile."voxtype/models/gtcrn_simple.onnx".source = models.gtcrn;
      # The pinned upstream HM module's engine enum omits Cohere; use HM's native service.
      services.voxtype = {
        enable = true;
        package = voxtype;
        environment.PATH = lib.makeBinPath [packages.osd-gtk4 pkgs.coreutils pkgs.which];
        settings =
          {
            engine = cfg.engine;
            state_file = "auto";
            hotkey.enabled = false;
            osd = {
              enabled = true;
              frontend = "gtk4";
            };
            ${cfg.engine} =
              if isCohere
              then {
                model = toString models.cohere;
                language = "en";
                on_demand_loading = true;
              }
              else {
                model = toString models.unified;
                streaming = true;
                streaming_chunk_secs = 0.56;
                streaming_left_context_secs = 5.6;
                streaming_right_context_secs = 0.56;
              };
            output = {
              mode = "type";
              shift_enter_newlines = true;
              driver_order = ["dotool" "clipboard"];
              fallback_to_clipboard = true;
            };
            audio.max_duration_secs = 120;
            vad = {
              enabled = true;
              backend = "energy";
            };
            # Don't turn a misheard "submit" into Enter in a shell or chat.
            text.smart_auto_submit = false;
          }
          // lib.optionalAttrs (!isCohere) {
            streaming = {
              interval_secs = 0.5;
              max_buffer_secs = 30.0;
              partial_min_words = 1;
              type_partials = true;
              revision_mode = false;
            };
          };
      };
      systemd.user.services.voxtype = {
        Unit.After = ["pipewire.service" "pipewire-pulse.service"];
        Service.UMask = "0077";
      };

      # KDE discovers these defaults without replacing mutable kglobalshortcutsrc.
      xdg.desktopEntries = {
        voxtype-toggle = {
          name = "Voxtype Dictation";
          comment = "Start or stop local voice dictation";
          exec = "${voxtype}/bin/voxtype record toggle";
          icon = "audio-input-microphone";
          categories = ["Utility" "Accessibility"];
          startupNotify = false;
          settings."X-KDE-Shortcuts" = "Meta+Alt+V";
        };
        voxtype-cancel = {
          name = "Cancel Voxtype Dictation";
          exec = "${voxtype}/bin/voxtype record cancel";
          icon = "process-stop";
          categories = ["Utility" "Accessibility"];
          startupNotify = false;
          settings."X-KDE-Shortcuts" = "Meta+Alt+Shift+V";
        };
      };
    };
}
