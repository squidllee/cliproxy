# cliproxy-kit

A ready-to-run [CLIProxyAPI](https://github.com/router-for-me/CLIProxyAPI)
setup. CLIProxyAPI runs a local endpoint that holds one or more logged-in
subscription accounts (Claude, Codex, and others). Your coding agents talk to it
as if it were the normal API. With several accounts, it routes requests across
them and fails over when one hits a limit. It does not merge accounts into one
subscription.

## Quick start: let your agent do it

```bash
git clone https://github.com/squidllee/cliproxy.git
cd cliproxy
```

Open your coding agent in that folder and say:

> Follow AGENTS.md to set up CLIProxyAPI for me.

The agent asks a few questions, installs everything, has you log in your
accounts in the browser, and wires up Claude Code, Codex, or T3 Code.

## Two modes

- **stock**: the official release binary (pinned and checksum-verified), with
  sensible defaults: localhost only, session affinity for prompt-cache reuse,
  retries and failover, and no request logging. Start here if this is your
  first CLIProxyAPI setup.
- **custom**: the maintainer's setup. It builds upstream from source with the
  patches in `fork/`: a `soonest-reset` routing strategy that spends the
  account whose limit resets next, a background quota collector with 90-day
  history, Codex limit and credit details, and a dark management panel with
  pooled quota charts. See [`fork/CHANGES.md`](fork/CHANGES.md). It needs git,
  Go 1.26+, and Bun.

## Doing it by hand

```powershell
.\scripts\setup.ps1 -Mode stock     # Windows   (or -Mode custom)
.\scripts\login.ps1 claude          # once per account; also codex, ...
.\scripts\run.ps1
```
```bash
scripts/setup.sh stock              # macOS / Linux   (or custom)
scripts/login.sh claude
scripts/run.sh
```

Then point your clients at `http://127.0.0.1:8317` with the key in
`.secrets/client-key.txt`. See [`clients/README.md`](clients/README.md).
The panel is at `http://127.0.0.1:8317/management.html`; sign in with the key in
`.secrets/management-key.txt`.

## What stays private

Setup generates fresh random keys on your machine. Your keys, `config.yaml`,
OAuth account files (`auth/`), logs, and binaries are all git-ignored and never
leave your machine. The repo contains only templates, scripts, and source
patches.

## Remote access

By default, only the machine running the proxy can reach it. To use it from
other devices, put it behind something that authenticates and encrypts, such as
`tailscale serve`. In `config.yaml`, add that proxy's address to
`server.trusted-proxies`. Set `management.allow-remote: true` only if you need
the panel remotely. Never expose port 8317 directly to the internet.

## Maintainer notes

After committing changes in the server or panel fork (or rebasing them onto a
new upstream tag), run `maintainer\publish.ps1` (add `-DryRun` to preview). It:

1. regenerates `fork/*.patch`, `fork/UPSTREAM`, and `fork/CHANGES.md` from the
   fork checkouts (`maintainer/export.ps1`);
2. lists settings in your live `config.yaml` that differ from the template, so
   you can copy over the ones that should be public;
3. runs `maintainer/scan-secrets.ps1`, which fails on keys, tokens, account
   emails, home-directory paths, or a personal email in commit history;
4. commits with your GitHub noreply identity and pushes.

CLIProxyAPI and the Management Center are MIT-licensed by their authors; the
patches here are modifications of that code.
