# Instructions for Claude Setting Up This Repo on a 16 GB MacBook

Follow these instructions when helping a user install and tune Inkling 2 Mini on a 16 GB Apple Silicon MacBook.

## 1. Pre-flight checks
Run:
```bash
uname -m && sw_vers && sysctl -n hw.memsize && df -h ~
```
Confirm:
- Apple Silicon (`arm64`) and macOS 13.0+
- At least ~12 GB free disk space for `grant-ai/Inkling-2-Mini-EXL3` (10.10 GB) + binary (25 MB)

## 2. Install binary, wrapper scripts, and model
Run the one-command installer (or the manual steps in `README.md`):
```bash
curl -fsSL https://raw.githubusercontent.com/jjakemaness/inkling2-mini-16gb-mac/main/install.sh | bash
```
Verify all three binaries/wrappers exist and are executable in `~/.local/bin/`:
- `~/.local/bin/tensorfold-native` (quarantine cleared + ad-hoc signed)
- `~/.local/bin/inkling-serve` (defaults to `--port 8080 --parallel 1`)
- `~/.local/bin/inkling-chat` (connects to `http://127.0.0.1:8080`)

Ensure `~/.local/bin` is in `~/.zshrc` `PATH`.

## 3. Close Heavy Apps First
Before starting the server on a 16 GB MacBook, **always tell the user to close heavy background apps first**—especially browsers with lots of tabs (Chrome/Arc/Safari), Electron apps (Slack, Discord, VS Code/Cursor windows they aren't using), Docker, and VMs.

The model uses **~9.9 GiB steady / ~10.5 GiB peak** under TensorFold's automatic 16 GB profile (`prompt_rows=128`, `--parallel 1`), leaving ~5.5–6 GiB for macOS and lightweight apps. Keeping heavy apps closed avoids swap thrashing and unlocks more context.

## 4. Important Constraint: Context Window Is Low by Default (~5.4K Tokens)

**Heads up for Claude:** On a 16 GB MacBook at macOS's default GPU wired limit (~10.67 GiB), TensorFold auto-fits Inkling 2 Mini to only **~5,440 tokens of context** with the bundled DFlash2 drafter active. **You must proactively address this with the user and configure a setup that fits how they plan to use it**, rather than leaving them to hit context-length errors.

Work through these options with the user:

### Option 1 — Pin GPU wired memory to 12 GiB for much larger context (~32K–52K with DFlash2 still on)
Best if they want long conversations or coding sessions while keeping fast speculative decoding:
1. Have them close heavy apps first, and ask for confirmation before running `sudo`.
2. Raise macOS's GPU wired limit from ~10.67 GiB to 12 GiB (resets automatically on reboot):
   ```bash
   sudo sysctl iogpu.wired_limit_mb=12288
   ```
   **Never** set `iogpu.wired_limit_mb` above `12288` on a 16 GB Mac—macOS and other apps still need ~4 GB of headroom so the system stays responsive.
3. Then start `inkling-serve` (it will automatically detect the 12 GiB working set and expand the context window to ~32K–52K).
4. To revert immediately without rebooting:
   ```bash
   sudo sysctl iogpu.wired_limit_mb=0
   ```

### Option 2 — Enable built-in automatic context compaction (`--compact-at auto`)
Especially helpful at the default ~5.4K window (and still useful at 32K+): TensorFold can automatically summarize older turns into a running memory note instead of failing when the context fills up:
```bash
inkling-serve --compact-at auto
```
*(You can also persist that flag inside `~/.local/bin/inkling-serve` if the user wants it always on.)*

### Option 3 — Trade DFlash2 for bigger context without `sudo` (and slightly lower RAM)
If the user doesn't want to raise `iogpu.wired_limit_mb` or wants extra RAM headroom for other apps:
```bash
inkling-serve --drafter none --prompt-cache-gib 0
```
Dropping DFlash2 frees ~600 MiB of fixed RAM and expands context to ~25K+ under the default macOS limit (at slower decode speed).

### Option 4 — Workflow tips when staying on low context (~5.4K)
Help the user configure their client/workflow so they don't burn the window immediately:
- Keep system prompts short and avoid attaching large tool schemas or huge files to every turn.
- Pass `--no-thinking` (`inkling-serve --no-thinking`) for quick Q&A so reasoning tokens don't eat half of a 5.4K window.
- Start fresh chats for new topics, or enable `--compact-at auto`.

## 5. Critical Guardrails
- **Always keep `--parallel 1`** on 16 GB (already built into `inkling-serve`). Do not use `--parallel 8` unless intentionally dropping DFlash2.
- **Leave all `TF_*` env vars unset.** Do **not** set `TF_INK_GLOBAL_KV_FP8=1` (removed in the latest PR `#5610` build for exactness).
- Add `--vision` (`inkling-serve --vision`) only if the user wants image inputs.

## 6. Verify After Startup
1. Check memory usage and active context window via `/memory`:
   ```bash
   curl -fsS http://127.0.0.1:8080/memory
   ```
   Confirm `physical_footprint_bytes` stays around `10.5–11.3 GB` (well below 16 GB) and note the actual `context_window` reported.
2. Run a real completion smoke test:
   ```bash
   curl -fsS http://127.0.0.1:8080/v1/chat/completions \
     -H 'Content-Type: application/json' \
     -d '{"model":"Inkling-2-Mini-EXL3","messages":[{"role":"user","content":"Say hello in one sentence."}],"max_tokens":512,"temperature":0.7}'
   ```
   Confirm `finish_reason: "stop"`, `"exact_mode": "exact"`, and `"drafts": true` (unless `--drafter none` was chosen).
3. Show the user how to chat (`inkling-chat`), stop the server (`Ctrl+C`), and reset `iogpu.wired_limit_mb` back to `0` if it was changed.
