#!/bin/sh
# Optional: trust a TLS-terminating reverse proxy in front of this container.
#
#   TRUSTED_PROXIES  comma-separated IPs/CIDRs of that proxy (default: empty =
#                    disabled; the TCP peer address is the client IP)
#   REAL_IP_HEADER   header the proxy puts the client IP in
#                    (default: X-Forwarded-For)
#
# When set, nginx's realip module rewrites $remote_addr from that header for
# requests coming from the listed addresses only, so the backend still gets a
# single, non-spoofable X-Forwarded-For value.
set -eu

out=/etc/nginx/conf.d/00-real-ip.conf
rm -f "$out"

if [ -z "${TRUSTED_PROXIES:-}" ]; then
    exit 0
fi

header="${REAL_IP_HEADER:-X-Forwarded-For}"
case "$header" in
    ''|*[!A-Za-z0-9-]*)
        echo "25-real-ip.sh: invalid REAL_IP_HEADER '$header'" >&2
        exit 1 ;;
esac

conf=""
for p in $(echo "$TRUSTED_PROXIES" | tr ',' ' '); do
    case "$p" in
        *[!0-9A-Fa-f:./]*)
            echo "25-real-ip.sh: invalid entry in TRUSTED_PROXIES: '$p'" >&2
            exit 1 ;;
    esac
    conf="${conf}set_real_ip_from ${p};
"
done

printf '%sreal_ip_header %s;\nreal_ip_recursive on;\n' "$conf" "$header" > "$out"
echo "25-real-ip.sh: trusting $TRUSTED_PROXIES via $header"
