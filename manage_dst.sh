#!/bin/bash
set -euo pipefail

# 配置变量
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_DST_DIR="$SCRIPT_DIR/dst_server"
STEAMCMD_DIR="$SCRIPT_DIR/steamcmd"
CONFIG_DIR="$SCRIPT_DIR/config"
CLUSTER_NAME="Cluster_1"
SESSION_NAME="dst_server"
LOG_DIR="$SCRIPT_DIR/logs"
PID_FILE="$SCRIPT_DIR/dst_server.pid"
MANAGE_STATE_FILE="$SCRIPT_DIR/manage_state.json"

# 保底防错变量
SAFE_MODE=false
AUTO_FIX=false

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 日志函数
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_debug() {
    echo -e "${BLUE}[DEBUG]${NC} $1"
}

# 环境检查和初始化
init_environment() {
    log_info "初始化环境..."
    
    # 检查脚本目录
    if [ ! -d "$SCRIPT_DIR" ]; then
        log_error "脚本目录不存在: $SCRIPT_DIR"
        exit 1
    fi
    
    # 创建必要的目录
    local dirs=("$LOG_DIR" "$CONFIG_DIR" "$DEFAULT_DST_DIR")
    for dir in "${dirs[@]}"; do
        if [ ! -d "$dir" ]; then
            log_warn "创建目录: $dir"
            mkdir -p "$dir" || {
                log_error "无法创建目录: $dir"
                exit 1
            }
        fi
    done
    
    # 检查脚本权限
    if [ ! -x "$0" ]; then
        log_warn "设置脚本执行权限..."
        chmod +x "$0" || {
            log_error "无法设置脚本执行权限"
            exit 1
        }
    fi
    
    log_info "✅ 环境初始化完成"
}

# 检查目录和文件
check_paths() {
    log_info "检查路径和文件..."
    
    # 检查服务器目录
    if [ ! -d "$SERVER_PATH" ]; then
        log_error "服务器路径不存在: $SERVER_PATH"
        if [ "$AUTO_FIX" = true ]; then
            log_warn "尝试创建服务器目录..."
            mkdir -p "$SERVER_PATH" || {
                log_error "无法创建服务器目录"
                exit 1
            }
        else
            exit 1
        fi
    fi
    
    # 检查二进制目录
    if [ ! -d "$SERVER_PATH/$BIN_DIR" ]; then
        log_error "二进制目录不存在: $SERVER_PATH/$BIN_DIR"
        if [ "$AUTO_FIX" = true ]; then
            log_warn "尝试使用备用目录..."
            if [ "$BIN_DIR" = "bin64" ] && [ -d "$SERVER_PATH/bin" ]; then
                BIN_DIR="bin"
                BIN_FILE="dontstarve_dedicated_server_nullrenderer"
                log_info "切换到 32位 架构"
            elif [ "$BIN_DIR" = "bin" ] && [ -d "$SERVER_PATH/bin64" ]; then
                BIN_DIR="bin64"
                BIN_FILE="dontstarve_dedicated_server_nullrenderer_x64"
                log_info "切换到 64位 架构"
            else
                log_error "未找到可用的二进制目录"
                exit 1
            fi
        else
            exit 1
        fi
    fi
    
    # 检查可执行文件
    if [ ! -f "$SERVER_PATH/$BIN_DIR/$BIN_FILE" ]; then
        log_error "可执行文件不存在: $SERVER_PATH/$BIN_DIR/$BIN_FILE"
        if [ "$AUTO_FIX" = true ]; then
            log_warn "尝试设置执行权限..."
            chmod +x "$SERVER_PATH/$BIN_DIR/$BIN_FILE" 2>/dev/null || {
                log_error "无法设置执行权限"
                exit 1
            }
        else
            exit 1
        fi
    fi
    
    log_info "✅ 路径检查完成"
}

