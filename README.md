# Voice Agent Front

[简体中文](README.zh.md)

Voice Agent Front is the speech input and playback side of the team's Voice Agent demo. It builds on [X-Talk](https://github.com/xcc-zach/xtalk) and runs server-side Silero VAD and streaming Chinese–English Zipformer ASR on CPU. The browser streams microphone audio, displays transcripts, and stops playback when the user speaks. The server can forward each final transcript to the Harness as an A01 request.

## Quick start

On macOS or Linux, with Bash, curl, and tar available:

```bash
git clone https://github.com/jackwang0108/voice-agent-front.git
cd voice-agent-front
./scripts/run_voice_agent_demo.sh
```

The first run needs network access. The script installs uv if needed, creates a Python 3.12 virtual environment, installs the backend dependencies, prepares the frontend, and downloads and checks the model weights. It reuses assets on later runs. The playback clip ships with this repository.

Open [http://127.0.0.1:7635](http://127.0.0.1:7635), start a call, and allow microphone access. Press `Ctrl+C` in the terminal to stop the server.

## Demo walkthrough

1. **Transcription.** Say “帮我查一下上海明天的天气” and pause. The page shows the final transcript.
2. **Interruption.** Start a new call and say “帮我查一下明天下午去上海的高铁票”. While the sample reply is playing, interrupt with “先别订，改成后天”. The current playback stops and the interruption becomes a new transcript.
3. **A01.** In the terminal, check the two A01 payloads from the second call. They share a `session_id` and carry distinct `source_turn_id` and `request_id` values.

The default demo plays a prerecorded reply and logs A01 payloads locally. The demo exercises input, interruption, and A01 delivery preparation. The Router, task execution, and A06 feedback are integration work.

## Connect the Harness

Copy the meeting configuration, set `service_config.a01.url` in the copy, and pass it to the launcher:

```bash
mkdir -p server_configs
cp configs/voice_agent_meeting.example.json server_configs/voice-agent-local.json
# Set service_config.a01.url in server_configs/voice-agent-local.json.
./scripts/run_voice_agent_demo.sh server_configs/voice-agent-local.json
```

The adapter POSTs `request_id`, `session_id`, `source_turn_id`, and `text` for each non-empty acoustic final. Point it at the Harness ingress agreed by the integration team. See the [integration guide](docs/tutorial/voice_agent_input.md) for the WebSocket handshake and A01 behavior.

For framework usage and other model configurations, see the [X-Talk documentation](https://xtalk.readthedocs.io/). See [LICENSE](LICENSE) for licensing.
