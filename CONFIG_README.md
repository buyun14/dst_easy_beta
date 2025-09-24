# 饥荒服务器配置指南

## 🎯 配置概述

这个配置脚本帮助你快速设置饥荒服务器的所有必要配置，包括：

- ✅ cluster_token.txt 配置
- ✅ 世界存档路径管理
- ✅ 多世界支持（主世界+洞穴）
- ✅ 配置文件自动生成

## 📋 快速开始

### 1. 完整配置流程
```bash
./config_dst.sh setup
```

### 2. 分步配置
```bash
# 配置 cluster_token
./config_dst.sh token

# 配置世界路径
./config_dst.sh world

# 生成配置文件
./config_dst.sh config

# 查看配置信息
./config_dst.sh info
```

## �� cluster_token.txt 获取指南

### 方法一：通过 Klei 官网获取（推荐）
1. 访问：https://accounts.klei.com/account/game/servers?game=DontStarveTogether
2. 登录你的 Klei 账号
3. 点击 'Add New Server'
4. 填写服务器信息
5. 下载生成的 cluster_token.txt 文件

### 方法二：通过游戏客户端生成
1. 启动饥荒联机版游戏
2. 按 ~ 键打开控制台
3. 输入命令：`TheNet:GenerateClusterToken()`
4. 在客户端设置目录找到 cluster_token.txt
5. 复制到服务器配置目录

### 方法三：手动创建（仅用于测试）
1. 创建一个空的 cluster_token.txt 文件
2. 填入你的 Klei 服务器令牌

## �� 世界存档路径管理

### 默认路径
饥荒服务器默认将世界存档保存在：
- Linux: `~/.klei/DoNotStarveTogether`
- Windows: `<Documents>/Klei`
- Mac: `~/Documents/Klei`

### 符号链接方案
脚本会自动创建符号链接：