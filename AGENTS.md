# Agent runbook: set up CLIProxyAPI from this kit

You are helping a person run [CLIProxyAPI](https://github.com/router-for-me/CLIProxyAPI)
on their own machine so their coding agents (Claude Code, Codex, T3 Code, or
anything OpenAI/Anthropic-compatible) can share one or more logged-in
subscription accounts through a local endpoint. Work through the steps in order,
and run commands from the kit root. On Windows use the `.ps1` scripts; on macOS
and Linux use the `.sh` scripts.

## Rules

- **Never print, paste, or log secret values.** That covers `.secrets/*`,
  `config.yaml` key fields, and anything in `auth/`. Refer to them by file path.
  When a client config needs the client key, write it into that file yourself
  (read it from `.secrets/client-key.txt`); don't echo it.
- **Never commit or upload** `config.yaml`, `.secrets/`, `auth/`, `logs/`,
  `bin/`, `static/`, `data/`, or `build/`. They are git-ignored; keep it that way.
- Keep `server.host` as `127.0.0.1` and `management.allow-remote: false` unless
  the person explicitly wants remote access (see "Remote access" in README.md).
- **Back up every client config** (for example `~/.claude/settings.json` or
  `~/.codex/config.toml`) before you edit it, and merge keys into the file.
  Don't overwrite it.
- OAuth logins happen in the person's browser. Start the login command and let
  them finish it. Never ask them to paste tokens or cookies into chat.
- The scripts are idempotent. Re-running them keeps existing keys and
  `config.yaml` unless you ask for a regenerated config.

## 1. Ask, then choose a mode

Ask these questions (skip any the person already answered):

1. Is this their first CLIProxyAPI setup, or do they want the maintainer's
   customized setup?
2. Which accounts will they log in, and how many of each (Claude, Codex, and so on)?
3. Which clients should use the proxy (Claude Code, Codex CLI, T3 Code, other)?
4. Should they keep the defaults (port 8317, localhost only), or change something?

| Mode | What it installs | Needs | Pick it when |
|---|---|---|---|
| `stock` | Official CLIProxyAPI release binary (version pinned in `fork/UPSTREAM`, SHA-256 verified) and the official panel, which the proxy downloads itself | Nothing extra | First setup, or they want plain upstream |
| `custom` | Upstream source at the pinned tag plus `fork/server.patch` (adds the `soonest-reset` routing strategy, a background quota collector, quota history, and Codex limit and credit details) and the custom dark panel from `fork/panel.patch` (pooled quota charts and an account ledger). Both are built locally. | git, Go 1.26+, Bun | They want the maintainer's setup |

`fork/CHANGES.md` lists every change in the custom mode, and
`fork/BEHAVIOUR.md` lists the fixed values it uses and why they are not
settings. Both modes use the
same config template (`config/config.template.yaml`). The only differences are
`routing.strategy` (`round-robin` for stock, `soonest-reset` for custom) and
`management.disable-auto-update-panel` (true for custom, so the custom panel
isn't replaced).

## 2. Install

```powershell
.\scripts\setup.ps1 -Mode stock          # or -Mode custom; optional -Port 8318
```
```bash
scripts/setup.sh stock                    # or custom; optional PORT=8318
```

The setup script:

1. creates `.secrets/client-key.txt` (what agents send) and
   `.secrets/management-key.txt` (panel and usage API only);
2. writes `config.yaml` from the template;
3. installs `bin/cli-proxy-api[.exe]`, and in custom mode also
   `static/management.html`.

To change settings after setup, edit `config.yaml` (it hot-reloads) rather than
the template. To regenerate the config, use `-ForceConfig` or `FORCE_CONFIG=1`;
the old file is backed up first.

If a custom build fails because a patch no longer applies, stop and report it.
Don't hand-edit the patch.

## 3. Log in accounts

Run this once per account. The login opens a browser, and each account becomes
one file in `auth/`.

```powershell
.\scripts\login.ps1 claude      # repeat for each Claude account
.\scripts\login.ps1 codex       # or codex-device on a headless box
```

Other providers: `antigravity`, `kimi`, `kimi-ai`, `xai`, `copilot`, `devin`,
`meta`. Add `-no-browser` to get a URL to open by hand.

## 4. Run

- Foreground: `.\scripts\run.ps1` or `scripts/run.sh`.
- Windows background: `scripts\start-hidden.vbs`. To start it at logon, create
  a Task Scheduler task that runs `wscript.exe "<kit>\scripts\start-hidden.vbs"`
  and is set to restart on failure. Ask before creating the task.
- macOS/Linux background: offer a launchd agent or a systemd `--user` unit that
  runs `scripts/run.sh`, and ask first.

Verify the proxy with the client key, without printing the key:

```bash
curl -s -o /dev/null -w "%{http_code}\n" -H "Authorization: Bearer $(cat .secrets/client-key.txt)" http://127.0.0.1:8317/v1/models
```

A `200` means the proxy is up. Then open `http://127.0.0.1:8317/management.html`
and have the person sign in with the management key. They should see their
accounts there.

## 5. Point the clients at it

Follow `clients/README.md` for each client the person named. It has merge-ready
snippets for Claude Code and Codex, plus the T3 Code steps. Fill in the client
key from `.secrets/client-key.txt` and the port from `config.yaml`.

## Customizing

These are common changes, all made in `config.yaml`:

- `routing.strategy`: `round-robin`, `fill-first` (use one account until it is
  limited), `weighted-round-robin`, or `soonest-reset` (custom mode only: use
  the account whose limit resets next).
- `routing.session-affinity*`: keeps a conversation on one account so its
  prompt cache stays warm.
- `observability.logs.request-log`: keep this `false` unless debugging. When
  true, it stores prompts and responses on disk.
- Everything else: the `config.example.yaml` in the CLIProxyAPI release or
  repository documents every option.

Once you're done, summarize for the person what was installed and which client
configs changed (with their backups), and remind them that the proxy must be
running for their agents to work.
