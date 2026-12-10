# Cisco Packet Tracer 9.0.1 (Flatpak)

Offline, sandboxed Flatpak build of Cisco Packet Tracer 9.0.1.
Works on any `x86_64` Linux distro (Fedora, Debian, Ubuntu, Arch, openSUSE).

---

## Sandbox Permissions

| State | Permissions |
| :--- | :--- |
| **ON** | `x11`, `ipc`, `dri` (GUI window + GPU acceleration) |
| **OFF** | Network, host/home folders, audio, mic, D-Bus, USB, webcam, Bluetooth, printers, SSH/GPG |

---

## 1. Prerequisites

Install `flatpak` and `flatpak-builder`:

```bash
# Fedora
sudo dnf install flatpak flatpak-builder

# Debian / Ubuntu
sudo apt install flatpak flatpak-builder

# Arch
sudo pacman -S flatpak flatpak-builder
```

Add Flathub and install the `24.08` runtime + SDK:

```bash
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak install --user -y flathub org.freedesktop.Platform//24.08 org.freedesktop.Sdk//24.08
```

---

## 2. Build `.flatpak`

Download `CiscoPacketTracer_901_Ubuntu_64bit.deb` from Cisco NetAcad and put it in `files/`:

```text
files/CiscoPacketTracer_901_Ubuntu_64bit.deb
```

Build and export `PacketTracer.flatpak`:

```bash
flatpak-builder --user --force-clean --repo=repo build-dir com.cisco.PacketTracer.yml
flatpak build-bundle repo PacketTracer.flatpak com.cisco.PacketTracer
```

Optional build check:

```bash
bash tests/verify-packaging.sh --post-build
```

---

## 3. Install & Run (Any `x86_64` Distro)

Copy `PacketTracer.flatpak` to target machine and run:

```bash
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak install --user -y PacketTracer.flatpak
flatpak run com.cisco.PacketTracer
```

---

## 4. Saved Files & Offline Mode

Saved `.pkt` / `.pka` files live here on host:

```text
~/.var/app/com.cisco.PacketTracer/data/home/
```

Optional host shortcut (keeps sandbox closed while giving 1-click access from your home folder):

```bash
ln -s ~/.var/app/com.cisco.PacketTracer/data/home ~/PacketTracer
```

App runs offline by default (blocks telemetry and login loop).
If first launch ever asks for a one-time NetAcad login, run once with network:

```bash
flatpak run --share=network com.cisco.PacketTracer
```

---

## 5. Update to New Cisco Version

1. Put new `.deb` in `files/`.
2. Update `.deb` filename in `com.cisco.PacketTracer.yml`.
3. Update version number in `com.cisco.PacketTracer.desktop`, `com.cisco.PacketTracer.metainfo.xml`, and `README.md` (if major version changes to 10, update `PT9HOME` in `packettracer.sh` and `tests/verify-packaging.sh`).
4. Rebuild `PacketTracer.flatpak` and run `flatpak install --user -y PacketTracer.flatpak`. Existing saves stay intact.

---

## Disclaimer & License

- Unofficial community packaging scripts, not affiliated with or endorsed by Cisco Systems, Inc.
- Cisco Packet Tracer is proprietary software owned by Cisco. No Cisco binaries or assets are included in this repository. Users must download the `.deb` installer directly from Cisco Networking Academy under Cisco's EULA.
- Build scripts in this repository are released under the [MIT License](LICENSE).
