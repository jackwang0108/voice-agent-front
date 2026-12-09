#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

demo_dir="$PWD/server_configs"
tool_dir="$demo_dir/voice-agent-tools"
model_dir="$demo_dir/voice-agent-zipformer"
mkdir -p "$tool_dir" "$model_dir"

if command -v uv >/dev/null 2>&1; then
    uv_bin=$(command -v uv)
else
    uv_bin="$tool_dir/uv"
    if [[ ! -x "$uv_bin" ]]; then
        printf '%s\n' 'Installing uv for this checkout…'
        curl --fail --silent --show-error --location https://astral.sh/uv/install.sh |
            env UV_UNMANAGED_INSTALL="$tool_dir" sh
    fi
fi

if [[ ! -x .venv/bin/python ]]; then
    "$uv_bin" venv --python 3.12 .venv
fi
if [[ ! -e .git ]]; then
    export SETUPTOOLS_SCM_PRETEND_VERSION_FOR_XTALK=0.0.0
fi
"$uv_bin" pip install --python .venv/bin/python -e '.[example,silero-vad,zipformer-local]'

checksum() {
    .venv/bin/python -c 'import hashlib, sys
with open(sys.argv[1], "rb") as file:
    print(hashlib.file_digest(file, "sha256").hexdigest())' "$1"
}

download_checked() (
    url=$1
    dest=$2
    expected=$3
    if [[ -f "$dest" ]] && [[ "$(checksum "$dest")" == "$expected" ]]; then
        exit 0
    fi

    temp_file=$(mktemp "${dest}.XXXXXX")
    trap 'rm -f -- "$temp_file"' EXIT
    printf 'Downloading %s…\n' "${dest##*/}"
    curl --fail --silent --show-error --location --retry 3 --output "$temp_file" "$url"
    if [[ "$(checksum "$temp_file")" != "$expected" ]]; then
        printf 'Checksum mismatch for %s\n' "$dest" >&2
        exit 1
    fi
    mv -f -- "$temp_file" "$dest"
)

if [[ ! -f frontend/dist/index.js ]]; then
    if ! command -v node >/dev/null 2>&1 || ! command -v npm >/dev/null 2>&1 ||
        ! node -e 'process.exit(Number(process.versions.node.split(".")[0]) < 20)'; then
        node_version=v24.14.0
        case "$(uname -s)-$(uname -m)" in
            Darwin-arm64) platform=darwin-arm64 ;;
            Darwin-x86_64) platform=darwin-x64 ;;
            Linux-aarch64) platform=linux-arm64 ;;
            Linux-x86_64) platform=linux-x64 ;;
            *) printf '%s\n' 'Install Node.js 20+ and npm for this platform.' >&2; exit 1 ;;
        esac
        node_release="node-$node_version-$platform"
        node_root="$tool_dir/$node_release"
        if [[ ! -x "$node_root/bin/node" ]]; then
            node_url="https://nodejs.org/dist/$node_version"
            archive="$node_release.tar.gz"
            node_sha=$(curl --fail --silent --show-error --location "$node_url/SHASUMS256.txt" |
                awk -v file="$archive" '$2 == file {print $1}')
            download_checked "$node_url/$archive" "$tool_dir/$archive" "$node_sha"
            tar -xzf "$tool_dir/$archive" -C "$tool_dir"
        fi
        export PATH="$node_root/bin:$PATH"
    fi
    npm ci --prefix frontend
    npm run build --prefix frontend
fi

zipformer_url=https://huggingface.co/csukuangfj/sherpa-onnx-streaming-zipformer-bilingual-zh-en-2023-02-20/resolve/98590b7
while read -r file sha; do
    download_checked "$zipformer_url/$file" "$model_dir/$file" "$sha"
done <<'MODELS'
encoder-epoch-99-avg-1.int8.onnx 8fa764187a261844f859d7143ebaa563af5d10adfece4c18a8f414c88cba2a9b
decoder-epoch-99-avg-1.int8.onnx 1a70c593d71e53f023f5f55b0b4cfff5055abb786ee3992e5f63dc2e273cc4fa
joiner-epoch-99-avg-1.int8.onnx 1ed689c5ed19dbaa725d9d191bb4822b5f4855a39e1ffd28cbc1f340d25b2ee0
tokens.txt a8e0e4ec53810e433789b54a5c0134a7eaa2ffca595a6334d54c00da858841d3
MODELS
download_checked \
    https://raw.githubusercontent.com/snakers4/silero-vad/57053ec6ef95ab4704d380e3ff5b98c2f093586c/src/silero_vad/data/silero_vad.onnx \
    "$model_dir/silero_vad.onnx" f6f4407b41e05e277e7f5cfd9b9ae957b1dfe763c6076a934734c0b448e09b31
cp configs/voice_agent_zipformer.yaml "$model_dir/config.yaml"

printf '%s\n' 'Demo: http://127.0.0.1:7635'
exec .venv/bin/python examples/sample_app/configurable_server.py \
    --host 127.0.0.1 --port 7635 --config "${1:-configs/voice_agent_meeting.example.json}"
