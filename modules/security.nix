{delib, ...}:
delib.module {
  name = "security";

  nixos.always.security.pki.caCertificateBlacklist = [
    "Comodo AAA Services root"
  ];
}
