{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.nixflix.byparr;
  inherit (config.virtualisation.oci-containers) backend;
in
{
  options.nixflix.byparr = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      example = true;
      description = "Whether or not to enable [Byparr](https://github.com/byparr/byparr), a FlareSolverr-compatible Cloudflare bypass proxy for Prowlarr.";
    };

    port = lib.mkOption {
      type = lib.types.number;
      default = 8192;
      description = "Host port for Byparr to listen on.";
    };

    image = lib.mkOption {
      type = lib.types.str;
      default = "ghcr.io/byparr/byparr:latest";
      description = "OCI image to use for Byparr.";
    };
  };

  config = lib.mkIf (config.nixflix.enable && cfg.enable) {
    assertions = [
      {
        assertion = !config.nixflix.flaresolverr.enable;
        message = "nixflix.byparr and nixflix.flaresolverr cannot both be enabled. They serve the same purpose (Cloudflare bypass proxy) and both register as a FlareSolverr indexer proxy in Prowlarr.";
      }
    ];

    virtualisation.oci-containers.containers.byparr = {
      inherit (cfg) image;
      ports = [ "${toString cfg.port}:8191" ];
      environment = {
        LOG_LEVEL = "info";
      };
    };

    systemd.services."byparr-wait" = {
      description = "Wait for Byparr to become ready";
      after = [ "${backend}-byparr.service" ];
      requires = [ "${backend}-byparr.service" ];
      wantedBy = [ "multi-user.target" ];

      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };

      script = ''
        for i in $(seq 1 30); do
          if ${pkgs.curl}/bin/curl -sf http://127.0.0.1:${toString cfg.port}/ >/dev/null 2>&1; then
            exit 0
          fi
          sleep 1
        done
        echo "Byparr did not become ready within 30s"
        exit 1
      '';
    };
  };
}
