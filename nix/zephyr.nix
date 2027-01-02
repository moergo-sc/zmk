{ stdenvNoCC, lib, fetchgit, runCommand }:
let
  manifestJSON = builtins.fromJSON (builtins.readFile ./manifest.json);

  mkModule = { name, revision, url, sha256, ... }:
    stdenvNoCC.mkDerivation (finalAttrs: {
      name = "zmk-module-${name}";

      src = fetchgit {
        inherit name url sha256;
        rev = revision;
      };

      dontUnpack = true;
      dontBuild = true;

      installPhase = ''
        mkdir $out
        ln -s ${finalAttrs.src} $out/${name}
      '';

      passthru = {
        modulePath = "${finalAttrs.finalPackage}/${name}";
      };
   });

  modules = lib.listToAttrs (lib.forEach manifestJSON ({ name, ... }@args:
    lib.nameValuePair name (mkModule args)));
in


# Zephyr with no modules, from the frozen manifest.
# For now the modules are passed through as passthru
stdenvNoCC.mkDerivation {
  name = "zephyr";
  src = modules.zephyr.src;

  patches = [
    # Backport of the zephyrproject-rtos/zephyr#82130 input_report() guard that
    # refuses to block in the system workqueue, extended to also refuse to block
    # in the input thread.
    ./input-report-no-block.patch
    # Backport of the zephyrproject-rtos/zephyr#123292 bluetooth patch to reset
    # the incompat state on a rejected peripheral Connection Parameters Request
    ./bluetooth-reset-incompat.patch
  ];

  dontBuild = true;

  # This awkward structure is required by
  #   COMMAND ${PYTHON_EXECUTABLE} ${ZEPHYR_BASE}/../tools/uf2/utils/uf2conv.py
  installPhase = ''
    mkdir -p $out/zephyr
    mv * $out/zephyr

    # uf2 is gone, not sure what replaced it
  '';

  passthru = {
    modules = removeAttrs modules ["zephyr"];
  };
}
