# Life

**0.5**　SwiftUI　/　iPhone　/　中文与 English

给自己用的生活记录工具。和 Master 说一句话，回到门户把事情办完，在动态里遇到旧记录，最后去 Atlas 看看这段日子过得怎么样。

<p align="center">
  <img src="Views/Short.png" width="30%" alt="Master 对话里的记账预览">
  <img src="Views/Portal.png" width="30%" alt="门户里的七个分区">
  <img src="Views/Archive.png" width="30%" alt="Atlas 日历">
</p>

## 一次约见

上次借出去的相机，用得还顺手吗？见面前，Master 能把当时没聊完的事带回来。一起吃饭后说「晚饭 168，我和阿宁平分，我先付」，确认后就能在收支里看到自己花了多少、替朋友垫了多少。

<p align="center">
  <img src="Views/One.png" width="30%" alt="约见详情和上次留下的话题">
  <img src="Views/Split.png" width="30%" alt="确认两人平分一顿晚饭">
  <img src="Views/Dinner.png" width="30%" alt="账本里的个人消费和垫付">
</p>

## 这段时间，想把什么放在心上？

健康管理可以同时记运动和作息，只挑需要的项目提醒。遇到找房、求职这样的阶段，可以从收藏建一张表，按自己关心的字段比较。主线暂停后，记录留在原处。

<p align="center">
  <img src="Views/Plans.png" width="30%" alt="健康管理">
  <img src="Views/Edit.png" width="30%" alt="收藏视频的来源、时间点和想法">
  <img src="Views/Build.png" width="30%" alt="自建看房工具">
</p>

[更多截图](Gallery.md)　[门户与交互](Portal.md)　[Master 与设备端模型](Master.md)

截图来自 393 × 798 点的 macOS 原生窗口，使用虚构数据。iPhone 工程尚待真机验证。

## 运行

在 Mac 上从仓库根目录执行。准备脚本下载 Qwen3 1.7B Q8_0 和 llama.cpp b13494 的 iOS 框架，按 SHA-256 校验。依赖约 1.9 GB，首次运行需要联网。两份授权说明保存在 Vendor 目录。

```sh
sh Scripts/prepare.sh
open Life.xcodeproj
```

选择 Life 与目标 iPhone，设置开发团队后运行。最低目标 iOS 17。模拟器只用本地规则，真机可加载小模型。Mac 上运行逻辑回归测试无需模型。

```sh
sh Scripts/test.sh
```

## 数据边界

- 记录写到设备本地。没有后端、银行直连或自动读取微信。天气和主动获取链接预览会联网。
- 试用版带独立的样例目录。未提供单独加密的保险箱。咨询正文、自建表和私人信件不会进入推荐流。
- 约见、健康和收藏的主动问候在 Master 对话页生效，未接入后台推送。
- 截图、脚本、源码和工程随仓库保存。应用运行数据、签名、编译产物和模型权重不提交。
