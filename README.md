# 期末冲刺 · ExamReview

SwiftUI 原生离线复习 App，未签名 IPA，装进 LiveContainer 使用。

- 大学英语 120 题（《E时代大学英语读写教程1》Unit 1–6 词汇 + 语法弱项 + 翻译）
- 中外美术简史 60 题（中国马工程第二版 + 外国李春版结构，中外对照）
- 思想道德与法治 30 题（马工程 2023 年版，含 6 张简答卡）

一道一道答，答完立刻中文解析；错题自动收集可重刷；进度本地保存；不登录不联网。

设计：深色底 + 流动渐变光晕 + 粒子场 + 毛玻璃卡片，spring 弹性切换、答对答错反馈动画与震动、进度环、连对 streak。

编译：GitHub Actions macOS runner 直接 swiftc 编译打包未签名 IPA 并发 Release。
题库由 `gen_data.py` 生成 `Sources/Data.swift`。

构建触发：2026-12-22 重跑（上次 macOS 排队被取消）。
