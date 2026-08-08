<img src="zrep-logo.png" width="150" align="left">

# Zrep Package Installer (zpi)

zpi is a powerful and user-friendly package manager for the Zsh shell. It allows you to easily install, manage, and share Zsh packages, such as plugins, themes, and scripts, directly from a central repository.

## What is it?

`zpi` in and of itself is the command line tool that you use to install and manage scripts that are placed in `$fpath` used by Zsh. The packages are available on [the zrep website](https://zrep.kekepower.com) where you can, if you want to share your own scripts, register for an account. By sharing your scripts with the community, you are probably making somebody's day easier.

You can read more in the Wiki.

## Key Features

- **Easy Installation**: zpi simplifies the process of installing Zsh packages. With a single command, you can install packages from the zrep repository.

- **Package Management**: zpi provides a set of commands to manage your installed packages. You can list, enable, disable, update, and remove packages effortlessly.

- **Centralized Repository**: All packages are stored in a central repository, making it convenient to discover and share Zsh packages with the community.

- **Automatic Setup**: zpi automatically sets up the necessary configuration files and directories, ensuring a smooth integration with your Zsh environment.

- **Customizable**: zpi allows you to customize the installation directory and other settings through a configuration file.

## Getting Started

Install `jq`, `unzip` (including `zipinfo`), either `curl`, `wget`, or `wget2`, and a SHA-256 tool (`sha256sum` or `shasum`). Then run `zpi init`. zpi will guide you through setup, create the required configuration files, and offer to use `$HOME/bin/zpi` as the command path.

Package metadata must include the SHA-256 digest of the published archive. zpi verifies that digest before inspecting or extracting a download.

Use `zpi search <search term>` or **[the zrep website](https://zrep.kekepower.com)** to find useful scripts.

Once initialized, you can explore and install packages using commands like `zpi install <author/package>`, `zpi list`, and `zpi enable <author/package>`.

## Contributing

zpi is an open-source project, and contributions are welcome! If you have any ideas, bug reports, or feature requests, please open an issue on the GitHub repository.

## License

zpi is released under the MIT License.
