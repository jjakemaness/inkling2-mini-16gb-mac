#!/usr/bin/env bash
set -euo pipefail

REPO="jjakemaness/inkling2-mini-16gb-mac"
TAG="v1.3.7-inkling2-exl3"
ARCHIVE="tensorfold-inkling2-exl3-macos-arm64.tar.gz"
SHA_FILE="${ARCHIVE}.sha256"
BASE_URL="https://github.com/${REPO}/releases/download/${TAG}"

INSTALL_DIR="${HOME}/.local/bin"
MODEL_DIR="${HOME}/models/Inkling-2-Mini-EXL3"
MODEL_REPO="grant-ai/Inkling-2-Mini-EXL3"

if [[ "$(uname -s)" != "Darwin" || "$(uname -m)" != "arm64" ]]; then
  echo "Error: This build requires an Apple Silicon Mac (macOS 13.0+, arm64)." >&2
  exit 1
fi

echo "==> Installing tensorfold-native (${TAG}) to ${INSTALL_DIR}"
mkdir -p "${INSTALL_DIR}" "${HOME}/models"

TMPDIR="$(mktemp -d)"
trap 'rm -rf "${TMPDIR}"' EXIT

curl -fsSL "${BASE_URL}/${ARCHIVE}" -o "${TMPDIR}/${ARCHIVE}"
curl -fsSL "${BASE_URL}/${SHA_FILE}" -o "${TMPDIR}/${SHA_FILE}"

(cd "${TMPDIR}" && shasum -a 256 -c "${SHA_FILE}")

tar -xzf "${TMPDIR}/${ARCHIVE}" -C "${TMPDIR}"
cp "${TMPDIR}/tensorfold-inkling2-exl3-macos-arm64/bin/tensorfold-native" "${INSTALL_DIR}/tensorfold-native"
chmod 755 "${INSTALL_DIR}/tensorfold-native"

# Clear macOS Gatekeeper quarantine and ad-hoc sign for Apple Silicon
xattr -dr com.apple.quarantine "${INSTALL_DIR}/tensorfold-native" 2>/dev/null || true
codesign --force --sign - "${INSTALL_DIR}/tensorfold-native" >/dev/null 2>&1 || true

# Install short wrapper scripts so commands never break on copy/paste line wraps
cat > "${INSTALL_DIR}/inkling-serve" <<'WRAPPER'
#!/usr/bin/env bash
exec "${HOME}/.local/bin/tensorfold-native" serve "${HOME}/models/Inkling-2-Mini-EXL3" --port 8080 --parallel 1 "$@"
WRAPPER
chmod 755 "${INSTALL_DIR}/inkling-serve"

cat > "${INSTALL_DIR}/inkling-chat" <<'WRAPPER'
#!/usr/bin/env bash
exec "${HOME}/.local/bin/tensorfold-native" chat --url http://127.0.0.1:8080 "$@"
WRAPPER
chmod 755 "${INSTALL_DIR}/inkling-chat"

# Ensure ~/.local/bin is in PATH for future zsh sessions
if [[ -f "${HOME}/.zshrc" ]]; then
  if ! grep -q '\.local/bin' "${HOME}/.zshrc"; then
    printf '\nexport PATH="$HOME/.local/bin:$PATH"\n' >> "${HOME}/.zshrc"
  fi
else
  printf 'export PATH="$HOME/.local/bin:$PATH"\n' > "${HOME}/.zshrc"
fi
export PATH="${INSTALL_DIR}:${PATH}"

echo "==> Verifying binary"
"${INSTALL_DIR}/tensorfold-native" --version

if [[ "${SKIP_MODEL_DOWNLOAD:-0}" == "1" ]]; then
  echo "==> Skipping model download (SKIP_MODEL_DOWNLOAD=1)"
  exit 0
fi

echo "==> Downloading ${MODEL_REPO} (~10.10 GB) into ${MODEL_DIR}"
if command -v hf >/dev/null 2>&1 && hf --version >/dev/null 2>&1; then
  hf download "${MODEL_REPO}" --local-dir "${MODEL_DIR}"
elif command -v uvx >/dev/null 2>&1; then
  uvx --from huggingface_hub hf download "${MODEL_REPO}" --local-dir "${MODEL_DIR}"
else
  echo "==> Installing uv to download model quickly from Hugging Face..."
  curl -LsSf https://astral.sh/uv/install.sh | sh
  export PATH="${HOME}/.local/bin:${PATH}"
  "${HOME}/.local/bin/uvx" --from huggingface_hub hf download "${MODEL_REPO}" --local-dir "${MODEL_DIR}"
fi

cat <<EOF

Done! Start Inkling 2 Mini on your 16 GB MacBook with:

  inkling-serve

Then chat in another terminal:

  inkling-chat

(Open a new terminal or run 'source ~/.zshrc' first if 'inkling-serve' isn't found yet.)

Optional (for up to ~52K context on 16 GB with DFlash2 still active, close heavy apps first):

  sudo sysctl iogpu.wired_limit_mb=12288

EOF
