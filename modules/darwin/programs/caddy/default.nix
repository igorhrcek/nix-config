{
  config,
  lib,
  pkgs,
  ...
}: let
  homeDir = config.home.homeDirectory;
  caddyDir = "${homeDir}/.config/caddy";
  routesDir = "${caddyDir}/routes";
  caddyfilePath = "${caddyDir}/Caddyfile";

  caddyRoute = pkgs.writeShellScriptBin "caddy-route" ''
    set -euo pipefail

    ROUTES_DIR=${lib.escapeShellArg routesDir}
    CADDYFILE=${lib.escapeShellArg caddyfilePath}
    CADDY=${lib.escapeShellArg "${pkgs.caddy-cloudflare}/bin/caddy"}

    usage() {
      cat <<'EOF'
Usage:
  caddy-route add <subdomain> <port|host:port>   Expose a local app at https://<subdomain>.igor.fail
  caddy-route rm <subdomain>                     Remove a route
  caddy-route list                               List configured routes
  caddy-route reload                             Validate and reload Caddy
EOF
    }

    reload_caddy() {
      "$CADDY" validate --config "$CADDYFILE" --adapter caddyfile >/dev/null
      "$CADDY" reload --config "$CADDYFILE" --adapter caddyfile
    }

    cmd="''${1:-help}"
    case "$cmd" in
      add)
        if [ $# -ne 3 ]; then
          usage >&2
          exit 1
        fi
        sub="$2"
        target="$3"
        if ! [[ "$sub" =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?$ ]]; then
          echo "error: invalid subdomain '$sub' (use letters, digits, hyphens)" >&2
          exit 1
        fi
        if [[ "$target" =~ ^[0-9]+$ ]]; then
          upstream="127.0.0.1:$target"
        else
          upstream="$target"
        fi

        mkdir -p "$ROUTES_DIR"
        route_file="$ROUTES_DIR/$sub.caddy"
        tmp_file="$ROUTES_DIR/.$sub.caddy.tmp"
        cat > "$tmp_file" <<EOF
@$sub host $sub.igor.fail
handle @$sub {
  reverse_proxy $upstream
}
EOF
        mv "$tmp_file" "$route_file"
        reload_caddy
        echo "Routed https://$sub.igor.fail -> $upstream"
        ;;
      rm|remove|delete)
        if [ $# -ne 2 ]; then
          usage >&2
          exit 1
        fi
        sub="$2"
        route_file="$ROUTES_DIR/$sub.caddy"
        if [ ! -f "$route_file" ]; then
          echo "error: route '$sub' not found ($route_file)" >&2
          exit 1
        fi
        rm -f "$route_file"
        reload_caddy
        echo "Removed https://$sub.igor.fail"
        ;;
      list|ls)
        mkdir -p "$ROUTES_DIR"
        shopt -s nullglob
        files=("$ROUTES_DIR"/*.caddy)
        if [ ''${#files[@]} -eq 0 ]; then
          echo "No custom routes configured in $ROUTES_DIR (all *.igor.fail fall through to DDEV)."
          exit 0
        fi
        for f in "''${files[@]}"; do
          name="$(basename "$f" .caddy)"
          upstream="$(awk '/reverse_proxy/{print $2; exit}' "$f")"
          printf 'https://%s.igor.fail -> %s\n' "$name" "$upstream"
        done
        ;;
      reload)
        reload_caddy
        echo "Caddy reloaded."
        ;;
      *)
        usage
        ;;
    esac
  '';
in {
  home.packages = [
    pkgs.caddy-cloudflare
    caddyRoute
  ];

  home.file.".config/caddy/Caddyfile".text = ''
    {
    	admin 127.0.0.1:2019
    }

    *.igor.fail {
    	import /var/lib/caddy/tailscale-bind.caddy

    	tls {
    		dns cloudflare {env.CLOUDFLARE_API_TOKEN}
    		resolvers 1.1.1.1
    	}

    	@omlx host omlx.igor.fail
    	handle @omlx {
    		reverse_proxy 127.0.0.1:8000 {
    			flush_interval -1
    		}
    	}

    	import ${routesDir}/*.caddy

    	# Default fallback: forward unmatched *.igor.fail subdomains to DDEV's local Traefik router.
    	handle {
    		reverse_proxy https://127.0.0.1:443 {
    			transport http {
    				tls_insecure_skip_verify
    			}
    		}
    	}
    }

    # DDEV Mailpit over HTTPS (https://<project>.igor.fail:8026)
    *.igor.fail:8026 {
    	import /var/lib/caddy/tailscale-bind.caddy

    	tls {
    		dns cloudflare {env.CLOUDFLARE_API_TOKEN}
    		resolvers 1.1.1.1
    	}

    	reverse_proxy https://127.0.0.1:8026 {
    		transport http {
    			tls_insecure_skip_verify
    		}
    	}
    }
  '';

  home.activation.caddy = lib.hm.dag.entryAfter ["writeBoundary"] ''
    run mkdir -p ${lib.escapeShellArg routesDir}
  '';
}
