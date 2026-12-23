# Tomrade's apt repository

Installs [Tomrade](https://tomrade.com) on Debian 12 or later and Ubuntu 22.04 or later, x86-64 or arm64:

```sh
curl -fsSL https://tomrade.com/apt.sh | sudo sh
```

That adds this repository and its signing key, then installs the package. By hand:

```sh
sudo mkdir -p /etc/apt/keyrings
sudo curl -fsSL -o /etc/apt/keyrings/tomrade.asc https://raw.githubusercontent.com/haoyuant/tomrade-apt/main/tomrade.asc
sudo curl -fsSL -o /etc/apt/sources.list.d/tomrade.sources https://raw.githubusercontent.com/haoyuant/tomrade-apt/main/tomrade.sources
sudo apt update && sudo apt install tomrade
```

| To | Run |
|---|---|
| Update | `sudo apt update && sudo apt install tomrade`, then restart Tomrade |
| Uninstall | `sudo apt remove tomrade` |
| Remove the repository too | `sudo rm /etc/apt/sources.list.d/tomrade.sources /etc/apt/keyrings/tomrade.asc` |

apt updates this copy; the app does not update itself. Your projects in `~/Tomrade` stay when you uninstall. If a Tomrade entry stays in your menu, delete `~/.local/share/applications/tomrade.desktop`.

## How it works

The package is the AppImage of [Tomrade's stable release](https://github.com/haoyuant/tomrade/releases), repacked. `.github/workflows/publish.yml` looks for a new one every hour, installs and starts it on Ubuntu and Debian, and only then publishes. The files apt reads are the assets of the release named `stable`.

To publish a packaging fix for the same Tomrade version, raise the number in `REVISION` and run Publish; to go back to 1, wait for the next Tomrade version.

Report problems with the app at [haoyuant/tomrade](https://github.com/haoyuant/tomrade/issues).