# 检查配置完整性
check_config_integrity() {
    log_info "检查配置完整性..."
    
    local config_ok=true
    
    # 检查配置目录
    if [ ! -d "$CONFIG_DIR/$CLUSTER_NAME" ]; then
        log_error "配置目录不存在: $CONFIG_DIR/$CLUSTER_NAME"
        config_ok=false
    fi
    
    # 检查 cluster.ini
    if [ ! -f "$CONFIG_DIR/$CLUSTER_NAME/cluster.ini" ]; then
        log_error "cluster.ini 不存在"
        config_ok=false
    fi
    
    # 检查 cluster_token.txt
    if [ ! -f "$CONFIG_DIR/$CLUSTER_NAME/cluster_token.txt" ]; then
        log_error "cluster_token.txt 不存在"
        config_ok=false
    elif [ ! -s "$CONFIG_DIR/$CLUSTER_NAME/cluster_token.txt" ]; then
        log_error "cluster_token.txt 为空"
        config_ok=false
    fi
    
    # 检查 shard 配置
    for shard in "Master" "Caves"; do
        if [ ! -d "$CONFIG_DIR/$CLUSTER_NAME/$shard" ]; then
            log_error "$shard 配置目录不存在"
            config_ok=false
        fi
        
        if [ ! -f "$CONFIG_DIR/$CLUSTER_NAME/$shard/server.ini" ]; then
            log_error "$shard server.ini 不存在"
            config_ok=false
        fi
    done
    
    if [ "$config_ok" = false ]; then
        if [ "$AUTO_FIX" = true ]; then
            log_warn "尝试自动修复配置..."
            if [ -f "$SCRIPT_DIR/config_dst.sh" ]; then
                "$SCRIPT_DIR/config_dst.sh" setup
            else
                log_error "配置脚本不存在，无法自动修复"
                exit 1
            fi
        else
            log_error "配置不完整，请运行配置脚本"
            log_info "运行: ./config_dst.sh setup"
            exit 1
        fi
    fi
    
    log_info "✅ 配置完整性检查通过"
}

