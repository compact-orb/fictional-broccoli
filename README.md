# fictional-broccoli

Builds a PS4-patched Mesa Flatpak GL extension
(`org.freedesktop.Platform.GL.ps4`) for Freedesktop runtimes and publishes it
as a signed OSTree repository on GitHub Pages.

## Setup

### 1. Create a GPG signing subkey

Create a dedicated passphrase-less signing subkey (`[S]`) from your master key:

```bash
gpg --expert --edit-key <MASTER_KEY_ID>
# addkey -> (4) RSA (sign only) or (10) ECC (sign only) -> empty passphrase
# save
```

Export the public key into `keys/signing.asc` and commit it:

```bash
gpg --armor --export <MASTER_KEY_ID> > keys/signing.asc
```

Export only the signing subkey for GitHub Actions (keep the trailing `!`):

```bash
gpg --armor --export-secret-subkeys <SUBKEY_FPR>!
```

### 2. Configure GitHub

1. In repository **Settings -> Pages**, set **Source** to **GitHub Actions**.
2. In **Settings -> Secrets and variables -> Actions**, add:
   - `FLATPAK_GPG_PRIVATE_KEY`: armored output from `--export-secret-subkeys`
   - `FLATPAK_GPG_KEY_ID`: full fingerprint of the signing subkey
3. Run the **Build and Publish** workflow (or push to `main`).

## Usage on PS4 Linux

Add the remote once, install the extension, and pin it so
`flatpak uninstall --unused` does not remove it (drop `--user` if your Flatpak
apps are installed system-wide):

```bash
flatpak remote-add --if-not-exists --user ps4-gl \
  https://compact-orb.github.io/fictional-broccoli/ps4-gl.flatpakrepo
flatpak install --user ps4-gl org.freedesktop.Platform.GL.ps4//26.08
flatpak pin --user org.freedesktop.Platform.GL.ps4//26.08
```

Enable the driver for your whole session so both desktop launchers and terminal
runs pick it up (falls back to `default` for branches without a PS4 build):

```bash
mkdir --parents ~/.config/environment.d
printf 'FLATPAK_GL_DRIVERS=ps4:default:host\n' \
  > ~/.config/environment.d/flatpak.conf
```

Log out and back in, or test a single app immediately:

```bash
FLATPAK_GL_DRIVERS=ps4:default:host flatpak run <APP_ID>
```

Future updates pull automatically with `flatpak update`.

## Updating

- Edit `org.freedesktop.Platform.GL.ps4.yml` to change the runtime branch or
  update component tarballs and SHA-256 checksums.
- Update or add patches under `patches/libdrm/` and `patches/mesa/`.
- Pushing to `main` rebuilds and republishes the Flatpak repository.
