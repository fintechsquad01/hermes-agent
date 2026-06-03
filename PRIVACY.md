# Privacy Guide

Hermes Agent is **self-hosted**. It runs on hardware you control and stores its
data (config, logs, session history, skills, memory) on the local filesystem
under `~/.hermes/`. There is **no built-in analytics or telemetry** — Hermes
does not phone home.

That said, an agent is only as private as the services you point it at. This
document maps exactly what data leaves your machine, what triggers it, and how
to lock each path down for a privacy-sensitive deployment.

> TL;DR for a maximally private setup: use a **local model**, leave third-party
> integration keys **unset**, and turn on **secret + PII redaction**
> (`security.redact_secrets: true` and `privacy.redact_pii: true`).

---

## 1. What stays local

- **Configuration** — `~/.hermes/.env` and `~/.hermes/config.yaml`. Secrets in
  `.env` are git-ignored and never committed.
- **Logs** — `~/.hermes/logs/agent.log`, `errors.log`. All log handlers use a
  `RedactingFormatter` (`agent/redact.py`).
- **Session history & memory** — SQLite databases under `~/.hermes/`.
- **Skills** — created and refined on disk under `~/.hermes/skills/`.

None of the above is transmitted anywhere unless you configure an integration
that does so.

## 2. What leaves your machine (and what triggers it)

| Data path | Triggered by | How to disable |
|-----------|--------------|----------------|
| **LLM inference** (your prompts + tool output go to the model provider) | The model you select | Use a **local model** — point `*_BASE_URL` at a local Ollama / self-hosted OpenAI-compatible endpoint |
| **Web search / fetch** | `EXA_API_KEY`, `FIRECRAWL_API_KEY`, `PARALLEL_API_KEY`, `TAVILY_API_KEY` | Leave the keys unset; the tools degrade gracefully |
| **Cross-session user modeling** | `HONCHO_API_KEY` **and** `~/.honcho/config.json` with `enabled=true` | Off by default — leave it off |
| **Messaging gateways** (Telegram, Discord, Slack, WhatsApp, Signal) | Per-platform bot tokens in `.env` | Don't configure the gateway / leave tokens unset |
| **Voice transcription (STT)** | Defaults to **local** faster-whisper; cloud only if `GROQ_API_KEY` / `VOICE_TOOLS_OPENAI_KEY` set | Keep STT provider `local` |
| **Cloud execution backends** (Daytona, Modal, SSH, Singularity) | Backend selection in config | Use the **local** or **Docker** backend |
| **Experiment tracking** | `WANDB_API_KEY` (research/batch flows only) | Leave unset |

### The big one: model choice

Whatever model you select receives your conversation and the output of any
tools it runs. For data never to leave your network, run a **local model**:

```bash
# Point Hermes at a local Ollama server (OpenAI-compatible)
OLLAMA_BASE_URL=http://localhost:11434/v1
# ...or any self-hosted endpoint via the provider's *_BASE_URL override
```

Switch models any time with `hermes model` — no code changes.

## 3. Redaction: keep secrets and PII out of persisted data

Hermes can scrub sensitive strings from log files, verbose output, captured
tool/command output, and outbound messages. **Both passes are OFF by default**
and gate independently.

### Secret redaction

Masks API keys, tokens, passwords, private-key blocks, DB connection-string
passwords, JWTs, Authorization headers, and sensitive URL query params.

```yaml
# ~/.hermes/config.yaml
security:
  redact_secrets: true
```

…or `HERMES_REDACT_SECRETS=true` in `~/.hermes/.env`.

### PII redaction

Masks **emails** (local part), **US SSNs**, **Luhn-valid credit-card numbers**,
and **public IPv4 addresses** in the same sinks. In the gateway it additionally
hashes user/chat IDs and strips phone numbers from the LLM context prompt.
Loopback/unspecified IPs (`127.0.0.1`, `0.0.0.0`) and user-chosen
names/usernames are preserved.

```yaml
# ~/.hermes/config.yaml
privacy:
  redact_pii: true
```

…or `HERMES_REDACT_PII=true` in `~/.hermes/.env`.

> PII redaction is opt-in because emails and IPs in tool output are often
> needed verbatim. Enable it for privacy-sensitive deployments where logs may
> be shared or retained.

Implementation: `agent/redact.py`. Both flags are snapshotted at process start,
so a tool/LLM cannot toggle them mid-session by mutating the environment.

## 4. Recommended "private mode" checklist

- [ ] Select a **local model** (Ollama / self-hosted endpoint).
- [ ] Leave web-search, Honcho, and gateway keys **unset** in `.env`.
- [ ] Keep STT provider on **local**.
- [ ] Use the **local** or **Docker** execution backend (not cloud backends).
- [ ] Set `security.redact_secrets: true`.
- [ ] Set `privacy.redact_pii: true`.
- [ ] Host your code in a **private repo** (see
      [Private hosting](#5-private-hosting), below).

## 5. Private hosting

GitHub **forks of a public repo are always public** and cannot be made private.
To keep your own copy private while still pulling upstream updates, use the
helper script:

```bash
scripts/private-mirror.sh https://github.com/<you>/hermes-agent-private.git
```

It mirror-pushes the current repository into your new **private** repo and wires
up `upstream` so you can `git fetch upstream && git merge upstream/main` later.
Create the empty private repo on GitHub first (do not initialize it with a
README). See the script header for details.

---

For vulnerability reporting and the security model, see
[SECURITY.md](SECURITY.md).
