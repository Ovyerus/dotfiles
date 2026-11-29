{delib, ...}:
delib.module {
  name = "tailscale";

  options = delib.singleEnableOption true;

  nixos.ifEnabled.services.tailscale = {
    enable = true;
    openFirewall = true;
    useRoutingFeatures = "client";
  };

  darwin.ifEnabled = {
    services.tailscale.enable = true;
    launchd.daemons.tailscaled.serviceConfig.KeepAlive = true;

    # Removing the GUI first avoids two VPN implementations and Homebrew's zap cleanup.
    system.activationScripts.preActivation.text = ''
      if [ -e /Applications/Tailscale.app ] || [ -L /Applications/Tailscale.app ]; then
        echo "Remove the Tailscale GUI and reboot locally before enabling CLI Tailscale; see README.md." >&2
        exit 1
      fi
    '';
  };

  # home.ifEnabled.services.tailscale-systray.enable = true;
}
