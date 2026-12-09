# Voice Agent 语音输入联调

本示例在 X-Talk 服务端以 CPU 运行 Silero VAD 和中英双语流式 Zipformer。网页通过 WebSocket 持续上传麦克风音频，X-Talk 用 VAD 切分轮次，显示实时转写，将每个非空 ASR 定稿通过 A01 交给 Harness。发言开始会触发 X-Talk 的打断流程。

## 一键启动

在 macOS 或 Linux 上，从 x-talk 仓库根目录运行：

```bash
./scripts/run_voice_agent_demo.sh
```

首次运行需要联网，并使用系统自带的或已安装的 Bash、curl、tar。脚本会安装缺失的 uv，创建项目的 Python 3.12 `.venv`，安装后端依赖，按需准备 Node.js 和构建网页，并下载、校验 Silero 和 Zipformer 权重。模型和工具保存在本项目的 `server_configs/`。演示播报音频随仓库提供，启动不依赖同级 VoiceAgent 仓库。

看到启动成功后打开 `http://127.0.0.1:7635`，开始通话并允许使用麦克风。按 `Ctrl+C` 停止服务。若要在局域网中从其他设备打开网页，需要单独配置监听地址和 HTTPS。

## 接入 Harness

复制 `configs/voice_agent_meeting.example.json` 到 `server_configs/voice-agent-local.json`，用 `./scripts/run_voice_agent_demo.sh server_configs/voice-agent-local.json` 启动。把副本的 `service_config.a01.url` 设为伊天提供的 Harness A01 接入口。示例以 HTTP POST 传递四个字段，接收端以 HTTP 2xx 确认。A01 文档定义的是内部消息体，实际部署地址与传输方式需要与 Harness 对齐。接收端用 `request_id` 去重。发送超时或收到非 2xx 时，页面和日志报告交付未确认。示例不自动重放，以免执行重复的任务操作。[Request Form](https://my.feishu.cn/docx/YFSodnPNOo6yMaxE8TEcgUyhnAd)

```json
{
  "request_id": "29290f26-b63a-5414-a69c-13aa3fd5af34",
  "session_id": "server-assigned-session-id",
  "source_turn_id": "2",
  "text": "这周五下午出发。"
}
```

`source_turn_id` 取当前 X-Talk 会话的轮次编号。同一会话和轮次生成同一个 `request_id`。默认示例关闭会话持久化。程序只读取声学 ASR 定稿，浏览器上的中间转写与键盘文本均不发 A01。

直接调用 WebSocket 时，先 `POST /api/auth/login` 取 `access_token`，再连接 `/ws?access_token=…`。第一条消息发送 `{"action":"attach_session","data":{}}`，收到 `session_attached` 后开始发送 16 kHz 单声道 PCM16 LE 二进制流，按 512 采样点（32 ms）一帧实时发送，句末持续发送静音直到 VAD 收尾。客户端可监听 `update_asr`、`finish_asr` 和 `stop_tts`。

## 推进会演示

1. 说「帮我查一下上海明天的天气」，停顿约一秒，查看网页定稿和第一条 A01。
2. 结束通话后重新开始，说「帮我查一下明天下午去上海的高铁票」，听到旧 VoiceAgent Demo 的模拟播报后插话「先别订，改成后天」，确认当前播放收到停止信号、第二句独立定稿，两条 A01 的会话 ID 相同且轮次 ID 不同。
3. 会议演示使用 `DummyAgent` 和 `DummyTTS` 播放旧 VoiceAgent Demo 的原始录音，已转换为网页播放所需的 48 kHz 单声道 PCM。纯语音输入可用 `./scripts/run_voice_agent_demo.sh configs/voice_agent_input.example.json` 启动。任务修改要由 Router 和 Harness 处理，打断播放本身不会取消后台任务。
