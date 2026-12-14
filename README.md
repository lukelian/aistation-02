# aistation-02

这台 Windows 工作站上的 Codex 和 dsh 使用同一份[全局规则模板](config/AGENTS.windows.md)。模板不放在仓库根目录的 `AGENTS.md`，避免在本项目中重复加载。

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
