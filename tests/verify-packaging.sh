#!/usr/bin/env bash
set -euo pipefail

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

# 1. Desktop entry validation
[ -f com.cisco.PacketTracer.desktop ] || fail "missing com.cisco.PacketTracer.desktop"
desktop-file-validate com.cisco.PacketTracer.desktop
grep -qx 'Exec=packettracer %f' com.cisco.PacketTracer.desktop || fail "desktop Exec mismatch"
grep -qx 'Icon=com.cisco.PacketTracer' com.cisco.PacketTracer.desktop || fail "desktop Icon mismatch"

# 2. Shared MIME XML validation
[ -f com.cisco.PacketTracer.xml ] || fail "missing com.cisco.PacketTracer.xml"
python3 - <<'PY'
import sys, xml.etree.ElementTree as ET
tree = ET.parse("com.cisco.PacketTracer.xml")
root = tree.getroot()
ns = "{http://www.freedesktop.org/standards/shared-mime-info}"
assert root.tag == f"{ns}mime-info", f"unexpected root tag {root.tag}"
expected = {"application/x-pkt", "application/x-pka", "application/x-pkz", "application/x-pks", "application/x-pksz"}
found = set()
for mt in root.findall(f"{ns}mime-type"):
    t = mt.attrib["type"]
    found.add(t)
    icon = mt.find(f"{ns}icon")
    assert icon is not None, f"missing icon for {t}"
    assert icon.attrib.get("name", "").startswith("com.cisco.PacketTracer.application-x-"), f"unprefixed icon for {t}"
assert found == expected, f"MIME mismatch: {found} != {expected}"
PY

# 2b. AppStream metainfo validation
[ -f com.cisco.PacketTracer.metainfo.xml ] || fail "missing com.cisco.PacketTracer.metainfo.xml"
appstreamcli validate --no-net com.cisco.PacketTracer.metainfo.xml

# 3. Launcher script syntax, env vars, 0-arg launch, space-arg forwarding, and Flatpak HOME persistence
[ -f packettracer.sh ] || fail "missing packettracer.sh"
bash -n packettracer.sh
grep -q 'QTWEBENGINE_DISABLE_SANDBOX=1' packettracer.sh || fail "missing QTWEBENGINE_DISABLE_SANDBOX=1"
grep -q 'QT_QPA_PLATFORM=xcb' packettracer.sh || fail "missing QT_QPA_PLATFORM=xcb"
grep -q 'PT9HOME=' packettracer.sh || fail "missing PT9HOME"

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT
mkdir -p "$tmpdir/opt/pt/bin" "$tmpdir/xdg-data"
cat > "$tmpdir/opt/pt/bin/PacketTracer" <<'EOF'
#!/usr/bin/env bash
printf 'PWD=%s\nHOME=%s\nPT9HOME=%s\nQPA=%s\nSANDBOX=%s\nARG1=%s\nARGC=%s\n' \
  "$(pwd)" "$HOME" "$PT9HOME" "${QT_QPA_PLATFORM:-}" "$QTWEBENGINE_DISABLE_SANDBOX" "${1:-}" "$#"
EOF
chmod +x "$tmpdir/opt/pt/bin/PacketTracer"

# 3a. 1-arg with spaces
out=$(PT_APP_ROOT="$tmpdir" bash packettracer.sh "/tmp/my lab 1.pkt")
grep -qx "PWD=$tmpdir/opt/pt/bin" <<<"$out" || fail "launcher CWD check failed: $out"
grep -qx "PT9HOME=$tmpdir/opt/pt" <<<"$out" || fail "launcher PT9HOME check failed: $out"
grep -qx "QPA=xcb" <<<"$out" || fail "launcher QT_QPA_PLATFORM=xcb check failed: $out"
grep -qx "SANDBOX=1" <<<"$out" || fail "launcher SANDBOX check failed: $out"
grep -qx "ARG1=/tmp/my lab 1.pkt" <<<"$out" || fail "launcher space-arg forwarding failed: $out"
grep -qx "ARGC=1" <<<"$out" || fail "launcher arg count failed: $out"

# 3b. 0-arg invocation + Flatpak persistent HOME redirection
out_flatpak=$(PT_APP_ROOT="$tmpdir" FLATPAK_ID="com.cisco.PacketTracer" XDG_DATA_HOME="$tmpdir/xdg-data" bash packettracer.sh)
grep -qx "HOME=$tmpdir/xdg-data" <<<"$out_flatpak" || fail "launcher Flatpak HOME persistence failed: $out_flatpak"
[ -d "$tmpdir/xdg-data" ] || fail "launcher did not ensure persistent XDG_DATA_HOME directory"
grep -qx "ARGC=0" <<<"$out_flatpak" || fail "launcher 0-arg count failed: $out_flatpak"
[ -f README.md ] && {
  grep -q '\.var/app/com\.cisco\.PacketTracer/data/' README.md || fail "README.md missing data/ save path"
  ! grep -q 'data/home' README.md || fail "README.md still mentions old data/home path"
}

