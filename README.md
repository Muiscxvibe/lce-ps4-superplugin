# LCE PS4 superplugin

GoldHEN session plugin for Minecraft PlayStation 4 Edition 1.95 (CUSA00265)
that lets the game join the LCE Server without PSN.

## Join EU LCE

The official server now runs on EU Game Host at `185.36.205.4:7865`.
Update the [official PS4 plugin](https://github.com/Muiscxvibe/lce-ps4-superplugin/releases/latest)
and fully relaunch Minecraft 1.95. The plugin updates the default Join list and sign-in
address while keeping the existing console identity and any custom server configuration.
Look for **EU LCE**, **EU LCE Battle**, **EU LCE Tumble** and **EU LCE Glide** in
**Play Game → Join**. Sign in again with your existing LCE password the first time.

- `transport/`: session transport, account sign-in, join hooks and the signed
  anticheat client report (`client_report.c`).
- `plugin/`: debug-action forwarding hooks, crash logger and the build script.
- `official-builds.json`: the list of official plugin builds. **The LCE
  Server's anticheat uses the allowlist deployed from this file** to decide
  which official builds can sign in. Listed outdated builds get an update notice.
- Releases: each official build is a GitHub release with the `.prx` attached.

The anticheat HMAC key (`client_report_key.h`) is generated locally and is
not part of this repository.

## Publishing a build
`scripts/publish_plugin.sh <built super195.prx> <build id> <game text sha256>`
creates the release, uploads the PRX and adds the build to
`official-builds.json` (previous builds become "outdated").
