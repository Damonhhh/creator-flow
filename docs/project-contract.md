# 视频项目契约

每个视频项目至少保留：

```text
draft/
  visual-plan/material-beat-map.md
  web-assets/source-candidates.md
assets/
review/
publish/
account-profile.md
writing-style.md
knowledge-sources.md
source-content.md
project-state.json
```

`project-state.json` 是当前阶段的机器可读入口。工作流依次推进 `Topic`、`Script TTS`、`Material`、`Assembly`、`QA` 和 `Publish Wrap Up`；阶段产物、阻塞项与下一步必须落盘，不能只存在于一次对话中。

## 状态不是验收

- 模板从 `Topic / topic_ready` 开始，只说明项目具备选题输入。
- `source-candidates.md` 中的候选不等于已经授权或采用。
- 自动 QA PASS 只允许进入人工复核，不允许直接收尾。
- 自动报告与人工复核都要绑定当前成片的 SHA256。即使文件名没变，只要重剪后内容有变化，就要重新检查。
- `review\` 和 `publish\` 不预置成功记录。

## 怎样复核一版成片

1. 对当前成片运行 `scripts/run-video-draft-qa.ps1 -VideoDir <项目目录>`。在 `review/draft-qa-report.md` 核对成片路径、`Candidate SHA256` 和 `Issues`。旧报告没有哈希时，先重跑检查。
2. 复制 `review/human-visual-review-pending.md`，按版本命名为 `human-visual-review-vNN.md`，保留原哈希。逐项打开画面检查，写 `PASS` 和观察结果。只有字幕、证据、转场、静态卡片确实不适用时，才写 `N/A` 加理由。每张打开过的图片单独写一行，路径从项目目录算起。
3. 原速带声看完全片，记下至少一个具体时刻。发现问题就写 `FAIL`，交回对应阶段。没看完时保留 `PENDING` 和 `awaiting_human_review`。全部通过后才把顶部改为 `Status: PASS`。

以下是填写格式示例。请换成你实际打开的图片和听到的内容。

```text
- Evidence files opened: review/qa-frames-current/qa-frame-0_00.jpg
- Audio review: PASS 旁白清楚
- Continuous 1x playback with sound: PASS 00:18 切入录屏时旁白没有被演示原声盖住
```

运行 `scripts/test-video-human-visual-review.ps1 -VideoDir <项目目录> -VideoPath <成片路径>` 复查。脚本核对记录和文件，无法证明有人真的看完了视频。

### 仅对当前版本豁免连续审看

只有用户明确同意跳过这版成片的连续审看，才能把该行写成 `- Continuous 1x playback with sound: USER_WAIVED`。仍需检查关键帧、单独试听音频、通过自动 QA。把用户原话和适用范围保存在本地 `review/audiovisual-review-waiver.json`，不要提交到公开仓库。

| 字段 | 取值 |
| --- | --- |
| `schemaVersion` | `audiovisual-review-waiver-v1` |
| `scope` | `continuous-1x-audiovisual` |
| `authorized` | 布尔值 `true` |
| `videoRoot` | 当前项目的绝对路径 |
| `videoSha256` | 此版成片的 SHA256 |
| `userQuote` | 用户授权原话 |

`qa.audiovisualReview` 和收尾清单会保留 `USER_WAIVED`。换版后原授权失效。豁免审看不授予上传权限。

## 正式收尾门槛

正式 wrap-up 前至少需要：当前成片、自动 QA 报告、绑定当前成片的人工视觉复核、竖版封面、横版封面、发布文案复核记录和明确的输出路径。缺少任一项就保留阻塞状态，不伪造 PASS。

最小目录可以由 `scripts\new-video-project.ps1` 创建；完整执行规则见[六阶段执行图](../.agents/skills/zimeiti-video-workflow/references/pipeline.md)。
