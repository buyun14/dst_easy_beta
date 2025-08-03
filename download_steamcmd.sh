#!/bin/bash
set -euo pipefail

# 配置变量 - 修复路径问题
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_DST_DIR="$SCRIPT_DIR/dst_server"
STEAMCMD_DIR="$SCRIPT_DIR/steamcmd"
STEAMCMD_BIN="$STEAMCMD_DIR/steamcmd.sh"
DST_APP_ID="343050"

check_system() {
    echo "检查系统环境..."

    # 检查 wget
    if ! command -v wget &> /dev/null; then
        echo "正在安装 wget..."
        sudo apt update && sudo apt install -y wget
    fi

    # 检查压缩工具
    for tool in tar gzip; do
        if ! command -v "$tool" &> /dev/null; then
            echo "正在安装 $tool..."
            sudo apt install -y "$tool"
        fi
    done

    # 检查32位兼容库（仅x86_64需要）
    if [[ "$(uname -m)" == "x86_64" ]]; then
        if ! dpkg -l | grep -q "lib32gcc-s1"; then
            echo "安装32位兼容库 (lib32gcc-s1)..."
            sudo apt install -y lib32gcc-s1
        else
            echo "32位兼容库已安装。"
        fi
    fi
}

download_steamcmd() {
    if [ ! -d "$STEAMCMD_DIR" ]; then
        echo "正在下载并安装 steamcmd..."
        mkdir -p "$STEAMCMD_DIR"
        (
            cd "$STEAMCMD_DIR" || exit 1
            if ! wget https://steamcdn-a.akamaihd.net/client/installer/steamcmd_linux.tar.gz; then
                echo "❌ 下载 steamcmd 失败，请检查网络或URL。"
                exit 1
            fi
            tar -xvzf steamcmd_linux.tar.gz
            rm steamcmd_linux.tar.gz  # 清理下载文件
        )
        echo "✅ steamcmd 安装完成。"
    else
        echo "steamcmd 目录已存在，跳过下载。"
    fi
}

get_install_path() {
    echo ""
    echo "📁 请选择饥荒服务器安装路径："
    echo "1. 使用默认路径: $DEFAULT_DST_DIR"
    echo "2. 自定义路径"
    echo "3. 使用绝对路径"
    echo ""
    
    read -p "请选择 (1/2/3): " choice
    
    case $choice in
        1)
            INSTALL_PATH="$DEFAULT_DST_DIR"
            ;;
        2)
            read -p "请输入相对路径 (相对于脚本目录): " custom_path
            # 转换为绝对路径，相对于脚本目录
            INSTALL_PATH="$(realpath "$SCRIPT_DIR/$custom_path")"
            ;;
        3)
            read -p "请输入绝对路径: " abs_path
            INSTALL_PATH="$abs_path"
            ;;
        *)
            echo "❌ 无效选择，使用默认路径。"
            INSTALL_PATH="$DEFAULT_DST_DIR"
            ;;
    esac
    
    echo "✅ 安装路径设置为: $INSTALL_PATH"
}

check_steamcmd() {
    if [ ! -f "$STEAMCMD_BIN" ]; then
        echo "❌ steamcmd 未找到，请先运行脚本安装 steamcmd。"
        exit 1
    fi
    
    if [ ! -x "$STEAMCMD_BIN" ]; then
        echo "正在设置 steamcmd 执行权限..."
        chmod +x "$STEAMCMD_BIN"
    fi
}

install_dst_server() {
    echo ""
    echo "🎮 开始安装饥荒服务器..."
    echo "安装路径: $INSTALL_PATH"
    echo ""
    
    # 创建安装目录
    mkdir -p "$INSTALL_PATH"
    
    # 检查是否已安装
    if [ -d "$INSTALL_PATH/steamapps" ] && [ -d "$INSTALL_PATH/steamapps/common" ]; then
        echo "⚠️  检测到已存在的服务器文件。"
        read -p "是否重新安装？(y/N): " reinstall
        if [[ ! "$reinstall" =~ ^[Yy]$ ]]; then
            echo "跳过安装。"
            return 0
        fi
    fi
    
    echo "正在下载饥荒服务器文件，这可能需要一些时间..."
    echo "请耐心等待..."
    
    # 执行 steamcmd 安装命令
    if "$STEAMCMD_BIN" +force_install_dir "$INSTALL_PATH" +login anonymous +app_update "$DST_APP_ID" validate +quit; then
        echo "✅ 饥荒服务器安装完成！"
        echo ""
        echo "📋 安装信息："
        echo "   安装路径: $INSTALL_PATH"
        echo "   服务器文件: $INSTALL_PATH/steamapps/common/Don't Starve Together Dedicated Server"
        echo ""
        echo "🎯 下一步操作："
        echo "   1. 配置服务器设置文件"
        echo "   2. 设置世界文件"
        echo "   3. 启动服务器"
    else
        echo "❌ 饥荒服务器安装失败！"
        echo "可能的原因："
        echo "   - 网络连接问题"
        echo "   - Steam 服务器暂时不可用"
        echo "   - 磁盘空间不足"
        exit 1
    fi
}

show_usage() {
    echo "使用方法: $0 [选项]"
    echo ""
    echo "选项:"
    echo "  --install-dst    安装饥荒服务器"
    echo "  --setup-only      仅安装 steamcmd 环境"
    echo "  --help           显示此帮助信息"
    echo ""
    echo "示例:"
    echo "  $0 --setup-only    # 仅安装 steamcmd"
    echo "  $0 --install-dst   # 安装饥荒服务器"
    echo "  $0                 # 完整安装流程"
}

# ============ 主流程 ============

# 解析命令行参数
case "${1:-}" in
    --install-dst)
        echo "🚀 开始安装饥荒服务器..."
        check_system
        download_steamcmd
        check_steamcmd
        get_install_path
        install_dst_server
        ;;
    --setup-only)
        echo "🚀 开始配置 steamcmd 环境..."
        check_system
        download_steamcmd
        echo "✅ steamcmd 环境配置完成！"
        ;;
    --help)
        show_usage
        exit 0
        ;;
    "")
        echo "🚀 开始完整安装流程..."
        check_system
        download_steamcmd
        check_steamcmd
        get_install_path
        install_dst_server
        ;;
    *)
        echo "❌ 未知选项: $1"
        show_usage
        exit 1
        ;;
esac