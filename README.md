# T3 Code AppImage installer

A small per-user installer for the T3 Code Linux AppImage. It copies the
AppImage to a stable location, installs an icon, and adds T3 Code to the
desktop application menu. It does not need `sudo`.

## Graphical installer

Run:

```bash
./install-gui.sh
```

Choose the T3 Code AppImage, then keep the official icon or select your own
PNG. The interface uses Zenity.

## Terminal installer

```bash
./install.sh --appimage ~/Downloads/T3-Code-x86_64.AppImage
./install.sh --appimage ~/Downloads/T3-Code-x86_64.AppImage --icon ~/Pictures/t3.png
```

Running the installer again replaces the installed AppImage, which makes an
update use the same workflow.

To remove the installed files:

```bash
./install.sh --uninstall
```

The installer writes only to these user directories:

```text
~/.local/opt/t3-code
~/.local/bin
~/.local/share/applications
~/.local/share/icons
```
