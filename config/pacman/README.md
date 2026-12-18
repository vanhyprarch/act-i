# Pinned packages (Act I)

The menu stack is pinned in /etc/pacman.conf so a routine `pacman -Syu`
cannot break it:

    IgnorePkg = hyprland aquamarine hyprcursor hyprgraphics hyprland-guiutils hyprlang hyprtoolkit hyprutils hyprwire xdg-desktop-portal-hyprland quickshell qt6-base qt6-declarative qt6-svg qt6-wayland qt6-translations nvidia-utils nvidia-open

Why the whole family: Hyprland links against aquamarine/hyprutils/... by
soname, and Quickshell uses private Qt APIs (it warns when Qt is newer than
the Qt it was built against). Pinning only hyprland/quickshell would leave a
partial upgrade.

nvidia-utils, nvidia-open (NVIDIA PCs only; harmless elsewhere): NVIDIA's userspace must match the
kernel modules exactly (nvidia-open-act1-dv for Act I's kernel and Arch's nvidia-open for the rescue
kernel, both LibreELEC x CB1's driver version, install/packages-nvidia.txt).

To update deliberately: remove the line (or pass --ignore ''), upgrade the
family together, test the menu, then restore the pin.
