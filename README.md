# aistation-02

这台 Windows 工作站上的 Codex 和 dsh 使用同一份[全局规则模板](config/AGENTS.windows.md)。模板不放在仓库根目录的 `AGENTS.md`，避免在本项目中重复加载。

## 工作站操作手册

- [从 02 连接 01 的无屏桌面](docs/01-远程桌面.md)涵盖日常连接、局域网与腾讯云切换、登录验收、换机恢复和黑屏排查。[启动脚本](bin/Connect-AIStation01.ps1)支持 `-Route Auto`、`-Route LAN`、`-Route Cloud`，可用 `-Check` 检查隧道，或用 `-Verify` 输入密码验证实际登录。
- 本机的 SSH 配置和 RDP 连接文件留在用户的 .ssh 目录，仓库只提供占位符示例。

## 恢复全局规则

1. 在 PowerShell 中核对 `$env:CODEX_HOME` 和 `$env:DSH_HOME`。未设置时，默认目录分别为 `$HOME\.codex` 和 `$HOME\.dsh`。
2. 先比较模板与两份现有 `AGENTS.md`，保留本机特有的约定。确认目标目录和链接指向，备份旧规则后，将合并好的模板分别复制为这两个目录中的 `AGENTS.md`。
3. 从仓库根目录运行以下命令。使用自定义目录时替换对应路径。

```powershell
Get-FileHash .\config\AGENTS.windows.md, "$HOME\.codex\AGENTS.md", "$HOME\.dsh\AGENTS.md"
```

三份 SHA-256 应一致。分别新开 Codex 和 dsh 会话，核对全局规则中的主机名和下载限制。若出现旧规则或重复内容，检查 Codex 的 `AGENTS.override.md` 和当前目录的项目指令。

## 跨机同步

先核对两端的 `git rev-parse HEAD` 和 `git status --short`。提交号一致时，仍要单独核对未提交的代码和文档。同步前预览路径，排除凭据、配置备份、日志和运行状态，完成后按文件校验。Linux 服务命令和端口归属留在 01 的项目文档中。

### 规则差异复核

2026-12-18 对照 01 的 Codex 通用规则与 dsh 专项规则目录。02 原有两份生效文件与本机模板一致，但压缩了交付前的文档检查、工具复用、换机恢复、证据要求和并发保护。现已在模板的「交付与文档」「证据与并发」补充。核对实际生效文件时也检查环境变量、项目指令和 override 文件。

01 的两套规则本身有差异。02 保留 Windows 路径、回收方式和用户指定的默认提交推送策略。01 的 Linux 服务、模型路由、专用 skill 和 dsh 日记约定不直接复制到 Windows 全局规则。后续跨机复核按行为逐项比较，三份本地哈希一致只能证明本机同步。