# 检查会话状态
check_session_status() {
    log_info "检查会话状态..."
    
    # 检查 tmux 是否可用
    if ! command -v tmux &> /dev/null; then
        log_error "tmux 未安装"
        if [ "$AUTO_FIX" = true ]; then
            log_warn "尝试安装 tmux..."
            sudo apt update && sudo apt install -y tmux || {
                log_error "无法安装 tmux"
                exit 1
            }
        else
            exit 1
        fi
    fi
    
    # 检查是否有残留会话
    local stale_sessions=()
    for session in $(tmux list-sessions -F "#{session_name}" 2>/dev/null | grep "^$SESSION_NAME" || true); do
        if ! tmux has-session -t "$session" 2>/dev/null; then
            stale_sessions+=("$session")
        fi
    done
    
    if [ ${#stale_sessions[@]} -gt 0 ]; then
        log_warn "发现残留会话: ${stale_sessions[*]}"
        if [ "$AUTO_FIX" = true ]; then
            log_info "清理残留会话..."
            for session in "${stale_sessions[@]}"; do
                tmux kill-session -t "$session" 2>/dev/null || true
            done
        fi
    fi
    
    log_info "✅ 会话状态检查完成"
}

# 错误恢复机制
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

# 检查依赖
check_dependencies() {
    log_info "检查系统依赖..."
    
    local deps_ok=true
    
    # 检查基本工具
    local basic_tools=("wget" "tar" "gzip" "chmod" "mkdir")
    for tool in "${basic_tools[@]}"; do
        if ! command -v "$tool" &> /dev/null; then
            log_error "缺少基本工具: $tool"
            deps_ok=false
        fi
    done
    
    # 检查 tmux
    if ! command -v tmux &> /dev/null; then
        log_warn "tmux 未安装"
        if [ "$AUTO_FIX" = true ]; then
            log_info "正在安装 tmux..."
            sudo apt update && sudo apt install -y tmux || {
                log_error "无法安装 tmux"
                deps_ok=false
            }
        else
            deps_ok=false
        fi
    fi
    
    # 检查 screen（备用方案）
    if ! command -v screen &> /dev/null; then
        log_warn "screen 未安装"
        if [ "$AUTO_FIX" = true ]; then
            log_info "正在安装 screen..."
            sudo apt install -y screen || {
                log_error "无法安装 screen"
                # screen 不是必需的，所以不设置 deps_ok=false
            }
        fi
    fi
    
    # 检查 32位兼容库（仅x86_64需要）
    if [[ "$(uname -m)" == "x86_64" ]]; then
        if ! dpkg -l | grep -q "lib32gcc-s1"; then
            log_warn "32位兼容库未安装"
            if [ "$AUTO_FIX" = true ]; then
                log_info "正在安装32位兼容库..."
                sudo apt install -y lib32gcc-s1 || {
                    log_error "无法安装32位兼容库"
                    # 不是必需的，所以不设置 deps_ok=false
                }
            fi
        fi
    fi
    
    # 创建必要的目录
    local dirs=("$LOG_DIR" "$CONFIG_DIR")
    for dir in "${dirs[@]}"; do
        if [ ! -d "$dir" ]; then
            log_warn "创建目录: $dir"
            mkdir -p "$dir" || {
                log_error "无法创建目录: $dir"
                deps_ok=false
            }
        fi
    done
    
    if [ "$deps_ok" = false ]; then
        if [ "$SAFE_MODE" = true ]; then
            log_warn "安全模式：继续执行"
        else
            log_error "依赖检查失败"
            exit 1
        fi
    fi
    
    log_info "✅ 依赖检查完成"
}

# 获取服务器路径
get_server_path() {
    if [ -n "${DST_SERVER_PATH:-}" ]; then
        SERVER_PATH="$DST_SERVER_PATH"
        log_info "使用环境变量路径: $SERVER_PATH"
        save_manage_state "server_path_source" "environment_variable"
    else
        echo ""
        echo "📁 请选择饥荒服务器路径："
        echo "1. 使用默认路径: $DEFAULT_DST_DIR"
        echo "2. 自定义路径"
        echo ""
        
        read -p "请选择 (1/2): " choice
        
        # 保存用户选择
        save_manage_state "server_path_choice" "$choice"
        
        case $choice in
            1)
                SERVER_PATH="$DEFAULT_DST_DIR"
                save_manage_state "server_path_type" "default"
                ;;
            2)
                read -p "请输入服务器路径: " custom_path
                if [ -z "$custom_path" ]; then
                    log_warn "路径为空，使用默认路径"
                    SERVER_PATH="$DEFAULT_DST_DIR"
                    save_manage_state "server_path_type" "default_fallback"
                else
                    SERVER_PATH="$(realpath "$custom_path" 2>/dev/null || echo "$custom_path")"
                    save_manage_state "server_path_type" "custom"
                    save_manage_state "custom_server_path" "$custom_path"
                fi
                ;;
            *)
                log_warn "无效选择，使用默认路径"
                SERVER_PATH="$DEFAULT_DST_DIR"
                save_manage_state "server_path_type" "default_fallback"
                ;;
        esac
    fi
    
    save_manage_state "server_path" "$SERVER_PATH"
    
    # 验证路径
    if [ ! -d "$SERVER_PATH" ]; then
        log_error "服务器路径不存在: $SERVER_PATH"
        if [ "$AUTO_FIX" = true ]; then
            log_warn "尝试创建服务器目录..."
            mkdir -p "$SERVER_PATH" || {
                log_error "无法创建服务器目录"
                exit 1
            }
        else
            exit 1
        fi
    fi
    
    # 检查是否有 bin 或 bin64 目录
    if [ ! -d "$SERVER_PATH/bin" ] && [ ! -d "$SERVER_PATH/bin64" ]; then
        log_error "未找到饥荒服务器文件，请先运行安装脚本"
        if [ "$AUTO_FIX" = true ]; then
            log_warn "尝试运行安装脚本..."
            if [ -f "$SCRIPT_DIR/download_steamcmd.sh" ]; then
                "$SCRIPT_DIR/download_steamcmd.sh" --install-dst
            else
                log_error "安装脚本不存在"
                exit 1
            fi
        else
            exit 1
        fi
    fi
    
    log_info "服务器路径: $SERVER_PATH"
}

