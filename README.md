# Inkling 2 Mini on a 16 GB MacBook (TensorFold Metal EXL3 + DFlash2)

Prebuilt, portable Apple Silicon (`arm64`, macOS 13.0+, M1–M6) build of **TensorFold** from the [`grantoverton/TensorFold-pr` `inkling2-exl3`](https://github.com/grantoverton/TensorFold-pr/tree/inkling2-exl3) branch (upstream PR [`ashhart/TensorFold#5610`](https://github.com/ashhart/TensorFold/pull/5610)) paired with the **10.10 GB (9.41 GiB)** [`grant-ai/Inkling-2-Mini-EXL3`](https://huggingface.co/grant-ai/Inkling-2-Mini-EXL3) checkpoint.

- **Model:** Thinking Machines Lab's Inkling 2 Mini (26.4B MoE / 3.4B active, looped VLM), quantized to 2.49 bpw EXL3 experts + Block-FP8 dense/vision + bundled NVFP4 DFlash2 speculative drafter (~9.6 GiB RSS total).
- **Hardware:** Any Apple Silicon MacBook (M1–M6) with **16 GB+ unified memory** and **macOS 13.0+** (~12 GB free disk space required).
- **Zero Python / Zig / Homebrew build needed:** Single 25 MB native Mach-O binary (`tensorfold-native`, links only Apple system frameworks).

---

## Quick Install (One Command)

```bash
curl -fsSL https://raw.githubusercontent.com/jjakemaness/inkling2-mini-16gb-mac/main/install.sh | bash
```

This downloads and verifies `tensorfold-native`, installs it to `~/.local/bin/tensorfold-native`, clears Gatekeeper quarantine, creates two short wrapper commands (`~/.local/bin/inkling-serve` and `~/.local/bin/inkling-chat`), and downloads `grant-ai/Inkling-2-Mini-EXL3` (~10.10 GB) to `~/models/Inkling-2-Mini-EXL3`.

---

## Running on a 16 GB MacBook

### 1. Start the server (Terminal 1)

```bash
inkling-serve
```

*(This runs `tensorfold-native serve ~/models/Inkling-2-Mini-EXL3 --port 8080 --parallel 1` with zero `TF_*` env vars so the bundled NVFP4 DFlash2 drafter stays enabled on 16 GB. Pass extra flags directly, e.g. `inkling-serve --vision` for images. Do not set `TF_INK_GLOBAL_KV_FP8=1`—it was removed in the latest PR `#5610` build for strict exactness.)*

### 2. Chat or connect any OpenAI-compatible client (Terminal 2)

Terminal chat:
```bash
inkling-chat
```

Quick API smoke test:
```bash
curl -fsS http://127.0.0.1:8080/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"model":"Inkling-2-Mini-EXL3","messages":[{"role":"user","content":"Say hello in one sentence."}],"max_tokens":512,"temperature":0.7}'
```

OpenAI-compatible base URL: `http://127.0.0.1:8080/v1` (model ID: `Inkling-2-Mini-EXL3`).

### 3. Memory & Low-Context Tuning on a 16 GB Mac

> **Before starting:** Close heavy apps first (browsers with many tabs, unused Electron apps like Slack/Discord/extra IDE windows, Docker, VMs). TensorFold automatically shrinks prefill scratch to `prompt_rows=128` on 16 GB (**~9.9 GiB steady / ~10.5 GiB peak** with DFlash2 active), leaving ~5.5–6 GiB for macOS and lightweight apps.

**Important:** At macOS's default GPU wired limit (~10.67 GiB), Inkling 2 Mini only gets **~5,440 tokens of context** with DFlash2 enabled. Use any of these to get more headroom or handle longer chats:

- **Pin GPU wired memory to 12 GiB for ~32K–52K context (with DFlash2 still on):** Close heavy apps first, then run (resets on reboot):
  ```bash
  sudo sysctl iogpu.wired_limit_mb=12288
  ```
  Do **not** set this above `12288` on a 16 GB Mac (keep at least 4 GB for macOS + other apps). To reset immediately without rebooting:
  ```bash
  sudo sysctl iogpu.wired_limit_mb=0
  ```
- **Enable built-in automatic context compaction (prevents context-overflow errors on low context):**
  ```bash
  inkling-serve --compact-at auto
  ```
- **More context + extra RAM headroom without `sudo` (disables DFlash2 drafter, ~600 MiB lighter, ~25K+ context):**
  ```bash
  inkling-serve --drafter none --prompt-cache-gib 0
  ```
- **Save context tokens on quick chat:** Add `--no-thinking` so reasoning blocks don't consume the window.

> **Using Claude to set this up?** See [`CLAUDE.md`](CLAUDE.md) for agent-ready setup, heavy-app/memory-pinning guardrails, low-context workarounds, and `/memory` verification steps.

---

## Manual Setup Steps (for Claude / Agents)

1. Check architecture & disk space:
   ```bash
   uname -m && sw_vers && df -h ~
   ```
   Requires `arm64`, macOS 13.0+, and at least ~12 GB free disk space.
2. Download and verify the prebuilt binary from the [GitHub Release](https://github.com/jjakemaness/inkling2-mini-16gb-mac/releases/tag/v1.3.7-inkling2-exl3):
   ```bash
   mkdir -p ~/.local/bin ~/models
   curl -fsSLO https://github.com/jjakemaness/inkling2-mini-16gb-mac/releases/download/v1.3.7-inkling2-exl3/tensorfold-inkling2-exl3-macos-arm64.tar.gz
   curl -fsSLO https://github.com/jjakemaness/inkling2-mini-16gb-mac/releases/download/v1.3.7-inkling2-exl3/tensorfold-inkling2-exl3-macos-arm64.tar.gz.sha256
   shasum -a 256 -c tensorfold-inkling2-exl3-macos-arm64.tar.gz.sha256
   tar -xzf tensorfold-inkling2-exl3-macos-arm64.tar.gz
   cp tensorfold-inkling2-exl3-macos-arm64/bin/tensorfold-native ~/.local/bin/tensorfold-native
   chmod 755 ~/.local/bin/tensorfold-native
   xattr -dr com.apple.quarantine ~/.local/bin/tensorfold-native 2>/dev/null || true
   codesign --force --sign - ~/.local/bin/tensorfold-native
   ```
3. Create the two short helper scripts (`~/.local/bin/inkling-serve` and `~/.local/bin/inkling-chat`) so the user can launch without long copy-paste lines:
   ```bash
   cat > ~/.local/bin/inkling-serve <<'EOF'
   #!/usr/bin/env bash
   exec "${HOME}/.local/bin/tensorfold-native" serve "${HOME}/models/Inkling-2-Mini-EXL3" --port 8080 --parallel 1 "$@"
   EOF
   chmod 755 ~/.local/bin/inkling-serve

   cat > ~/.local/bin/inkling-chat <<'EOF'
   #!/usr/bin/env bash
   exec "${HOME}/.local/bin/tensorfold-native" chat --url http://127.0.0.1:8080 "$@"
   EOF
   chmod 755 ~/.local/bin/inkling-chat
   ```
   Make sure `~/.local/bin` is on `PATH` in `~/.zshrc`.
4. Download the model (~10.10 GB):
   ```bash
   uvx --from huggingface_hub hf download grant-ai/Inkling-2-Mini-EXL3 --local-dir ~/models/Inkling-2-Mini-EXL3
   ```
   *(If `hf` is already installed and working, `hf download grant-ai/Inkling-2-Mini-EXL3 --local-dir ~/models/Inkling-2-Mini-EXL3` also works.)*
5. Start the server (`inkling-serve`) and run the `curl` smoke test above to confirm `exact_mode: "exact"` and `"drafts": true`.

---

## Provenance & License

- **Engine source:** [`grantoverton/TensorFold-pr`](https://github.com/grantoverton/TensorFold-pr/tree/inkling2-exl3) commit `98a0913184410f0af25ee4742c10808e821371fd` (fork of [`ashhart/TensorFold`](https://github.com/ashhart/TensorFold) v1.3.7, PR `#5610`).
- **Build flags:** `zig build native -Doptimize=ReleaseFast -Dtarget=aarch64-macos.13.0 -Dcpu=apple_m1 -Doffline-metallib=false` (Zig 0.17.0). Note: Kimi/Nemotron-packed/Drama3 offline `.metallib` blobs are omitted; Inkling 2 Mini and all runtime-compiled Metal models are unaffected.
- **Model weights:** [`grant-ai/Inkling-2-Mini-EXL3`](https://huggingface.co/grant-ai/Inkling-2-Mini-EXL3) (Apache-2.0, derived from `thinkingmachines/Inkling-2-Mini` and `incoai/Inkling-2-Mini-DFlash2`).
- **License:** Apache-2.0 (see `LICENSE`, `NOTICE`, and `THIRD_PARTY_NOTICES.md`).
