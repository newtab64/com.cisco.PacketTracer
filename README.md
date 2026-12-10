# Cisco Packet Tracer 9.0.1 Flatpak

Locked-down Flatpak build of Cisco Packet Tracer 9.0.1. Works on any x86_64 Linux distro with Flatpak (Fedora, Arch, Debian, Ubuntu, openSUSE, etc.).

## Permissions
- ON: `--socket=x11`, `--share=ipc`, `--device=dri` (X11/XWayland GUI + GPU)
- OFF: network, host/home folders, audio, mic, D-Bus, USB, webcam, Bluetooth, printers, SSH/GPG keys

## Build Tutorial (From `.deb` to `.flatpak`)
1. Install `flatpak` and `flatpak-builder`:
   - Fedora: `sudo dnf install flatpak flatpak-builder`
   - Debian/Ubuntu: `sudo apt install flatpak flatpak-builder`
   - Arch: `sudo pacman -S flatpak flatpak-builder`
2. Download `CiscoPacketTracer_901_Ubuntu_64bit.deb` from Cisco NetAcad and put it in `files/`
3. Add Flathub and install 24.08 runtime + SDK:
   ```bash
   flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
   flatpak install --user -y flathub org.freedesktop.Platform//24.08 org.freedesktop.Sdk//24.08
   ```
4. Build and export `PacketTracer.flatpak`:
   ```bash
   flatpak-builder --user --force-clean --repo=repo build-dir com.cisco.PacketTracer.yml
   flatpak build-bundle repo PacketTracer.flatpak com.cisco.PacketTracer
   ```
5. Verify build (optional):
   ```bash
   bash tests/verify-packaging.sh --post-build
   ```

## Install `.flatpak` (Any x86_64 Linux Distro)
```bash
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak install --user -y PacketTracer.flatpak
flatpak run com.cisco.PacketTracer
```

## Update When Cisco Releases New Version
1. Put new `.deb` in `files/`
2. Update `.deb` filename in `com.cisco.PacketTracer.yml`
3. Update version number in `com.cisco.PacketTracer.desktop` and `README.md` (if major version changes from 9 to 10, update `PT9HOME` in `packettracer.sh` and `tests/verify-packaging.sh`)
4. Rebuild `PacketTracer.flatpak` and run `flatpak install --user -y PacketTracer.flatpak` (existing `.pkt` saves stay intact)

## Notes
- Saved `.pkt` / `.pka` files stay in: `~/.var/app/com.cisco.PacketTracer/data/home/`
- Runs offline by default (blocks telemetry and login loop). For one-time NetAcad login only:
  ```bash
  flatpak run --share=network com.cisco.PacketTracer
  ```
