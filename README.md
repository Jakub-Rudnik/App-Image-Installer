# AppImage Installer

A small, universal AppImage installer for Linux. It copies each AppImage to a
stable location and adds it to the current user's application menu. It does not
need `sudo`.

## Graphical installer

```bash
./install-gui.sh
```

Choose an AppImage, give the application a readable name, then use the built-in
icon or select a PNG or SVG. The interface uses Zenity.

## Terminal installer

```bash
./install.sh --appimage ~/Downloads/MyApp.AppImage
./install.sh --appimage ~/Downloads/MyApp.AppImage --name "My App" --icon ~/Pictures/my-app.svg
```

Installing the same application name again updates its installed AppImage.

```bash
./install.sh --list
./install.sh --uninstall my-app
```

Installed files live under `~/.local/opt/app-images`, `~/.local/bin`, and the
standard per-user application and icon directories under `~/.local/share`.
