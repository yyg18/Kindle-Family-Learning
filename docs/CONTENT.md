# 内容导入

随附示例不是某出版社教材的词表；请仅导入你有使用权的内容。

复制 `examples/demo-words.csv` 到私人目录，按 CSV 表头填入词条。id 必须是稳定的正整数且唯一；更新时保留已有词条的 ID，避免错词/进度串到其他词。grade 为 3–6，term 为 1/2；当前界面开放七个年级学期（六下未开放）。unit、unit_order 用于单元排序。word/meaning/example/example_zh 分别为英文、中文释义、中英文例句。ipa 可留空；book 写明来源或自编。

```sh
python3 tools/build_words.py /path/to/your-private.csv /path/to/family_words.lua
```

先备份现有词表及学习存档，再将生成文件复制至插件文件夹。脚本仅使用 Python 标准库，离线运行。不要把个人词表提交到公共仓库。

书库目录固定在 `/mnt/us/FamilyLearningBooks/`，三个子目录为中文正文、英文原文、阅读导读；UTF-8 TXT 文件命名为 `3年级起_书名.txt`（适读年级可替换成 4/5/6），英文版和导读可在文件名内注明版本/范围。只添加自己有权使用的书籍，节选不能标为全书。可自行寻找公版作品，例如 [Project Gutenberg](https://www.gutenberg.org/)；公版与译本许可因地域、版本而异，下载前核对。