# 选择架构
select_architecture() {
    echo ""
    echo "🖥️  请选择服务器架构："
    echo "1. 64位 (推荐)"
    echo "2. 32位"
    echo ""
    
    read -p "请选择 (1/2): " choice
    
    # 保存用户选择
    save_manage_state "architecture_choice" "$choice"
    
    case $choice in
        1)
            BIN_DIR="bin64"
            BIN_FILE="dontstarve_dedicated_server_nullrenderer_x64"
            save_manage_state "architecture_type" "64bit"
            ;;
        2)
            BIN_DIR="bin"
            BIN_FILE="dontstarve_dedicated_server_nullrenderer"
            save_manage_state "architecture_type" "32bit"
            ;;
        *)
            log_warn "无效选择，使用64位"
            BIN_DIR="bin64"
            BIN_FILE="dontstarve_dedicated_server_nullrenderer_x64"
            save_manage_state "architecture_type" "64bit_fallback"
            ;;
    esac
    
    save_manage_state "bin_dir" "$BIN_DIR"
    save_manage_state "bin_file" "$BIN_FILE"
    
    # 验证架构目录
    if [ ! -d "$SERVER_PATH/$BIN_DIR" ]; then
        log_error "未找到 $BIN_DIR 目录，尝试使用 bin 目录"
        BIN_DIR="bin"
        BIN_FILE="dontstarve_dedicated_server_nullrenderer"
        save_manage_state "bin_dir_fallback" "$BIN_DIR"
        save_manage_state "bin_file_fallback" "$BIN_FILE"
        if [ ! -d "$SERVER_PATH/$BIN_DIR" ]; then
            log_error "未找到可用的二进制目录"
            exit 1
        fi
    fi
    
    log_info "使用架构: $BIN_DIR"
    log_info "启动文件: $BIN_FILE"
}

# 检查配置
check_config() {
    log_info "检查服务器配置..."
    
    # 检查配置文件
    if [ ! -f "$CONFIG_DIR/$CLUSTER_NAME/cluster.ini" ]; then
        log_error "未找到配置文件，请先运行配置脚本"
        log_info "运行: ./config_dst.sh setup"
        exit 1
    fi
    
    # 检查 cluster_token
    if [ ! -f "$CONFIG_DIR/$CLUSTER_NAME/cluster_token.txt" ]; then
        log_error "未找到 cluster_token.txt，请先配置"
        log_info "运行: ./config_dst.sh token"
        exit 1
    fi
    
    # 检查 token 是否为空
    if [ ! -s "$CONFIG_DIR/$CLUSTER_NAME/cluster_token.txt" ]; then
        log_error "cluster_token.txt 为空，请配置有效的 token"
        exit 1
    fi
    
    log_info "✅ 配置检查通过"
}

# 选择启动模式
select_startup_mode() {
    echo ""
    echo " 请选择启动模式："
    echo "1. 仅启动主世界"
    echo "2. 仅启动洞穴"
    echo "3. 启动主世界+洞穴（推荐）"
    echo "4. 自定义配置"
    echo ""
    
    read -p "请选择 (1/2/3/4): " choice
    
    # 保存用户选择
    save_manage_state "startup_mode_choice" "$choice"
    
    case $choice in
        1)
            STARTUP_MODE="master_only"
            SHARDS=("Master")
            save_manage_state "startup_mode" "master_only"
            ;;
        2)
            STARTUP_MODE="caves_only"
            SHARDS=("Caves")
            save_manage_state "startup_mode" "caves_only"
            ;;
        3)
            STARTUP_MODE="both"
            SHARDS=("Master" "Caves")
            save_manage_state "startup_mode" "both"
            ;;
        4)
            echo "请输入要启动的 shard（用空格分隔，如：Master Caves）: "
            read -a custom_shards
            STARTUP_MODE="custom"
            SHARDS=("${custom_shards[@]}")
            save_manage_state "startup_mode" "custom"
            save_manage_state "custom_shards" "${custom_shards[*]}"
            ;;
        *)
            log_warn "无效选择，使用主世界+洞穴"
            STARTUP_MODE="both"
            SHARDS=("Master" "Caves")
            save_manage_state "startup_mode" "both_fallback"
            ;;
    esac
    
    save_manage_state "shards" "${SHARDS[*]}"
    log_info "启动模式: $STARTUP_MODE"
    log_info "启动 shards: ${SHARDS[*]}"
}

