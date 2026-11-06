{
  allowUnfree = true;
  permittedInsecurePackages = [
    "electron-40.10.5"
    # Zotero's pinned runtime; remove when Zotero moves to a supported Firefox ESR.
    "firefox-esr-140-bin-unwrapped-140.17.0esr"
  ];
}
