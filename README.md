# 饥荒服务器便捷部署脚本

这是一个用于快速部署饥荒（Don't Starve Together）专用服务器的自动化脚本。

## 功能特性

- ✅ 自动检查和安装系统依赖
- ✅ 自动下载和配置 steamcmd
- ✅ 智能路径选择（默认/相对/绝对路径）
- ✅ 完整的饥荒服务器安装流程
- ✅ 错误处理和用户友好的提示
- ✅ 支持命令行参数控制

## 使用方法

### 1. 完整安装流程（推荐）
```bash
./download_steamcmd.sh
```
这将执行完整的安装流程：检查系统 → 安装 steamcmd → 选择安装路径 → 安装饥荒服务器

### 2. 仅安装 steamcmd 环境
```bash
./download_steamcmd.sh --setup-only
```
仅安装 steamcmd 环境，不安装饥荒服务器

### 3. 仅安装饥荒服务器
```bash
./download_steamcmd.sh --install-dst
```
假设 steamcmd 已安装，直接安装饥荒服务器

### 4. 查看帮助
```bash
./download_steamcmd.sh --help
```

## 安装路径选择

脚本提供三种路径选择方式：

1. **默认路径**: `./dst_server`（推荐）
2. **自定义相对路径**: 相对于当前目录的路径
3. **绝对路径**: 完整的绝对路径

## 脚本流程详解

### 系统检查 (`check_system`)
- 检查并安装 `wget`（下载工具）
- 检查并安装 `tar` 和 `gzip`（压缩工具）
- 在 x86_64 系统上安装 32 位兼容库

### SteamCMD 安装 (`download_steamcmd`)
- 下载 Steam 命令行工具
- 解压并配置到 `./steamcmd` 目录
- 自动清理下载的压缩包

### 路径选择 (`get_install_path`)
- 提供用户友好的路径选择界面
- 支持默认、相对和绝对路径
- 自动转换为绝对路径以确保一致性

### 服务器安装 (`install_dst_server`)
- 执行 SteamCMD 命令安装饥荒服务器
- 使用匿名登录下载游戏文件
- 验证文件完整性
- 提供详细的安装状态反馈

## 安装后的文件结构

```
当前目录/
├── steamcmd/                    # SteamCMD 工具
│   ├── steamcmd.sh
│   └── ...
├── dst_server/                  # 饥荒服务器文件（默认路径）
│   ├── steamapps/
│   │   └── common/
│   │       └── Don't Starve Together Dedicated Server/
│   └── ...
└── download_steamcmd.sh         # 本脚本
```

## 常见问题

### Q: 下载速度很慢怎么办？
A: 可以考虑配置 Steam 国内镜像源，或使用代理。

### Q: 安装失败怎么办？
A: 检查网络连接、磁盘空间，或尝试重新运行脚本。

### Q: 如何更改安装路径？
A: 运行脚本时选择自定义路径选项，或直接编辑脚本中的 `DEFAULT_DST_DIR` 变量。

### Q: 脚本权限问题？
A: 确保脚本有执行权限：`chmod +x download_steamcmd.sh`

## 下一步操作

安装完成后，你需要：

1. **配置服务器设置**
   - 编辑 `dst_server/steamapps/common/Don't Starve Together Dedicated Server/` 下的配置文件

2. **设置世界文件**
   - 创建或导入世界存档

3. **启动服务器**
   - 运行服务器启动脚本

## 注意事项

- 确保有足够的磁盘空间（建议至少 2GB）
- 需要稳定的网络连接
- 建议在 Linux 环境下运行
- 脚本会自动处理大部分依赖问题

## 技术支持

如果遇到问题，请检查：
1. 系统日志
2. 网络连接状态
3. 磁盘空间
4. 文件权限 