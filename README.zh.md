# Voice Agent Front

[English](README.md)

这个仓库负责团队 Voice Agent Demo 的语音输入和播放，基于 [X-Talk](https://github.com/xcc-zach/xtalk) 开发。服务端用 CPU 运行 Silero VAD 和中英双语流式 Zipformer ASR。网页上传麦克风音频、显示转写，用户开口时打断正在播放的回复。服务端可以把每轮 ASR 定稿通过 A01 交给 Harness。

## 一键启动

在装有 Bash、curl 和 tar 的 macOS 或 Linux 上运行：

```bash
git clone https://github.com/jackwang0108/voice-agent-front.git
cd voice-agent-front
./scripts/run_voice_agent_demo.sh
```

首次运行需要联网。脚本会安装缺失的 uv，创建 Python 3.12 虚拟环境，安装后端依赖，准备网页，并下载和校验模型权重。再次运行会复用本地资源。演示播报音频随仓库提供。

打开 [http://127.0.0.1:7635](http://127.0.0.1:7635)，开始通话并允许麦克风权限。结束后在终端按 `Ctrl+C` 停止服务。

## 演示步骤

1. **普通转写**。说「帮我查一下上海明天的天气」，停顿后看网页定稿。
2. **插话打断**。重新开始通话，说「帮我查一下明天下午去上海的高铁票」。听到示例播报后插话「先别订，改成后天」。上一段播放停止，插话单独定稿。
3. **A01 输出**。切回终端，查看第二次通话输出的两条 A01。两条共用 `session_id`，各有独立的 `source_turn_id` 和 `request_id`。

默认配置播放预录回复，并在终端打印 A01。这个 Demo 覆盖语音输入、播放打断和 A01 输出。真实 Router、任务执行及 A06 反馈需要合板联调。

## 接入 Harness

复制演示配置，在副本中填入 `service_config.a01.url`，再将该配置传给启动脚本：

```bash
mkdir -p server_configs
cp configs/voice_agent_meeting.example.json server_configs/voice-agent-local.json
# 在 server_configs/voice-agent-local.json 中填写 service_config.a01.url。
./scripts/run_voice_agent_demo.sh server_configs/voice-agent-local.json
```

每条非空的语音定稿会通过 HTTP POST 提交 `request_id`、`session_id`、`source_turn_id` 和 `text`。接收地址以联调确认的 Harness 入口为准。WebSocket 握手和 A01 行为见[联调说明](docs/tutorial/voice_agent_input.zh.md)。

框架用法和其他模型配置请查阅 [X-Talk 文档](https://xtalk.readthedocs.io/)。许可条款见 [LICENSE](LICENSE)。