# 检查服务器状态
check_server_status() {
    # 检查是否有任何相关会话在运行
    if tmux list-sessions -F "#{session_name}" | grep -q "^$SESSION_NAME"; then
        return 0
    else
        return 1
    fi
}

# 启动服务器
start_server() {
    log_info "启动饥荒服务器..."
    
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
    
    # 检查是否已在运行
    if check_server_status; then
        log_warn "服务器已在运行中"
        read -p "是否重启服务器？(y/N): " restart_choice
        save_manage_state "restart_choice" "$restart_choice"
        if [[ "$restart_choice" =~ ^[Yy]$ ]]; then
            stop_server
            sleep 2
        else
            return 0
        fi
    fi
    
    # 选择启动模式
    select_startup_mode
    
    # 构建启动命令
    SERVER_BIN="$SERVER_PATH/$BIN_DIR/$BIN_FILE"
    
    # 最终检查可执行文件
    if [ ! -f "$SERVER_BIN" ]; then
        error_recovery "未找到服务器可执行文件: $SERVER_BIN" "chmod +x $SERVER_BIN"
        return 1
    fi
    
    # 设置可执行权限
    chmod +x "$SERVER_BIN" || {
        error_recovery "无法设置执行权限: $SERVER_BIN" ""
        return 1
    }
    
    # 创建启动参数
    STARTUP_ARGS="-persistent_storage_root $HOME/.klei -conf_dir DoNotStarveTogether -cluster $CLUSTER_NAME"
    
    # 启动每个 shard
    local failed_shards=()
    for shard in "${SHARDS[@]}"; do
        SESSION_NAME_SHARD="${SESSION_NAME}_${shard}"
        
        log_info "启动 $shard shard..."
        
        # 检查会话是否已存在
        if tmux has-session -t "$SESSION_NAME_SHARD" 2>/dev/null; then
            log_warn "会话 $SESSION_NAME_SHARD 已存在，正在清理..."
            tmux kill-session -t "$SESSION_NAME_SHARD" 2>/dev/null || true
            sleep 1
        fi
        
        # 创建 tmux 会话并启动服务器
        if ! tmux new-session -d -s "$SESSION_NAME_SHARD" -c "$SERVER_PATH/$BIN_DIR"; then
            log_error "无法创建会话: $SESSION_NAME_SHARD"
            failed_shards+=("$shard")
            continue
        fi
        
        # 发送启动命令
        tmux send-keys -t "$SESSION_NAME_SHARD" "./$BIN_FILE $STARTUP_ARGS -shard $shard" Enter
        
        # 等待启动
        sleep 3
        
        # 检查会话是否成功创建
        if tmux has-session -t "$SESSION_NAME_SHARD" 2>/dev/null; then
            log_info "✅ $shard shard 启动成功！"
        else
            log_error "❌ $shard shard 启动失败"
            failed_shards+=("$shard")
        fi
    done
    
    # 检查启动结果
    if [ ${#failed_shards[@]} -gt 0 ]; then
        log_error "以下 shard 启动失败: ${failed_shards[*]}"
        save_manage_state "startup_result" "failed"
        save_manage_state "failed_shards" "${failed_shards[*]}"
        if [ "$SAFE_MODE" = true ]; then
            log_warn "安全模式：继续执行"
        else
            exit 1
        fi
    else
        log_info "✅ 所有 shard 启动完成！"
        save_manage_state "startup_result" "success"
        log_info "使用 'tmux list-sessions' 查看所有会话"
        log_info "使用 'tmux attach -t ${SESSION_NAME}_Master' 查看主世界"
        log_info "使用 'tmux attach -t ${SESSION_NAME}_Caves' 查看洞穴"
    fi
}

# 停止服务器
stop_server() {
    log_info "停止饥荒服务器..."
    
    # 停止所有相关会话
    for session in $(tmux list-sessions -F "#{session_name}" | grep "^$SESSION_NAME"); do
        log_info "停止会话: $session"
        tmux send-keys -t "$session" C-c
        sleep 2
        tmux kill-session -t "$session" 2>/dev/null || true
    done
    
    log_info "✅ 所有服务器已停止"
}

# 重启服务器
restart_server() {
    log_info "重启饥荒服务器..."
    stop_server
    sleep 2
    start_server
}

# 查看日志
view_logs() {
    echo ""
    echo "📋 日志查看选项："
    echo "1. 实时日志 (tmux attach)"
    echo "2. 查看 tmux 会话"
    echo "3. 查看系统日志"
    echo ""
    
    read -p "请选择 (1/2/3): " choice
    
    case $choice in
        1)
            if check_server_status; then
                log_info "连接到服务器会话..."
                tmux attach -t "$SESSION_NAME"
            else
                log_error "服务器未运行"
            fi
            ;;
        2)
            log_info "当前 tmux 会话："
            tmux list-sessions
            ;;
        3)
            log_info "系统日志 (最近100行)："
            journalctl -u dst-server -n 100 -f 2>/dev/null || echo "未找到系统服务日志"
            ;;
        *)
            log_error "无效选择"
            ;;
    esac
}

