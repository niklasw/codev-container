# codev: a dev container for VS Code (and nvim)

An example of developing inside a container: compiler, clangd, gdb and
Claude Code live in the image, your source stays on the host and is mounted
into the container at `/work`. VS Code connects to the container through the
Dev Containers extension, so IntelliSense, builds, debugging and the terminal
all see the container's toolchain, not your machine's.

The `Containerfile` here is an **example** with a general C/C++ toolset. Bring
your own for your project; the parts it must keep are listed under
[Writing your own Containerfile](#writing-your-own-containerfile).

The container engine is **Podman**, used from the command line. Docker and the
Desktop apps work too, see [Alternatives](#alternatives-podman-desktop-docker).

## Files

| File | Purpose |
| --- | --- |
| `Containerfile` | Example image: Ubuntu 24.04, GCC, CMake/Ninja, clangd, gdb, Python, nvim, Claude Code, podman. |
| `containers.conf` | Settings for podman *inside* the container, copied into the image. |
| `.devcontainer/devcontainer.json` | VS Code config for **Linux** hosts. |
| `.devcontainer/windows/devcontainer.json` | VS Code config for **Windows** hosts (Podman inside WSL2). |
| `compose.yml` | Linux only, optional: a long-lived container without VS Code (used for nvim). |
| `codev.rc` | Linux only, optional: a `codev` shell command that starts one compose container per project. |
| `.gitattributes` | Forces LF line endings, also on Windows checkouts. |

## Using it in your project

Copy into your project the config for your OS, plus your Containerfile:

| You are on | Copy | To |
| --- | --- | --- |
| Linux | `.devcontainer/devcontainer.json` | `<project>/.devcontainer/devcontainer.json` |
| Windows | `.devcontainer/windows/devcontainer.json` | `<project>/.devcontainer/devcontainer.json` |

With a single `devcontainer.json` at that place, VS Code uses it without
asking. If the project is shared between Linux and Windows users, keep both,
in the same layout as here: VS Code then asks which one to use, and you pick
the one for your OS.

In the config, set `"image"` to the name you build your image under (here
`localhost/codev:latest`, which is what `podman build -t codev` produces).
Copy `.gitattributes` too, at least if anyone works from Windows.

### ssh keys for git

To let git push over ssh from inside the container, make a folder on the host
with only the keys the container should have (for example a GitHub key just
for this), plus a `config` and `known_hosts` if you use them:

```sh
mkdir -m 700 ~/.ssh-codev
cp ~/.ssh/id_ed25519_github* ~/.ssh/known_hosts ~/.ssh-codev/
```

Then point `CODEV_SSH_DIR` at it, in `~/.bashrc` or similar, *before*
starting VS Code or compose (on Windows: in the Ubuntu shell's `~/.bashrc`):

```sh
export CODEV_SSH_DIR=~/.ssh-codev
```

The folder is mounted read-only at `/home/dev/.ssh`. Check from inside the
container with `ssh -T git@github.com`.

## Quick start: Windows

The code, Podman and the containers all live inside WSL2; VS Code runs on
Windows and connects to WSL.

You need:

- **WSL2** with an Ubuntu distro (`wsl --install -d Ubuntu` in PowerShell).
- **VS Code** on Windows, with the **WSL** (`ms-vscode-remote.remote-wsl`)
  and **Dev Containers** (`ms-vscode-remote.remote-containers`) extensions.

Steps:

1. **Install Podman in WSL** and set up
   [ssh keys for git](#ssh-keys-for-git). In the Ubuntu shell:

   ```sh
   sudo apt update && sudo apt install -y podman
   ```

2. **Put your code inside WSL**, not on `C:\`: clone into for example
   `~/src/myproj`. Files on the Windows drive are very slow from inside the
   container; a C++ build plus clangd indexing there is painful.
3. **Build your image** once, in the folder with your Containerfile:

   ```sh
   podman build -t codev -f Containerfile .
   ```

4. **Open the project in VS Code** from the Ubuntu shell: `cd ~/src/myproj`,
   then `code .`. VS Code opens on Windows, connected to WSL (the status bar,
   bottom left, shows `WSL: Ubuntu`).
5. **Tell VS Code to use Podman**: press `Ctrl+,`, search for `docker path`
   and set **Dev › Containers: Docker Path** to `podman`. The settings have a
   *User* and a *Remote [WSL: Ubuntu]* tab; if VS Code still calls `docker`,
   set it in the Remote tab as well.
6. **Reopen in the container**: VS Code pops up *Reopen in Container*. If
   not, press `Ctrl+Shift+P` and run **Dev Containers: Reopen in Container**.

The first start takes a while (VS Code installs its server in the container).
The status bar then shows `Dev Container: codev (Windows)`, and the
terminal (`` Ctrl+` ``) is a shell inside the container.

GUI apps (for example Qt) via WSLg are off by default and untested; the
Windows config has commented-out lines to try it.

## Quick start: Linux

1. Install Podman (`sudo dnf install podman` / `sudo apt install podman`) and
   VS Code with the **Dev Containers** extension. Use the Microsoft RPM/deb of
   VS Code, not the Flatpak: the Flatpak sandbox can't see Podman.
2. In VS Code settings (`Ctrl+,`), search for `docker path` and set
   **Dev › Containers: Docker Path** to `podman`. (In the file, that is
   `"dev.containers.dockerPath": "podman"` in
   `~/.config/Code/User/settings.json`.)
3. Set up [ssh keys for git](#ssh-keys-for-git), and create
   `~/.config/nvim-containers` (see [Without VS Code](#without-vs-code-nvim)).
4. Build the image: `podman build -t codev -f Containerfile .`
5. Open the project (`code ~/src/myproj`) and run
   **Dev Containers: Reopen in Container**.

The Linux config also passes through the Wayland socket and GPU, so GUI
applications you build (with `qt6-wayland` etc. in your image) open as
normal windows on your desktop.

### Without VS Code (nvim)

Load the `codev` command once, in `~/.bashrc` or `~/.zshrc` (use the path
where you cloned this repo):

```sh
source ~/src/codev-container/codev.rc
```

Then, from any project folder:

```sh
cd ~/src/myproj
codev            # nvim in the container
codev bash       # or any other command, in the same container
codev --private claude   # same container, second Claude account
codev --env API_TOKEN claude   # pass a variable from this shell
codev down       # stop and remove this folder's container
```

Each project folder gets its own container, `codev-myproj`, with that
folder at `/work`. The first `codev` creates it; later ones reuse it.
If `CODEV_SSH_DIR` isn't set, it asks for the folder (default
`~/.ssh-codev`) once per shell.
All of them share the image and the `codev-*` volumes, so nvim plugins are
installed only once. Two folders with the same name (for example two
`~/a/app` and `~/b/app`) would share a container; rename one.

Two Claude accounts (say work and private): the container mounts both your
`~/.claude` and `~/.claude-private` (created if missing). `codev --private`
runs the command with `CLAUDE_CONFIG_DIR` pointing at the second, so
`codev --private claude` logs in and keeps its settings and history there.
Everything else, without `--private`, uses `~/.claude`.

Environment variables, for example an API token for one project:

- `codev --env NAME` (or `-e NAME`) copies `NAME` from your shell into the
  command; `--env NAME=value` sets it directly. Prefer the first for
  secrets, so the value doesn't end up in your shell history.
- Or put `NAME=value` lines in `~/.config/codev/codev-myproj.env` (the
  container name, plus `.env`). Every `codev` in that folder then sets
  them. The file is outside the project, so it can't be committed by
  mistake; `chmod 600` it.

Like `--private`, these apply to the command `codev` starts, not to the
container, so changing them takes effect on the next `codev` without
recreating anything. A shell opened in the container some other way (VS
Code, `podman exec` by hand) doesn't have them.

After rebuilding the image, remove the old containers so the next `codev`
creates them from the new image: `codev down` in each project folder, or
`podman rm -f codev-myproj` (`podman ps -a` lists them).

Without the script, by hand:

```sh
PROJECT_DIR=~/src/myproj podman compose up -d --build
podman exec -it codev nvim .
```

The container uses its own nvim config, `~/.config/nvim-containers` on the
host (start with a copy of `~/.config/nvim`). It is writable, so lazy.nvim
can update its lock file; plugins and LSP servers install into a volume and
are built against the container's libraries. The VS Code config mounts it
too, so the folder must exist even if you don't use nvim. The
[devcontainer CLI](https://github.com/devcontainers/cli) works too:

```sh
devcontainer up   --docker-path podman --workspace-folder .
devcontainer exec --docker-path podman --workspace-folder . nvim .
```

## Alternatives: Podman Desktop, Docker

These work with the same configs, with small changes:

- **Podman Desktop** (Windows/Linux): a GUI on top of the same Podman. On
  Windows it runs Podman in its own WSL machine rather than in your Ubuntu
  distro, so the "code inside WSL" advice above doesn't carry over directly.
  Keep **Docker Path** set to `podman`.
- **Docker Desktop** / Docker Engine: leave **Docker Path** at its default
  (`docker`) and **delete the `--userns=keep-id...` and `unmask=/proc/sys`
  lines** from `runArgs`; they are Podman-only options and Docker refuses to
  start the container with them. Replace `podman` with `docker` in the
  commands in this README. Podman inside the container (see
  [Day-to-day](#day-to-day)) is only tested with Podman outside.

## Day-to-day

- **Configure and build** with the CMake Tools extension (status bar), or in
  the terminal:

  ```sh
  cmake -S . -B build -G Ninja -DCMAKE_EXPORT_COMPILE_COMMANDS=ON
  cmake --build build
  ```

  clangd reads `build/compile_commands.json`; that is how it finds your
  include paths. If it doesn't pick it up: `ln -s build/compile_commands.json .`
- **Debug** with gdb via the C/C++ extension (its IntelliSense is disabled so
  it doesn't fight clangd).
- **Claude Code**: the extension (`anthropic.claude-code`) is installed in the
  container automatically and runs there. `claude` also works in the
  terminal. On Linux the container uses your host's `~/.claude`, so you
  share login, settings and history with Claude Code on the host. On Windows
  they are kept in the `codev-claude` volume; log in once.
- **Containers inside the container**: `podman` and `podman compose` work
  inside, rootless, as `dev`. Use them to build and try images without
  leaving the container. Their images live in the `codev-containers` volume,
  which all project containers share; run nested containers from one project
  container at a time, or podman's bookkeeping of what is running gets
  confused.
- **Web servers and other ports**: ports 5000-5003 in the container are
  published on random ports on the host, so several project containers
  don't clash. `podman port codev-myproj` shows which host port belongs to
  which (`podman ps` shows the container names). Only the host itself can
  connect (`127.0.0.1`), not the rest of the network. Your server must
  listen on `0.0.0.0` inside the container, not `127.0.0.1`. In VS Code you
  can also skip this: it forwards ports itself and shows them in the
  **Ports** panel. A changed port list takes effect only for a new
  container (`codev down`, or **Rebuild Container**).
- **Changed the Containerfile?** Rebuild the image first
  (`podman build -t codev -f Containerfile .`), *then* run
  **Dev Containers: Rebuild Container**. VS Code's rebuild only recreates the
  container from the existing image; it does not rebuild the image.

## What survives a rebuild

The container is disposable. Anything you install by hand inside it is gone
on the next rebuild; put it in the Containerfile instead. Kept between
rebuilds and shared between projects:

| Volume | Holds |
| --- | --- |
| `codev-vscode-server` | VS Code's server and extensions in the container |
| `codev-claude` | Claude Code login, settings and history (Windows only; Linux uses the host's `~/.claude`) |
| `codev-cache` | `~/.cache` (tool caches) |
| `codev-containers` | Images and containers of the podman inside the container |
| `codev-nvim-data`, `codev-nvim-state` | nvim plugins and state (Linux only) |

Your source in `/work` is the host folder itself, so it is never lost. The
same goes for the other host folders that are mounted: `~/.claude` and
`~/.claude-private` (Linux),
`~/.config/nvim-containers` and `$CODEV_SSH_DIR`.

To start from scratch: `podman volume rm codev-claude` (and so on).

## Writing your own Containerfile

Install whatever your project needs, but keep these parts, which the
`devcontainer.json` files rely on:

1. **A non-root user `dev` with uid/gid 1000 and home `/home/dev`.** On
   Ubuntu the base image already has `ubuntu` (1000); the example renames it.
   Podman maps your own user onto uid 1000, so files you create in `/work`
   are owned by you on the host.
2. **The mount points, created as `dev`**, after `USER dev`:

   ```dockerfile
   USER dev
   RUN mkdir -p /home/dev/.vscode-server /home/dev/.cache /home/dev/.claude \
                /home/dev/.config/nvim /home/dev/.local/share/nvim \
                /home/dev/.local/state/nvim /home/dev/.local/share/containers \
       && mkdir -m 700 /home/dev/.ssh /tmp/runtime
   ```

   A named volume takes its ownership from the image the first time it is
   used. If a folder is missing, the volume ends up owned by root and
   VS Code or Claude can't write to it.
3. **`clangd`** at `/usr/bin/clangd` (the configs point there), and `gdb`
   for debugging.
4. **Claude Code**, if you want `claude` in the terminal (the VS Code
   extension brings its own copy):

   ```dockerfile
   RUN curl -fsSL https://claude.ai/install.sh | HOME=/opt/claude bash \
       && chmod -R a+rX /opt/claude
   ENV PATH="/opt/claude/.local/bin:${PATH}"
   ```

   Installed as root, so it can't update itself; rebuild the image to update.
5. **Podman inside**, if you want it: the `podman` and `podman-compose`
   packages, `containers.conf`, and subordinate ids for `dev` that fit inside
   the container (the usual `100000:65536` doesn't):

   ```dockerfile
   RUN apt-get update && apt-get install -y podman podman-compose libcap2-bin \
       && rm -rf /var/lib/apt/lists/* \
       && printf 'dev:1:999\ndev:1001:64535\n' | tee /etc/subuid > /etc/subgid \
       && chmod u-s /usr/bin/newuidmap /usr/bin/newgidmap \
       && setcap cap_setuid,cap_setfcap=ep /usr/bin/newuidmap \
       && setcap cap_setgid,cap_setfcap=ep /usr/bin/newgidmap
   COPY containers.conf /etc/containers/containers.conf
   ```

   The `setcap` lines matter: Ubuntu installs `newuidmap`/`newgidmap` setuid
   root, and that doesn't work inside a rootless container.

   Without it, remove the `/dev/fuse` and `/dev/net/tun` devices, the
   `unmask=/proc/sys` option and the `codev-containers` volume from the
   configs.
6. For GUI apps on Linux (for example Qt): `qt6-wayland` and the Mesa
   packages (`libgl1-mesa-dri`); the Linux config already passes the Wayland
   socket and GPU.

If your user or paths differ, change `containerUser`, `remoteUser` and the
mount targets in `devcontainer.json` to match.

## Security notes

The container is not a sandbox for everything. Things to keep in mind,
especially when letting Claude Code work on its own:

- **No sudo.** `dev` cannot become root inside the container; this is
  deliberate, so please don't add a sudoers entry. When you need root, take
  it from outside: `podman exec -u root -it <container> bash`. Better: add
  the package to the Containerfile.
- **What `dev` can reach**: everything in `/work` (including `.git`), the
  Claude login (on Linux: your host's whole `~/.claude`), the ssh keys in
  `$CODEV_SSH_DIR`, and the network. Claude can push with those keys, which
  is why the folder should hold only keys meant for the container.
- **Podman inside** runs as `dev`, with no more rights than `dev` already
  has. For it, the configs pass in `/dev/fuse` and `/dev/net/tun` and make
  `/proc/sys` writable (only the container's own network settings can
  actually be changed there; the kernel refuses the rest).
- **Published ports** (5000-5003) listen on the host's `127.0.0.1` only,
  so other machines on your network can't reach servers in the container.
- Read-only mounts (`$CODEV_SSH_DIR`, `~/.gitconfig` in compose) can't be
  changed from inside. `~/.config/nvim-containers` and `~/.claude` can.

## Troubleshooting

- **Container doesn't start**: check that the image exists
  (`podman images`) and that its name matches `"image"` in the config. On
  Windows, check you picked the *Windows* config: the Linux one mounts paths
  that don't exist there. With Docker, remove the `--userns` line.
- **VS Code says Docker is not installed**: **Docker Path** isn't set to
  `podman` (on Windows: set it in the *Remote [WSL]* settings tab too).
- **Shell scripts fail with `^M` or `bad interpreter`**: Git checked them out
  with Windows line endings. Copy `.gitattributes` into the project and
  re-checkout.
- **Permission denied in `~/.claude` or `~/.vscode-server`**: the volume was
  created before the folder existed in the image. Remove the volume and
  rebuild.
- **`~/.gitconfig` mount fails (Linux compose)**: the file must exist on the
  host. Create it or remove that line from `compose.yml`.
- **A mount fails with an empty or missing source**: `CODEV_SSH_DIR` isn't
  set where VS Code or compose was started, or `~/.claude` /
  `~/.config/nvim-containers` doesn't exist on the host. VS Code only sees
  variables that were set when it started; restart it after changing them.
- **`ssh` warns it can't add a host to `known_hosts`**: the ssh folder is
  read-only. Add the host to `known_hosts` on the host side.
