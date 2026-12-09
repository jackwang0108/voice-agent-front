# Voice Agent speech input

This example runs server-side Silero VAD and bilingual streaming Zipformer on CPU. The sample page streams microphone audio to X-Talk, displays interim and final transcripts, and submits non-empty acoustic finals to the Voice Agent Harness using A01. Speech onset triggers X-Talk's playback interruption flow.

## Start the demo

On macOS or Linux, run this from the x-talk repository root:

```bash
./scripts/run_voice_agent_demo.sh
```

The first run requires network access and Bash, curl, and tar. The launcher installs uv if needed, creates the project's Python 3.12 `.venv`, installs backend dependencies, prepares Node.js and builds the page on demand, and downloads and verifies Silero and Zipformer weights. Models and tools are cached under `server_configs/`. The demo playback audio ships with x-talk, so the launcher can run from a standalone checkout.

Open `http://127.0.0.1:7635`, start a call, and grant microphone access. Press `Ctrl+C` to stop the server. To open the page on another device, configure a network listen address and HTTPS separately.

## Connect the Harness

Copy `configs/voice_agent_meeting.example.json` to `server_configs/voice-agent-local.json` and launch with `./scripts/run_voice_agent_demo.sh server_configs/voice-agent-local.json`. Set the copy’s `service_config.a01.url` to the Harness ingress URL to send the following JSON body over HTTP POST. The endpoint acknowledges receipt with HTTP 2xx. With the URL omitted, the demo prints the same payload to the server log. Confirm the deployment URL and transport with the Harness maintainer. [Request Form](https://my.feishu.cn/docx/YFSodnPNOo6yMaxE8TEcgUyhnAd)

```json
{
  "request_id": "29290f26-b63a-5414-a69c-13aa3fd5af34",
  "session_id": "server-assigned-session-id",
  "source_turn_id": "2",
  "text": "改成查上海的天气。"
}
```

The session and source turn determine the stable request ID. Deduplicate deliveries by request ID at the ingress. The sender reports unconfirmed delivery on timeout or non-2xx and does not automatically replay it. The sample disables session persistence. Interim recognition and typed text stay out of A01.

For a direct WebSocket call, obtain `access_token` from `POST /api/auth/login` and connect to `/ws?access_token=…`. Send `{"action":"attach_session","data":{}}` as the first message. After `session_attached`, send 16 kHz mono PCM16 little-endian binary frames of 512 samples (32 ms). Continue streaming silence after speech so VAD can close the turn. Listen for `update_asr`, `finish_asr`, and `stop_tts`.

## Demonstrate interruption

For plain transcription, say “帮我查一下上海明天的天气”. Start a new call to demonstrate interruption. Say “帮我查一下明天下午去上海的高铁票” and interrupt the bundled VoiceAgent playback with “先别订，改成后天”. Check for a playback stop and a new A01 turn under the same session. The meeting configuration uses `DummyAgent` and `DummyTTS` with the original VoiceAgent clip converted to 48 kHz mono PCM for browser playback. For speech input only, launch with `./scripts/run_voice_agent_demo.sh configs/voice_agent_input.example.json`. Task changes go through the Router and Harness.