# 服务器状态
server_status() {
    echo ""
    echo " 服务器状态信息："
    echo "================================"
    
    # 设置默认服务器路径
    if [ -z "${SERVER_PATH:-}" ]; then
        if [ -n "${DST_SERVER_PATH:-}" ]; then
            SERVER_PATH="$DST_SERVER_PATH"
        else
            SERVER_PATH="$DEFAULT_DST_DIR"
        fi
    fi
    
    # 设置默认架构目录
    if [ -z "${BIN_DIR:-}" ]; then
        # 检查服务器路径中存在哪个架构目录
        if [ -d "$SERVER_PATH/bin64" ]; then
            BIN_DIR="bin64"
        elif [ -d "$SERVER_PATH/bin" ]; then
            BIN_DIR="bin"
        else
            BIN_DIR="bin64"  # 默认值
        fi
    fi
    
    if check_server_status; then
        echo -e "状态: ${GREEN}运行中${NC}"
        echo "服务器路径: $SERVER_PATH"
        echo "架构: $BIN_DIR"
        
        # 显示所有相关会话
        echo ""
        echo "运行中的会话："
        tmux list-sessions | grep "^$SESSION_NAME" || echo "未找到会话"
        
        # 显示进程信息
        echo ""
        echo "进程信息："
        ps aux | grep dontstarve_dedicated_server_nullrenderer | grep -v grep || echo "未找到进程"
        
        # 显示端口信息
        echo ""
        echo "端口信息："
        netstat -tlnp | grep -E ":(10999|11001)" || echo "未找到监听端口"
        
        # 显示配置信息
        echo ""
        echo "配置信息："
        if [ -f "$CONFIG_DIR/$CLUSTER_NAME/cluster.ini" ]; then
            echo "集群配置: ✅ 已配置"
        else
            echo "集群配置: ❌ 未配置"
        fi
        
        if [ -f "$CONFIG_DIR/$CLUSTER_NAME/cluster_token.txt" ]; then
            echo "服务器令牌: ✅ 已配置"
        else
            echo "服务器令牌: ❌ 未配置"
        fi
        
    else
        echo -e "状态: ${RED}未运行${NC}"
    fi
    
    echo "================================"
}

