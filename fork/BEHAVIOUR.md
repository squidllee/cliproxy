# Behaviour that is deliberately not a setting

The fork keeps these values as constants in code. Each one is a fact about a provider, a safety
guard, or a guess that no one can tune better, so a config option would only add a way to get it
wrong. To change one, change the code and its test. `CHANGES.md` lists what the fork adds; this
file says why these numbers are fixed.

Upstream CLIProxyAPI's own settings (`routing`, `retry`, `cooldown`, `session-affinity`) stay
settings and are not listed here.

## Server

| Value | Where | Why it is not a setting |
| --- | --- | --- |
| The quota collector reads each Claude and Codex account every 10 minutes | `internal/quotawatch/watcher.go` (`Interval`) | Anthropic and ChatGPT throttle the usage endpoints. Reading faster earns 429s, not fresher numbers. |
| After a 429, a usage read waits 5, 10, 20, then at most 30 minutes, or longer if `Retry-After` asks (up to an hour) | `internal/quotawatch/watcher.go` | Backing off is what clears the throttle. A shorter wait keeps the account throttled. |
| A failed usage read is retried after 1 minute, then 2, 4, 8, up to the normal interval | `internal/quotawatch/watcher.go` (`retryDelay`) | Lets reads come back quickly after the PC wakes up, without pounding a provider that is down. |
| A usage read gives up after 20 seconds | `internal/quotawatch/watcher.go` | It is a short background probe. One stuck account must not hold up the others. |
| Usage reads are cached for 2 minutes; if the provider rate-limits a read, the last good one is used for up to 30 minutes | `internal/usagecache/usagecache.go` | The panel, T3 Code and the collector share one cache, so they don't take turns getting a 429 for the same account. |
| Quota history is kept for 90 days | `internal/quotawatch/history.go` | Matches what the panel keeps in browser storage. A longer history would only grow the file. |
| codex-resets.com is read at most every 10 minutes, retried after 1 minute, and its last answer stays usable for 24 hours | `internal/api/handlers/management/fork_codex_resets.go` | It is a free public service. One read serves every panel load. |
| A Claude Code request refused for 5 minutes or more gets a 503 with `x-should-retry: false` and `[cliproxy] [429]: {…} (reset after 4h59m)` | `sdk/api/handlers/claude/fork_claude_limit.go` | This is the exact text T3 Code reads to schedule a resume, and Claude Code stops retrying when it sees it. Under 5 minutes, the plain 429 is kept so the client retries by itself. Other clients always get the plain 429. |
| An account the whole-account quota cooldown skips is released early when two usage readings at least 4 minutes apart both show room in every window | `internal/quotawatch/release.go` | One reading can be a cached answer; two readings apart cannot. |
| A cooldown with less than 20 minutes left is not released early | `internal/quotawatch/release.go` (`releaseMinSkip`) | It ends soon anyway, and racing the provider's first retry gains nothing. |
| A window within 1% of full is not room | `internal/quotawatch/release.go` (`roomAbove`) | The provider still refuses at 99%. |
| An account is never released early while one of its models has its own quota limit (for example Fable's `7d_oi`) | `sdk/cliproxy/auth/fork_early_release.go` | The usage reading shows only the account's windows, and releasing the account would also clear that model's limit. |
| Unknown `claude-*` model names go to every Claude account | `internal/registry/fork_unknown_claude.go` | A new model should work the day it ships, before the catalog knows it. Anthropic refuses the request if the model does not exist. |

## Panel

| Value | Where | Why it is not a setting |
| --- | --- | --- |
| An account is flagged when 20% or more of its weekly limit is unused and the reset is less than 48 hours away | `src/features/quota/pool/unusedQuota.ts` | Unused allowance is lost at the reset. Two days is enough time to spend it, and 20% is enough to be worth the effort. Only weekly windows are checked, because a monthly plan two days from reset is a different situation. |
