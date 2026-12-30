{
  lib,
  stdenvNoCC,
  fetchurl,
}: let
  version = "0.5.4";
  sources = {
    aarch64-darwin = {
      pkg = "browse-darwin-arm64";
      hash = "sha256-KfH3RVGnTmPNl91CBfIRDONsnto9cDcXgpvOZwJ+bzA=";
    };
    x86_64-linux = {
      pkg = "browse-linux-x64";
      hash = "sha256-g/oe8bskODYjNQn2I2iwDDe7z2LpNzDVWsrraEjVuX0=";
    };
    aarch64-linux = {
      pkg = "browse-linux-arm64";
      hash = "sha256-kiqnWGto+WyT0pLMZRQy+cPxRaP36cBTJocFCEwnQxY=";
    };
  };
  source =
    sources.${stdenvNoCC.hostPlatform.system}
      or (throw "browse: unsupported system ${stdenvNoCC.hostPlatform.system}");
in
  stdenvNoCC.mkDerivation {
    pname = "browse";
    inherit version;

    src = fetchurl {
      url = "https://registry.npmjs.org/@opencode/${source.pkg}/-/${source.pkg}-${version}.tgz";
      inherit (source) hash;
    };

    sourceRoot = "package";

    # Preserve prebuilt binary code signatures on macOS.
    dontFixup = stdenvNoCC.hostPlatform.isDarwin;

    installPhase = ''
      runHook preInstall
      install -Dm755 bin/browse $out/bin/browse
      install -Dm644 LICENSE $out/share/licenses/browse/LICENSE
      runHook postInstall
    '';

    meta = {
      description = "MCP server and browser extension letting AI agents use your real browser";
      homepage = "https://github.com/anomalyco/browse";
      changelog = "https://github.com/anomalyco/browse/releases/tag/v${version}";
      license = lib.licenses.mit;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
      mainProgram = "browse";
      platforms = builtins.attrNames sources;
    };
  }