# 4. Flatpak manifest structure and hardened permissions check
[ -f com.cisco.PacketTracer.yml ] || fail "missing com.cisco.PacketTracer.yml"
grep -qx 'app-id: com.cisco.PacketTracer' com.cisco.PacketTracer.yml || fail "manifest app-id mismatch"
grep -qx 'runtime: org.freedesktop.Platform' com.cisco.PacketTracer.yml || fail "manifest runtime mismatch"
grep -q "runtime-version: '24.08'" com.cisco.PacketTracer.yml || fail "manifest runtime-version mismatch"
grep -qx 'sdk: org.freedesktop.Sdk' com.cisco.PacketTracer.yml || fail "manifest sdk mismatch"
grep -qx 'command: packettracer' com.cisco.PacketTracer.yml || fail "manifest command mismatch"
grep -q 'build-options:' com.cisco.PacketTracer.yml || fail "manifest missing build-options block"
grep -q 'strip: false' com.cisco.PacketTracer.yml || fail "manifest missing strip: false"
grep -q 'no-debuginfo: true' com.cisco.PacketTracer.yml || fail "manifest missing no-debuginfo: true"
parse_err=$(flatpak-builder --show-deps com.cisco.PacketTracer.yml 2>&1 >/dev/null || true)
! printf '%s\n' "$parse_err" | grep -q 'Unknown property' || fail "flatpak-builder reported unknown manifest property: $parse_err"
grep -q 'ar x ' com.cisco.PacketTracer.yml || fail "manifest must use ar x for .deb unpacking"
! grep -q 'dpkg-deb' com.cisco.PacketTracer.yml || fail "manifest must not use dpkg-deb inside Freedesktop SDK"
grep -q -- '--socket=x11' com.cisco.PacketTracer.yml || fail "manifest missing --socket=x11"
grep -q -- '--share=ipc' com.cisco.PacketTracer.yml || fail "manifest missing --share=ipc"
grep -q -- '--device=dri' com.cisco.PacketTracer.yml || fail "manifest missing --device=dri"
for forbidden in '--share=network' '--filesystem' 'pulseaudio' 'session-bus' 'system-bus' '--device=all'; do
  ! grep -q -- "$forbidden" com.cisco.PacketTracer.yml || fail "forbidden permission $forbidden present in manifest"
done

echo "All static packaging checks passed."

# 5. Optional post-build OSTree, bundle, bloat, and ELF ldd verification
if [ "${1:-}" = "--post-build" ]; then
  [ -s PacketTracer.flatpak ] || fail "missing PacketTracer.flatpak"
  size=$(stat -c '%s' PacketTracer.flatpak)
  [ "$size" -gt 100000000 ] || fail "PacketTracer.flatpak unexpectedly small ($size bytes)"

  meta=$(ostree --repo=repo cat app/com.cisco.PacketTracer/x86_64/master /metadata)
  grep -qx 'shared=ipc;' <<<"$meta" || fail "metadata shared mismatch: $meta"
  grep -qx 'sockets=x11;' <<<"$meta" || fail "metadata sockets mismatch: $meta"
  grep -qx 'devices=dri;' <<<"$meta" || fail "metadata devices mismatch: $meta"
  for forbidden in 'network' 'filesystems=' 'pulseaudio' 'session-bus' 'system-bus'; do
    ! grep -q "$forbidden" <<<"$meta" || fail "forbidden metadata entry $forbidden: $meta"
  done

  tree=$(ostree --repo=repo ls -R app/com.cisco.PacketTracer/x86_64/master /files)
  for required in \
    '/files/bin/packettracer' \
    '/files/opt/pt/bin/PacketTracer' \
    '/files/share/applications/com.cisco.PacketTracer.desktop' \
    '/files/share/metainfo/com.cisco.PacketTracer.metainfo.xml' \
    '/files/share/mime/packages/com.cisco.PacketTracer.xml' \
    '/files/share/icons/hicolor/48x48/apps/com.cisco.PacketTracer.png'; do
    grep -q "$required" <<<"$tree" || fail "missing $required in OSTree /files"
  done
  ! grep -E '\.(AppImage|deb)$' <<<"$tree" || fail "leftover .AppImage or .deb bloat inside /files"

  exports=$(ostree --repo=repo ls -R app/com.cisco.PacketTracer/x86_64/master /export)
  for exported in \
    '/export/share/applications/com.cisco.PacketTracer.desktop' \
    '/export/share/mime/packages/com.cisco.PacketTracer.xml' \
    '/export/share/icons/hicolor/48x48/apps/com.cisco.PacketTracer.png' \
    '/export/share/icons/hicolor/128x128/apps/com.cisco.PacketTracer.png' \
    '/export/share/icons/hicolor/48x48/mimetypes/com.cisco.PacketTracer.application-x-pkt.png' \
    '/export/share/icons/hicolor/48x48/mimetypes/com.cisco.PacketTracer.application-x-pka.png' \
    '/export/share/icons/hicolor/48x48/mimetypes/com.cisco.PacketTracer.application-x-pkz.png' \
    '/export/share/icons/hicolor/48x48/mimetypes/com.cisco.PacketTracer.application-x-pks.png' \
    '/export/share/icons/hicolor/48x48/mimetypes/com.cisco.PacketTracer.application-x-pksz.png'; do
    grep -q "$exported" <<<"$exports" || fail "missing $exported in OSTree /export"
  done

  ldd_out=$(flatpak build build-dir bash -c 'LD_LIBRARY_PATH=/app/opt/pt/bin:/app/usr/lib ldd /app/opt/pt/bin/PacketTracer /app/opt/pt/bin/QtWebEngineProcess /app/opt/pt/bin/platforms/libqxcb.so /app/opt/pt/bin/xcbglintegrations/libqxcb-glx-integration.so /app/opt/pt/bin/tls/libqopensslbackend.so')
  if grep -q 'not found' <<<"$ldd_out"; then
    grep -B1 -A1 'not found' <<<"$ldd_out" >&2
    fail "unresolved shared libraries in PacketTracer binaries or Qt plugins"
  fi

  echo "All post-build bundle, sandbox metadata, and ELF checks passed."
fi