# 显示帮助
show_help() {
    echo "饥荒服务器管理脚本"
    echo ""
    echo "使用方法: $0 [选项] [命令]"
    echo ""
    echo "选项："
    echo "  --safe      安全模式（跳过错误）"
    echo "  --auto-fix  自动修复模式"
    echo "  --debug     调试模式"
    echo ""
    echo "命令："
    echo "  start     启动服务器（支持多世界）"
    echo "  stop      停止所有服务器"
    echo "  restart   重启服务器"
    echo "  status    查看服务器状态"
    echo "  logs      查看日志"
    echo "  attach    连接到服务器会话"
    echo "  config    配置服务器"
    echo "  check     执行完整检查"
    echo "  help      显示此帮助信息"
    echo ""
    echo "示例："
    echo "  $0 start              # 启动服务器"
    echo "  $0 --safe start       # 安全模式启动"
    echo "  $0 --auto-fix start   # 自动修复模式启动"
    echo "  $0 status             # 查看状态"
    echo "  $0 check              # 执行完整检查"
    echo ""
    echo "多世界支持："
    echo "  - 主世界 (Master)"
    echo "  - 洞穴 (Caves)"
    echo "  - 自定义 shard"
    echo ""
    echo "保底防错功能："
    echo "  - 环境检查和初始化"
    echo "  - 目录和文件存在性检查"
    echo "  - 配置完整性验证"
    echo "  - 会话状态检查"
    echo "  - 错误恢复机制"
    echo ""
    echo "快捷键："
    echo "  Ctrl+A+D   # 切换到后台"
    echo "  Ctrl+A+K   # 关闭会话"
}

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

# 主函数
main() {
    # 解析命令行参数
    parse_args "$@"
    
    # 调试信息
    if [ "$SAFE_MODE" = true ]; then
        log_debug "安全模式已启用"
    fi
    if [ "$AUTO_FIX" = true ]; then
        log_debug "自动修复模式已启用"
    fi
    
    case "${1:-}" in
        start)
            start_server
            ;;
        stop)
            stop_server
            ;;
        restart)
            restart_server
            ;;
        status)
            server_status
            ;;
        logs)
            view_logs
            ;;
        attach)
            if check_server_status; then
                # 显示可用的会话
                echo "可用的会话："
                tmux list-sessions | grep "^$SESSION_NAME" || echo "未找到会话"
                echo ""
                read -p "请输入要连接的会话名: " session_name
                if [ -n "$session_name" ] && tmux has-session -t "$session_name" 2>/dev/null; then
                    tmux attach -t "$session_name"
                else
                    log_error "会话不存在或为空: $session_name"
                fi
            else
                log_error "服务器未运行"
            fi
            ;;
        config)
            log_info "启动配置脚本..."
            if [ -f "$SCRIPT_DIR/config_dst.sh" ]; then
                "$SCRIPT_DIR/config_dst.sh" setup
            else
                log_error "配置脚本不存在: $SCRIPT_DIR/config_dst.sh"
                log_info "请先创建配置脚本"
            fi
            ;;
        check)
            log_info "执行完整检查..."
            init_environment
            check_dependencies
            get_server_path
            select_architecture
            check_paths
            check_config_integrity
            check_session_status
            log_info "✅ 所有检查通过"
            ;;
        help|--help|-h)
            show_help
            ;;
        "")
            show_help
            ;;
        --safe|--auto-fix|--debug)
            # 这些选项已经在 parse_args 中处理过了
            shift
            ;;
        *)
            log_error "未知命令: $1"
            show_help
            exit 1
            ;;
    esac
}

# 保存管理状态到JSON文件
save_manage_state() {
    local key="$1"
    local value="$2"
    
    # 如果jq命令不存在，则跳过保存
    if ! command -v jq &> /dev/null; then
        return 0
    fi
    
    # 创建或更新JSON文件
    if [ ! -f "$MANAGE_STATE_FILE" ]; then
        echo "{}" > "$MANAGE_STATE_FILE"
    fi
    
    # 更新JSON文件
    jq --arg key "$key" --arg value "$value" '.[$key] = $value' "$MANAGE_STATE_FILE" > "${MANAGE_STATE_FILE}.tmp" && mv "${MANAGE_STATE_FILE}.tmp" "$MANAGE_STATE_FILE"
}

# 运行主函数
main "$@"
