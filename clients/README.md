# Pointing clients at the proxy

Every client sends the **client key** (`.secrets/client-key.txt`, listed under
`access.api-keys` in `config.yaml`). The **management key**
(`.secrets/management-key.txt`) is only for the panel and usage API; never put
it in an agent config.

Replace `8317` if you chose another port. If the client runs on another machine
or in a container, `127.0.0.1` means *that* machine; see "Remote access" in the
top-level README.

## Claude Code

Merge [`claude-code.settings.json`](claude-code.settings.json) into
`~/.claude/settings.json` (Windows: `%USERPROFILE%\.claude\settings.json`).
Claude Code then talks to the proxy, and the proxy picks a logged-in Claude
account. `promptCacheTtl: "1h"` asks for a one-hour prompt cache for the main
conversation; remove it to keep the client default.

## Codex CLI

Merge [`codex.config.toml`](codex.config.toml) into `~/.codex/config.toml`.
`requires_openai_auth = true` lets tools associate usage with your local
ChatGPT login; that login should match a Codex account in the proxy. Signing in
through "Continue with ChatGPT" bypasses this config.

## T3 Code

T3 Code runs the Claude Code and Codex CLIs, so configure those two as above on
the machine where T3 runs providers. Then:

- Use the regular **Claude** provider; the proxy chooses the account.
- For **Codex**, select **Use existing CLI**, and remove any separate
  "Codex (hub)" entry so there is a single Codex provider.
- Optional pooled usage: Settings > Providers > Usage providers, add
  `http://127.0.0.1:8317` and the **management** key.

Based on [Theo's CLIProxyAPI guide](https://gist.github.com/t3dotgg/59a521d2ee8d70aaf90e280c175072af).

## Anything OpenAI- or Anthropic-compatible

- OpenAI-style: base URL `http://127.0.0.1:8317/v1`, API key = client key.
- Anthropic-style: base URL `http://127.0.0.1:8317`, API key/auth token = client key.
- List what the proxy can serve: `curl -H "Authorization: Bearer $KEY" http://127.0.0.1:8317/v1/models`.
