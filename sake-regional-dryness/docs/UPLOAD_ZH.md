# 上传到 GitHub

这个目录已经整理为独立项目。建议仓库名称为 **sake-regional-dryness**。

仓库 Description 可以直接填写：

> Regional differences in sake dryness: reproducible R analysis of 1,419 Sakenowa brand profiles, with brewery-grouped validation.

建议 Topics：`r`、`sake`、`statistics`、`regression`、`cross-validation`、`reproducible-research`。

## 用网页上传

1. 解压收到的 ZIP，打开里面的 `sake-regional-dryness` 文件夹。
2. 在 GitHub 新建同名仓库。需要展示给教授或招聘方时可选择 Public。初始化时不要再生成 README、`.gitignore` 或许可证文件，以免与项目现有文件重复。
3. 在新仓库中点击 **uploading an existing file**；已有文件的仓库使用 **Add file → Upload files**。
4. 将项目文件夹**里面的文件和子文件夹**一起拖入上传区域，让 `README.md` 位于仓库最外层。不要直接上传 ZIP，也不要再套一层同名文件夹。
5. 在 macOS Finder 中按 `Command + Shift + .` 显示隐藏文件，将 `.gitignore` 和 `.gitattributes` 一并选中。浏览器上传不会执行 `.gitattributes` 的规则；本项目提供的输入文件已经保留可直接校验的字节。
6. 提交说明填写 `Add reproducible sake dryness analysis`，然后提交上传。
7. 打开仓库首页，确认 README 正常显示、图表可见、报告链接能打开。

网页上传操作以 [GitHub 官方说明](https://docs.github.com/en/repositories/working-with-files/managing-files/adding-a-file-to-a-repository) 为准。如果浏览器不方便上传子文件夹，也可以用 GitHub Desktop 将整个项目目录添加为本地仓库后发布。

## 项目内容

- 英文 `README.md` 是仓库首页，包含研究问题、主要发现、结果图和运行步骤。
- `Sakenowa_Regional_Dryness.pdf` 是公开展示版报告，去掉了课堂讨论参与部分，保留研究内容和 AI 声明。
- `main.tex` 是公开报告源码；已经交给老师的课程版保留在原来的文件中。
- R 代码、分析数据、原始风味 JSON 和 20 组交叉验证分组均已整理。
- `DATA_SOURCES.md` 提供数据来源和归属说明。当前没有为你的代码和报告选择开源许可证；如果以后希望明确允许他人修改、分发，可再选择合适的许可证。Sakenowa 数据按其自身条款使用。

## 本地运行

在 R 中先安装依赖：

```r
install.packages(c("jsonlite", "ggplot2"), repos = "https://cloud.r-project.org")
```

双击 `sake-regional-dryness.Rproj`，然后在 RStudio Console 中运行：

```r
source("00_RUN_REPORT.R", encoding = "UTF-8")
```

运行结束后看 `results/RUN_SUMMARY.txt` 和 `results/verification.csv`。PDF 编译另需 XeLaTeX，运行方法见英文 README。

## 上传后的检查

仓库首页应直接出现 README。报告链接和图像使用相对路径，因此不必提前修改成某个 GitHub 用户名。

如果需要把仓库作为报告的补充材料交给老师，可以将上传后的真实仓库链接放到作业评论中；项目没有预填或虚构仓库网址。
