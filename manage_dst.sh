#!/bin/bash
set -euo pipefail

# 配置变量
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_DST_DIR="$SCRIPT_DIR/dst_server"
STEAMCMD_DIR="$SCRIPT_DIR/steamcmd"
SESSION_NAME="dst_server"
LOG_DIR="$SCRIPT_DIR/logs"
PID_FILE="$SCRIPT_DIR/dst_server.pid"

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

# 检查依赖
check_dependencies() {
    log_info "检查系统依赖..."
    
    # 检查 tmux
    if ! command -v tmux &> /dev/null; then
        log_warn "tmux 未安装，正在安装..."
        sudo apt update && sudo apt install -y tmux
    fi
    
    # 检查 screen（备用方案）
    if ! command -v screen &> /dev/null; then
        log_warn "screen 未安装，正在安装..."
        sudo apt install -y screen
    fi
    
    # 创建日志目录
    mkdir -p "$LOG_DIR"
    
    log_info "依赖检查完成"
}

# 获取服务器路径
get_server_path() {
    if [ -n "${DST_SERVER_PATH:-}" ]; then
        SERVER_PATH="$DST_SERVER_PATH"
        return
    fi
    
    echo ""
    echo "📁 请选择饥荒服务器路径："
    echo "1. 使用默认路径: $DEFAULT_DST_DIR"
    echo "2. 自定义路径"
    echo ""
    
    read -p "请选择 (1/2): " choice
    
    case $choice in
        1)
            SERVER_PATH="$DEFAULT_DST_DIR"
            ;;
        2)
            read -p "请输入服务器路径: " custom_path
            SERVER_PATH="$(realpath "$custom_path")"
            ;;
        *)
            log_warn "无效选择，使用默认路径"
            SERVER_PATH="$DEFAULT_DST_DIR"
            ;;
    esac
    
    # 验证路径
    if [ ! -d "$SERVER_PATH" ]; then
        log_error "服务器路径不存在: $SERVER_PATH"
        exit 1
    fi
    
    # 检查是否有 bin 或 bin64 目录
    if [ ! -d "$SERVER_PATH/bin" ] && [ ! -d "$SERVER_PATH/bin64" ]; then
        log_error "未找到饥荒服务器文件，请先运行安装脚本"
        exit 1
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
    
    case $choice in
        1)
            BIN_DIR="bin64"
            BIN_FILE="dontstarve_dedicated_server_nullrenderer_x64"
            ;;
        2)
            BIN_DIR="bin"
            BIN_FILE="dontstarve_dedicated_server_nullrenderer"
            ;;
        *)
            log_warn "无效选择，使用64位"
            BIN_DIR="bin64"
            BIN_FILE="dontstarve_dedicated_server_nullrenderer_x64"
            ;;
    esac
    
    # 验证架构目录
    if [ ! -d "$SERVER_PATH/$BIN_DIR" ]; then
        log_error "未找到 $BIN_DIR 目录，尝试使用 bin 目录"
        BIN_DIR="bin"
        BIN_FILE="dontstarve_dedicated_server_nullrenderer"
        if [ ! -d "$SERVER_PATH/$BIN_DIR" ]; then
            log_error "未找到可用的二进制目录"
            exit 1
        fi
    fi
    
    log_info "使用架构: $BIN_DIR"
    log_info "启动文件: $BIN_FILE"
}

# 检查服务器状态
check_server_status() {
    if tmux has-session -t "$SESSION_NAME" 2>/dev/null; then
        return 0
    else
        return 1
    fi
}

# 启动服务器
start_server() {
    if check_server_status; then
        log_warn "服务器已在运行中"
        return 0
    fi
    
    log_info "启动饥荒服务器..."
    
    # 构建启动命令
    SERVER_BIN="$SERVER_PATH/$BIN_DIR/$BIN_FILE"
    
    if [ ! -f "$SERVER_BIN" ]; then
        log_error "未找到服务器可执行文件: $SERVER_BIN"
        exit 1
    fi
    
    # 设置可执行权限
    chmod +x "$SERVER_BIN"
    
    # 创建 tmux 会话并启动服务器
    tmux new-session -d -s "$SESSION_NAME" -c "$SERVER_PATH/$BIN_DIR"
    tmux send-keys -t "$SESSION_NAME" "./$BIN_FILE" Enter
    
    # 等待启动
    sleep 3
    
    if check_server_status; then
        log_info "✅ 服务器启动成功！"
        log_info "使用 'tmux attach -t $SESSION_NAME' 查看服务器"
        log_info "使用 'tmux detach' 或 Ctrl+A+D 切换到后台"
    else
        log_error "❌ 服务器启动失败"
        exit 1
    fi
}

# 停止服务器
stop_server() {
    if ! check_server_status; then
        log_warn "服务器未运行"
        return 0
    fi
    
    log_info "停止饥荒服务器..."
    
    # 优雅停止
    tmux send-keys -t "$SESSION_NAME" C-c
    sleep 5
    
    # 强制停止（如果还在运行）
    if check_server_status; then
        log_warn "优雅停止失败，强制停止..."
        tmux kill-session -t "$SESSION_NAME"
    fi
    
    log_info "✅ 服务器已停止"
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
    echo "�� 服务器状态信息："
    echo "================================"
    
    if check_server_status; then
        echo -e "状态: ${GREEN}运行中${NC}"
        echo "会话名: $SESSION_NAME"
        echo "服务器路径: $SERVER_PATH"
        echo "架构: $BIN_DIR"
        
        # 显示进程信息
        echo ""
        echo "进程信息："
        ps aux | grep dontstarve_dedicated_server_nullrenderer | grep -v grep || echo "未找到进程"
        
        # 显示端口信息
        echo ""
        echo "端口信息："
        netstat -tlnp | grep :10999 || echo "端口 10999 未监听"
        
    else
        echo -e "状态: ${RED}未运行${NC}"
    fi
    
    echo "================================"
}

# 显示帮助
show_help() {
    echo "饥荒服务器管理脚本"
    echo ""
    echo "使用方法: $0 [命令]"
    echo ""
    echo "命令："
    echo "  start     启动服务器"
    echo "  stop      停止服务器"
    echo "  restart   重启服务器"
    echo "  status    查看服务器状态"
    echo "  logs      查看日志"
    echo "  attach    连接到服务器会话"
    echo "  help      显示此帮助信息"
    echo ""
    echo "示例："
    echo "  $0 start    # 启动服务器"
    echo "  $0 status   # 查看状态"
    echo "  $0 logs     # 查看日志"
    echo ""
    echo "快捷键："
    echo "  Ctrl+A+D   # 切换到后台"
    echo "  Ctrl+A+K   # 关闭会话"
}

# 主函数
main() {
    case "${1:-}" in
        start)
            check_dependencies
            get_server_path
            select_architecture
            start_server
            ;;
        stop)
            stop_server
            ;;
        restart)
            check_dependencies
            get_server_path
            select_architecture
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
                tmux attach -t "$SESSION_NAME"
            else
                log_error "服务器未运行"
            fi
            ;;
        help|--help|-h)
            show_help
            ;;
        "")
            show_help
            ;;
        *)
            log_error "未知命令: $1"
            show_help
            exit 1
            ;;
    esac
}

# 运行主函数
main "$@"
