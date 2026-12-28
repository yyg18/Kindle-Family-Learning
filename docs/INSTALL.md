# 安装及回滚

1. 先核对设备型号和固件，参考 [Kindle Modding Wiki](https://kindlemodding.org/) 和 [KOReader Releases](https://github.com/koreader/koreader/releases)，按照设备对应的公开社区指南独立安装 KOReader。改动设备系统有失败及保修风险；请先备份用户文件。不要把其他型号的安装包混用。
2. 退出 KOReader，连接 Kindle USB，确认出现可见用户盘（macOS 通常为 /Volumes/Kindle）。
3. 将仓库的整个 `familylearning.koplugin` 文件夹复制到 Kindle 用户盘的 `koreader/plugins/`。如果该文件夹已存在，先完整备份；不要直接覆盖自己已导入的词库。
4. 将示例目录 `examples/FamilyLearningBooks/` 放到 Kindle 用户盘根目录。已有同名目录时不要覆盖，自行合并有权使用的书。
5. 安全弹出 USB，打开 KOReader → 顶部工具菜单 → 家庭学习。插件不改系统启动器或原阅读器设置；“退出至原阅读器”可回到 KOReader。
6. 验证首页任务、背词、闯关、三类书架。阅读自有书籍时点击屏幕顶部唤出菜单，点击小房子返回学习首页；其他图书不受影响。

## 更新和卸载

每次更新前退出 KOReader，备份旧插件、`koreader/settings/familylearning-state.lua`、书库及原书签。只替换插件，保留已在使用的词表中的 ID。卸载时删除独立插件文件夹即可；不必删除书籍或学习记录，不会卸载 KOReader。请不要同时替换固件。

## 技术验证

在有 LuaJIT 的开发环境进入仓库，运行：

```sh
luajit tests/native-check.lua familylearning.koplugin
```

核心和 UI 回调检查使用模拟控件；真正的墨水屏操作需要设备验收。若在 Kindle 上从 KOReader 工作目录执行，复制检查脚本到用户盘根目录，运行：

```sh
cd /mnt/us/koreader
./luajit /mnt/us/native-check.lua /mnt/us/koreader/plugins/familylearning.koplugin --device
```

设备检查会读取真实书架，要求三类文件夹各至少一本书；不写学习存档。测试面向本仓库示例词表，导入自定义词表之后不要用示例数量断言判断内容完整性。原始个人版 V0.6 已做书库真机验收，公开示例版尚未做独立真机验收。
