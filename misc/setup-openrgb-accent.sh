#!/usr/bin/env bash
# Standalone host setup helper; this is not part of the stowed desktop runtime.
set -euo pipefail

if [[ "$(id -u)" -ne 0 ]]; then
  echo "error: this script must be run as root" >&2
  exit 1
fi

usage() {
  echo "usage: $0 <username> [--remove]" >&2
  exit 1
}

[[ $# -lt 1 || $# -gt 2 ]] && usage

USER_NAME="$1"
MODE="${2:-install}"

if ! id "${USER_NAME}" >/dev/null 2>&1; then
  echo "error: user '${USER_NAME}' does not exist" >&2
  exit 1
fi

if [[ "$(systemctl show -p LoadState --value openrgb.service)" == "not-found" ]]; then
  echo "error: openrgb.service does not exist" >&2
  exit 1
fi

HOME_DIR="$(getent passwd "${USER_NAME}" | cut -d: -f6)"

OVERRIDE_DIR="/etc/systemd/system/openrgb.service.d"
OVERRIDE_FILE="${OVERRIDE_DIR}/override.conf"

SLEEP_SERVICE="/etc/systemd/system/openrgb-sleep.service"
LEGACY_AFTER_SLEEP_SERVICE="/etc/systemd/system/openrgb-after-sleep.service"
LEGACY_BEFORE_SLEEP_SERVICE="/etc/systemd/system/openrgb-before-sleep.service"
BEFORE_SHUTDOWN_SERVICE="/etc/systemd/system/openrgb-before-shutdown.service"

SWITCH_COMMAND="/usr/local/bin/_openrgb-accent-update.sh"

if [[ "${MODE}" == "--remove" ]]; then
  systemctl disable --now openrgb-sleep.service 2>/dev/null || true
  systemctl disable --now openrgb-after-sleep.service 2>/dev/null || true
  systemctl disable --now openrgb-before-sleep.service 2>/dev/null || true
  systemctl disable --now openrgb-before-shutdown.service 2>/dev/null || true

  rm -f \
    "${OVERRIDE_FILE}" \
    "${SLEEP_SERVICE}" \
    "${LEGACY_AFTER_SLEEP_SERVICE}" \
    "${LEGACY_BEFORE_SLEEP_SERVICE}" \
    "${BEFORE_SHUTDOWN_SERVICE}" \
    "${SWITCH_COMMAND}"

  rmdir --ignore-fail-on-non-empty "${OVERRIDE_DIR}" 2>/dev/null || true

  systemctl daemon-reload
  exit 0
fi

if [[ "${MODE}" != "install" ]]; then
  usage
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "error: python3 is required" >&2
  exit 1
fi

mkdir -p "${OVERRIDE_DIR}"

# Remove units created by older versions. The post-resume command must be an
# ExecStop action: a service ordered After=sleep.target still starts before the
# actual suspend operation and races with systemd-suspend.service.
systemctl disable --now openrgb-after-sleep.service 2>/dev/null || true
systemctl disable --now openrgb-before-sleep.service 2>/dev/null || true
rm -f "${LEGACY_AFTER_SLEEP_SERVICE}" "${LEGACY_BEFORE_SLEEP_SERVICE}"

cat > "${OVERRIDE_FILE}" <<EOF
[Service]
ExecStartPost=/usr/bin/systemd-run --collect --quiet --on-active=5s ${SWITCH_COMMAND}
ExecStop=${SWITCH_COMMAND} off
EOF

cat > "${SLEEP_SERVICE}" <<EOF
[Unit]
Description=Manage OpenRGB lighting around sleep
DefaultDependencies=no
StopWhenUnneeded=yes
Before=sleep.target
After=openrgb.service
Requires=openrgb.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=${SWITCH_COMMAND} off
ExecStop=${SWITCH_COMMAND}

[Install]
WantedBy=sleep.target
# vim: ft=systemd
EOF

cat > "${BEFORE_SHUTDOWN_SERVICE}" <<EOF
[Unit]
Description=Turn off OpenRGB lighting before shutdown
Before=shutdown.target reboot.target halt.target
Requires=openrgb.service

[Service]
Type=oneshot
ExecStart=${SWITCH_COMMAND} off

[Install]
WantedBy=halt.target reboot.target shutdown.target
# vim: ft=systemd
EOF

cat > "${SWITCH_COMMAND}" <<EOF
#!/usr/bin/env bash
set -euo pipefail

accent_file="${HOME_DIR}/.local/share/ignis/accent.txt"

# Rescan devices before applying any colour, including black.
# A failed rescan must not prevent colour application.
if ! timeout 10s python3 - <<'PYTHON'
import socket
import struct

HEADER = struct.Struct("<4sIII")

REQUEST_PROTOCOL_VERSION = 40
REQUEST_RESCAN_DEVICES = 140
DETECTION_COMPLETE = 103

PROTOCOL_VERSION = 6


def receive(sock, size):
    data = bytearray()

    while len(data) < size:
        chunk = sock.recv(size - len(data))

        if not chunk:
            raise ConnectionError("OpenRGB server disconnected")

        data.extend(chunk)

    return bytes(data)


def send_packet(sock, packet_id, payload=b""):
    sock.sendall(
        HEADER.pack(b"ORGB", 0, packet_id, len(payload)) + payload
    )


def receive_packet(sock):
    magic, device, packet_id, size = HEADER.unpack(
        receive(sock, HEADER.size)
    )

    if magic != b"ORGB":
        raise RuntimeError("Invalid OpenRGB packet")

    return packet_id, receive(sock, size)


with socket.create_connection(("127.0.0.1", 6742), timeout=10) as sock:
    # Negotiate SDK protocol version.
    send_packet(
        sock,
        REQUEST_PROTOCOL_VERSION,
        struct.pack("<I", PROTOCOL_VERSION),
    )

    while True:
        packet_id, payload = receive_packet(sock)

        if packet_id == REQUEST_PROTOCOL_VERSION:
            server_version = struct.unpack("<I", payload)[0]
            break

    if server_version < PROTOCOL_VERSION:
        raise RuntimeError(
            f"OpenRGB SDK protocol 6 required; server supports {server_version}"
        )

    # Trigger server-side device detection.
    send_packet(sock, REQUEST_RESCAN_DEVICES)

    # Wait until device detection has completed.
    while True:
        packet_id, payload = receive_packet(sock)

        if packet_id == DETECTION_COMPLETE:
            break
PYTHON
then
  echo "warning: OpenRGB device rescan failed; applying colour anyway" >&2
fi

# Determine the requested colour.
if [[ ! -f "\${accent_file}" || "\${1:-}" == "off" ]]; then
  colour="000000"
else
  colour="\$(cat "\${accent_file}")"
fi

# Apply the colour through the running SDK server.
openrgb --client 127.0.0.1:6742 \
  --mode direct \
  --color "\${colour}"
EOF

chmod +x "${SWITCH_COMMAND}"

systemctl daemon-reload

systemctl enable openrgb.service
systemctl enable openrgb-sleep.service
systemctl enable openrgb-before-shutdown.service

echo "Set /usr/local/bin/_openrgb-accent-update.sh as your post accent colour change command in the settings"
