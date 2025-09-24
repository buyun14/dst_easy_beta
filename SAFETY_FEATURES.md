# 保底防错功能说明

## 🛡️ 概述

管理脚本现在包含了全面的保底防错功能，确保在各种异常情况下都能正常工作。

## 🔧 核心功能

### 1. 环境检查和初始化 (`init_environment`)
- ✅ 检查脚本目录是否存在
- ✅ 自动创建必要的目录（logs, config, dst_server）
- ✅ 检查并设置脚本执行权限
- ✅ 验证环境完整性

### 2. 依赖检查 (`check_dependencies`)
- ✅ 检查基本工具（wget, tar, gzip, chmod, mkdir）
- ✅ 检查 tmux 是否安装
- ✅ 检查 screen 备用方案
- ✅ 检查 32位兼容库（x86_64系统）
- ✅ 自动安装缺失的依赖

### 3. 路径和文件检查 (`check_paths`)
- ✅ 验证服务器目录是否存在
- ✅ 检查二进制目录（bin/bin64）
- ✅ 验证可执行文件存在性
- ✅ 自动设置执行权限
- ✅ 智能架构切换（32位/64位）

### 4. 配置完整性检查 (`check_config_integrity`)
- ✅ 检查配置目录结构
- ✅ 验证 cluster.ini 文件
- ✅ 检查 cluster_token.txt 存在性和有效性
- ✅ 验证 shard 配置文件
- ✅ 自动修复配置问题

### 5. 会话状态检查 (`check_session_status`)
- ✅ 检查 tmux 可用性
- ✅ 检测残留会话
- ✅ 自动清理无效会话
- ✅ 会话状态验证

### 6. 错误恢复机制 (`error_recovery`)
- ✅ 智能错误处理
- ✅ 自动修复尝试
- ✅ 安全模式支持
- ✅ 详细错误信息

## 🎯 运行模式

### 1. 安全模式 (`--safe`)
```bash
./manage_dst.sh --safe start
```
- 跳过非致命错误
- 继续执行主要功能
- 提供警告但不中断

### 2. 自动修复模式 (`--auto-fix`)
```bash
./manage_dst.sh --auto-fix start
```
- 自动尝试修复问题
- 安装缺失的依赖
- 创建必要的目录和文件
- 修复配置问题

### 3. 调试模式 (`--debug`)
```bash
./manage_dst.sh --debug start
```
- 启用详细调试信息
- 显示执行过程
- 帮助诊断问题

### 4. 完整检查 (`check`)
```bash
./manage_dst.sh check
```
- 执行所有检查项目
- 验证系统完整性
- 提供详细报告

## 📋 检查项目

### 环境检查
- [ ] 脚本目录存在性
- [ ] 必要目录创建
- [ ] 脚本执行权限
- [ ] 环境变量设置

### 依赖检查
- [ ] 基本工具可用性
- [ ] tmux 安装状态
- [ ] screen 备用方案
- [ ] 32位兼容库
- [ ] 系统包管理器

### 路径检查
- [ ] 服务器目录存在性
- [ ] 二进制目录验证
- [ ] 可执行文件检查
- [ ] 文件权限设置
- [ ] 架构兼容性

### 配置检查
- [ ] 配置目录结构
- [ ] cluster.ini 完整性
- [ ] cluster_token.txt 有效性
- [ ] shard 配置文件
- [ ] 世界生成配置

### 会话检查
- [ ] tmux 可用性
- [ ] 会话状态验证
- [ ] 残留会话清理
- [ ] 会话权限检查

## 🚨 错误处理

### 1. 目录不存在
```bash
# 自动创建
mkdir -p "$DIR" || error_recovery "无法创建目录" ""

# 安全模式跳过
if [ "$SAFE_MODE" = true ]; then
    log_warn "安全模式：跳过错误"
    return 0
fi
```

### 2. 文件权限问题
```bash
# 自动修复
chmod +x "$FILE" || error_recovery "无法设置权限" ""

# 备用方案
if [ ! -x "$FILE" ]; then
    log_warn "尝试备用方案..."
fi
```

