{
  delib,
  pkgs,
  ...
}:
delib.module {
  name = "programs.obsidian";

  options = delib.singleEnableOption true;

  home.ifEnabled.home.packages = [
    (
      if pkgs.stdenv.hostPlatform.isLinux
      then
        pkgs.obsidian.overrideAttrs (old: {
          # Recent Electron releases omit frame for workers; use their request origin.
          # Remove when Obsidian handles these requests upstream.
          preInstall =
            (old.preInstall or "")
            + ''
              asar extract resources/obsidian.asar obsidian-src
              substituteInPlace obsidian-src/main.js \
                --replace-fail 'let{frame:d,url:g}=i,C=d.origin,T=!0;' \
                  'let{frame:d,url:g}=i,C=i.initiatorOrigin??d?.origin,T=!0;' \
                --replace-fail 'C==="null"&&d===d.top&&g.startsWith(he)' \
                  'C==="null"&&d&&d===d.top&&g.startsWith(he)'
              ELECTRON_RUN_AS_NODE=1 ${pkgs.electron}/bin/electron \
                ${../../files/obsidian/test-webrequest.cjs} obsidian-src/main.js
              asar pack obsidian-src resources/obsidian.asar
            '';
        })
      else pkgs.obsidian
    )
  ];
}
