# GHC 9.12.4 ships time-1.14 and Cabal-syntax-3.14; language-docker and spdx cap below those, breaking hadolint.
# Drop once nixpkgs relaxes the bound upstream.
final: prev: {
  haskell = prev.haskell // {
    packageOverrides = hfinal: hprev:
      (prev.haskell.packageOverrides hfinal hprev)
      // {
        language-docker = final.haskell.lib.compose.doJailbreak hprev.language-docker;
        spdx = final.haskell.lib.compose.doJailbreak hprev.spdx;
      };
  };
}
