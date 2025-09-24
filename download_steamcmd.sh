#!/bin/bash
set -euo pipefail

# 配置变量 - 修复路径问题
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_DST_DIR="$SCRIPT_DIR/dst_server"
STEAMCMD_DIR="$SCRIPT_DIR/steamcmd"
STEAMCMD_BIN="$STEAMCMD_DIR/steamcmd.sh"
DST_APP_ID="343050"
# 设置默认的INSTALL_PATH为Steam文件夹
INSTALL_PATH="$SCRIPT_DIR/Steam"
DOWNLOAD_STATE_FILE="$SCRIPT_DIR/download_state.json"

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
    echo "2. 使用Steam路径（推荐）: $INSTALL_PATH"
    echo "3. 自定义路径"
    echo "4. 使用绝对路径"
    echo ""
    
    read -p "请选择 (1/2/3/4): " choice
    
    # 保存用户选择
    save_download_state "path_choice" "$choice"
    
    case $choice in
        1)
            INSTALL_PATH="$DEFAULT_DST_DIR"
            save_download_state "install_path_type" "default"
            ;;
        2)
            # 保持默认的INSTALL_PATH值
            save_download_state "install_path_type" "steam"
            ;;
        3)
            read -p "请输入相对路径 (相对于脚本目录): " custom_path
            # 转换为绝对路径，相对于脚本目录
            INSTALL_PATH="$(realpath "$SCRIPT_DIR/$custom_path")"
            save_download_state "install_path_type" "custom"
            save_download_state "custom_path" "$custom_path"
            ;;
        4)
            read -p "请输入绝对路径: " abs_path
            INSTALL_PATH="$abs_path"
            save_download_state "install_path_type" "absolute"
            save_download_state "absolute_path" "$abs_path"
            ;;
        *)
            echo "❌ 无效选择，使用默认路径。"
            INSTALL_PATH="$DEFAULT_DST_DIR"
            save_download_state "install_path_type" "default_fallback"
            ;;
    esac
    
    save_download_state "install_path" "$INSTALL_PATH"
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
    
    # 检查是否存在已安装的服务器文件
    check_existing_installations
    
    # 检查是否已安装
    if [ -d "$INSTALL_PATH/steamapps" ] && [ -d "$INSTALL_PATH/steamapps/common" ]; then
        echo "⚠️  检测到已存在的服务器文件。"
        read -p "是否重新安装？(y/N): " reinstall
        if [[ ! "$reinstall" =~ ^[Yy]$ ]]; then
            echo "跳过安装。"
            copy_to_dst_server
            save_download_state "installation_status" "skipped_existing"
            return 0
        else
            save_download_state "installation_status" "reinstalling"
        fi
    else
        save_download_state "installation_status" "fresh_install"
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
        
        # 将文件复制到dst_server目录
        copy_to_dst_server
        
        save_download_state "installation_status" "completed"
        save_download_state "installation_path" "$INSTALL_PATH"
        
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
        save_download_state "installation_status" "failed"
        exit 1
    fi
}

# 检查现有的安装位置
check_existing_installations() {
    # 检查/root/Steam路径
    local root_steam_path="/root/Steam"
    local root_dst_path="/root/Steam/steamapps/common/Don't Starve Together Dedicated Server"
    
    if [ -d "$root_steam_path" ] && [ -d "$root_dst_path" ] && [ -n "$(ls -A "$root_dst_path")" ]; then
        echo "⚠️  检测到系统中存在已安装的饥荒服务器: $root_dst_path"
        read -p "是否从该位置复制文件而不是重新下载？(y/N): " copy_from_root
        if [[ "$copy_from_root" =~ ^[Yy]$ ]]; then
            echo "正在从 $root_dst_path 复制文件..."
            mkdir -p "$INSTALL_PATH/steamapps/common"
            cp -rf "$root_dst_path" "$INSTALL_PATH/steamapps/common/"
            echo "✅ 文件复制完成！"
            copy_to_dst_server
            save_download_state "existing_installation_used" "true"
            save_download_state "existing_installation_path" "$root_dst_path"
            exit 0
        else
            save_download_state "existing_installation_used" "false"
        fi
    fi
}

# 将安装的文件复制到dst_server目录
copy_to_dst_server() {
    # 确保目标目录存在
    mkdir -p "$DEFAULT_DST_DIR"
    
    local dst_source_dir="$INSTALL_PATH/steamapps/common/Don't Starve Together Dedicated Server"
    local dst_target_dir="$DEFAULT_DST_DIR"
    
    if [ -d "$dst_source_dir" ]; then
        echo "正在将服务器文件复制到 $dst_target_dir..."
        mkdir -p "$dst_target_dir"
        cp -rf "$dst_source_dir"/* "$dst_target_dir"/
        echo "✅ 文件复制完成！"
        save_download_state "files_copied_to_dst_server" "true"
        save_download_state "copy_source" "$dst_source_dir"
        save_download_state "copy_target" "$dst_target_dir"
    else
        echo "⚠️  未找到服务器文件，跳过复制步骤。"
        save_download_state "files_copied_to_dst_server" "false"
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

# 保存下载状态到JSON文件
save_download_state() {
    local key="$1"
    local value="$2"
    
    # 如果jq命令不存在，则跳过保存
    if ! command -v jq &> /dev/null; then
        return 0
    fi
    
    # 创建或更新JSON文件
    if [ ! -f "$DOWNLOAD_STATE_FILE" ]; then
        echo "{}" > "$DOWNLOAD_STATE_FILE"
    fi
    
    # 更新JSON文件
    jq --arg key "$key" --arg value "$value" '.[$key] = $value' "$DOWNLOAD_STATE_FILE" > "${DOWNLOAD_STATE_FILE}.tmp" && mv "${DOWNLOAD_STATE_FILE}.tmp" "$DOWNLOAD_STATE_FILE"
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