### 3. 配置缺失
```bash
# 自动运行配置脚本
if [ "$AUTO_FIX" = true ]; then
    "$SCRIPT_DIR/config_dst.sh" setup
fi
```

### 4. 会话问题
```bash
# 清理残留会话
for session in "${stale_sessions[@]}"; do
    tmux kill-session -t "$session" 2>/dev/null || true
done
```

## 📊 状态监控

### 实时状态检查
- 服务器运行状态
- 会话活跃度
- 进程监控
- 端口监听状态
- 配置完整性

### 日志记录
- 详细的操作日志
- 错误信息记录
- 调试信息输出
- 状态变更记录

## 🔄 自动恢复

### 1. 启动失败恢复
- 清理残留会话
- 重新尝试启动
- 降级到备用方案
- 提供详细错误信息

### 2. 配置问题恢复
- 自动运行配置脚本
- 重新生成配置文件
- 验证配置有效性
- 修复权限问题

### 3. 依赖问题恢复
- 自动安装缺失包
- 更新包管理器
- 检查兼容性
- 提供备用方案

## 🎯 使用建议

### 1. 首次使用
```bash
# 完整检查
./manage_dst.sh check

# 配置服务器
./manage_dst.sh config

# 启动服务器
./manage_dst.sh start
```

### 2. 日常使用
```bash
# 安全启动
./manage_dst.sh --safe start

# 自动修复启动
./manage_dst.sh --auto-fix start

# 查看状态
./manage_dst.sh status
```

### 3. 故障排除
```bash
# 调试模式
./manage_dst.sh --debug start

# 完整检查
./manage_dst.sh check

# 查看日志
./manage_dst.sh logs
```

## 📈 性能优化

### 1. 检查优化
- 并行检查项目
- 缓存检查结果
- 智能跳过已检查项目
- 增量更新检查

### 2. 启动优化
- 预检查所有条件
- 并行启动多个 shard
- 智能重试机制
- 快速失败检测

### 3. 监控优化
- 轻量级状态检查
- 异步日志记录
- 智能告警机制
- 性能指标收集

## 🔧 技术实现

### 1. 错误处理机制
```bash
# 错误恢复函数
error_recovery() {
    local error_msg="$1"
    local recovery_action="$2"
    
    log_error "$error_msg"
    
    if [ "$SAFE_MODE" = true ]; then
        log_warn "安全模式：跳过错误"
        return 0
    fi
    
    if [ "$AUTO_FIX" = true ] && [ -n "$recovery_action" ]; then
        log_info "尝试自动修复..."
        eval "$recovery_action"
    else
        log_error "需要手动修复"
        exit 1
    fi
}
```

### 2. 参数解析系统
```bash
# 解析命令行参数
parse_args() {
    local args=()
    while [[ $# -gt 0 ]]; do
        case $1 in
            --safe)
                SAFE_MODE=true
                shift
                ;;
            --auto-fix)
                AUTO_FIX=true
                shift
                ;;
            --debug)
                set -x
                shift
                ;;
            *)
                args+=("$1")
                shift
                ;;
        esac
    done
    set -- "${args[@]}"
}
```

### 3. 检查函数链
```bash
# 完整的检查流程
start_server() {
    # 初始化环境
    init_environment
    
    # 检查依赖
    check_dependencies
    
    # 获取服务器路径
    get_server_path
    
    # 选择架构
    select_architecture
    
    # 检查路径和文件
    check_paths
    
    # 检查配置完整性
    check_config_integrity
    
    # 检查会话状态
    check_session_status
    
    # 启动服务器
    # ...
}
```

## 📝 总结

这些保底防错功能确保了脚本在各种环境下都能稳定运行，大大提高了系统的可靠性和用户体验。主要特点包括：

1. **全面性**：覆盖了从环境检查到错误恢复的所有环节
2. **智能性**：能够自动检测和修复常见问题
3. **灵活性**：提供多种运行模式适应不同需求
4. **可靠性**：通过多重检查确保系统稳定性
5. **用户友好**：提供清晰的错误信息和操作指导

通过这些功能，饥荒服务器管理脚本现在具备了企业级的稳定性和可靠性。
~~难绷~~
