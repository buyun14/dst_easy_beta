#!/bin/bash
set -euo pipefail

# 配置变量
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_DST_DIR="$SCRIPT_DIR/dst_server"
# 修复$HOME变量可能为空的问题
if [ -z "${HOME:-}" ]; then
    HOME="/root"
    echo "警告: HOME环境变量为空，已设置为默认值: $HOME" >&2
fi
DEFAULT_KLEI_DIR="$HOME/.klei/DoNotStarveTogether"
CONFIG_DIR="$SCRIPT_DIR/config"
CLUSTER_NAME="Cluster_1"
CONFIG_STATE_FILE="$SCRIPT_DIR/config_state.json"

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

# 显示 cluster_token 获取指南
show_token_guide() {
    echo ""
    echo "🔑 获取 cluster_token.txt 的方法："
    echo "================================"
    echo ""
    echo "方法一：通过 Klei 官网获取（推荐）"
    echo "1. 访问：https://accounts.klei.com/account/game/servers?game=DontStarveTogether"
    echo "2. 登录你的 Klei 账号"
    echo "3. 点击 'Add New Server'"
    echo "4. 填写服务器信息"
    echo "5. 下载生成的 cluster_token.txt 文件"
    echo ""
    echo "方法二：通过游戏客户端生成"
    echo "1. 启动饥荒联机版游戏"
    echo "2. 按 ~ 键打开控制台"
    echo "3. 输入命令：TheNet:GenerateClusterToken()"
    echo "4. 在客户端设置目录找到 cluster_token.txt"
    echo "5. 复制到服务器配置目录"
    echo ""
    echo "方法三：手动创建（仅用于测试）"
    echo "1. 创建一个空的 cluster_token.txt 文件"
    echo "2. 填入你的 Klei 服务器令牌"
    echo ""
    echo "⚠️  注意：没有有效的 cluster_token.txt，服务器将无法启动！"
    echo "================================"
}

# 配置 cluster_token
setup_cluster_token() {
    echo ""
    echo "🔑 配置 cluster_token.txt"
    echo "================================"
    
    # 创建配置目录
    mkdir -p "$CONFIG_DIR/$CLUSTER_NAME"
    
    TOKEN_FILE="$CONFIG_DIR/$CLUSTER_NAME/cluster_token.txt"
    
    if [ -f "$TOKEN_FILE" ]; then
        echo "检测到已存在的 cluster_token.txt"
        read -p "是否重新配置？(y/N): " choice
        if [[ ! "$choice" =~ ^[Yy]$ ]]; then
            return 0
        fi
    fi
    
    show_token_guide
    
    echo ""
    echo "请选择操作："
    echo "1. 手动输入 token"
    echo "2. 从文件复制"
    echo "3. 稍后配置"
    echo ""
    
    read -p "请选择 (1/2/3): " choice
    
    # 保存用户选择
    save_config_state "token_choice" "$choice"
    
    case $choice in
        1)
            echo ""
            echo "请输入你的 cluster token："
            read -p "Token: " token
            if [ -n "$token" ]; then
                echo "$token" > "$TOKEN_FILE"
                log_info "✅ cluster_token.txt 已保存"
                save_config_state "token_method" "manual_input"
            else
                log_error "Token 不能为空"
                return 1
            fi
            ;;
        2)
            read -p "请输入 token 文件路径: " token_file
            if [ -f "$token_file" ]; then
                cp "$token_file" "$TOKEN_FILE"
                log_info "✅ cluster_token.txt 已复制"
                save_config_state "token_method" "file_copy"
                save_config_state "token_file_path" "$token_file"
            else
                log_error "文件不存在: $token_file"
                return 1
            fi
            ;;
        3)
            log_warn "请稍后手动配置 cluster_token.txt"
            log_info "文件位置: $TOKEN_FILE"
            save_config_state "token_method" "later_config"
            return 0
            ;;
        *)
            log_error "无效选择"
            return 1
            ;;
    esac
}

# 设置世界存档路径
setup_world_path() {
    echo ""
    echo " 配置世界存档路径"
    echo "================================"
    
    # 默认 Klei 路径
    KLEI_PATH="$HOME/.klei/DoNotStarveTogether"
    
    echo "饥荒服务器默认将世界存档保存在："
    echo "  $KLEI_PATH"
    echo ""
    echo "建议创建符号链接到当前目录，方便管理："
    echo "  $SCRIPT_DIR/config -> $KLEI_PATH"
    echo ""
    
    read -p "是否创建符号链接？(Y/n): " choice
    if [[ "$choice" =~ ^[Nn]$ ]]; then
        WORLD_PATH="$KLEI_PATH"
        log_info "使用默认路径: $WORLD_PATH"
        save_config_state "world_path_choice" "default"
        save_config_state "world_path" "$WORLD_PATH"
    else
        # 创建符号链接
        WORLD_PATH="$SCRIPT_DIR/config"
        if [ ! -L "$WORLD_PATH" ]; then
            if [ -d "$KLEI_PATH" ]; then
                # 如果 Klei 目录已存在，先备份
                mv "$KLEI_PATH" "${KLEI_PATH}_backup_$(date +%Y%m%d_%H%M%S)"
            fi
            mkdir -p "$(dirname "$KLEI_PATH")"
            ln -sf "$WORLD_PATH" "$KLEI_PATH"
            log_info "✅ 符号链接已创建"
        else
            log_info "符号链接已存在"
        fi
        log_info "世界存档路径: $WORLD_PATH"
        log_info "真实路径: $KLEI_PATH"
        save_config_state "world_path_choice" "symlink"
        save_config_state "world_path" "$WORLD_PATH"
        save_config_state "klei_path" "$KLEI_PATH"
    fi
}

# 生成配置文件
generate_config_files() {
    echo ""
    echo "⚙️  生成服务器配置文件"
    echo "================================"
    
    # 创建配置目录
    mkdir -p "$CONFIG_DIR/$CLUSTER_NAME/Master"
    mkdir -p "$CONFIG_DIR/$CLUSTER_NAME/Caves"
    
    # 生成 cluster.ini
    cat > "$CONFIG_DIR/$CLUSTER_NAME/cluster.ini" << EOF
[GAMEPLAY]
game_mode = survival
max_players = 6
pvp = false
pause_when_empty = true

[NETWORK]
cluster_description = 饥荒服务器
cluster_name = 我的饥荒服务器
cluster_intention = cooperative
cluster_password = 
cluster_language = zh

[MISC]
console_enabled = true
tick_rate = 15

[SHARD]
shard_enabled = true
bind_ip = 127.0.0.1
master_ip = 127.0.0.1
master_port = 11000
cluster_key = dst
EOF

    # 生成 Master server.ini
    cat > "$CONFIG_DIR/$CLUSTER_NAME/Master/server.ini" << EOF
[NETWORK]
server_port = 10999

[SHARD]
is_master = true
name = Master

[STEAM]
master_server_port = 27016
authentication_port = 8766
EOF

    # 生成 Caves server.ini
    cat > "$CONFIG_DIR/$CLUSTER_NAME/Caves/server.ini" << EOF
[NETWORK]
server_port = 11001

[SHARD]
is_master = false
name = Caves
id = 2

[STEAM]
master_server_port = 27017
authentication_port = 8767
EOF

    log_info "✅ 配置文件已生成"
    log_info "配置文件位置: $CONFIG_DIR/$CLUSTER_NAME/"
    save_config_state "config_files_generated" "true"
}

# 创建世界配置
create_world_config() {
    echo ""
    echo " 创建世界配置"
    echo "================================"
    
    # 创建世界配置目录
    mkdir -p "$CONFIG_DIR/$CLUSTER_NAME/Master"
    mkdir -p "$CONFIG_DIR/$CLUSTER_NAME/Caves"
    
    # 生成 Master 世界配置
    cat > "$CONFIG_DIR/$CLUSTER_NAME/Master/worldgenoverride.lua" << 'EOF'
return {
    override_enabled = true,
    preset = "SURVIVAL_TOGETHER", -- 生存模式
    overrides = {
        -- 世界大小
        world_size = "medium",
        
        -- 季节设置
        autumn = "default",
        winter = "default", 
        spring = "default",
        summer = "default",
        
        -- 生物设置
        beefalo = "default",
        bees = "default",
        birds = "default",
        butterfly = "default",
        carrots = "default",
        catcoon = "default",
        chess = "default",
        flowers = "default",
        grass = "default",
        hounds = "default",
        lightninggoat = "default",
        moles = "default",
        mushroom = "default",
        penguins = "default",
        pigs = "default",
        rabbits = "default",
        reeds = "default",
        tallbirds = "default",
        tentacles = "default",
        touchstone = "default",
        trees = "default",
        tumbleweed = "default",
        
        -- 资源设置
        flint = "default",
        rock = "default",
        rock_ice = "default",
        
        -- 特殊设置
        spawnmode = "fixed",
        spawnprotection = "default",
        start_location = "default",
    }
}
EOF

    # 生成 Caves 世界配置
    cat > "$CONFIG_DIR/$CLUSTER_NAME/Caves/worldgenoverride.lua" << 'EOF'
return {
    override_enabled = true,
    preset = "DST_CAVE", -- 洞穴模式
    overrides = {
        -- 洞穴大小
        world_size = "medium",
        
        -- 洞穴生物
        bats = "default",
        cave_ponds = "default",
        cave_spiders = "default",
        cavelight = "default",
        chess = "default",
        fern = "default",
        fissure = "default",
        grass = "default",
        lichen = "default",
        loop = "default",
        marsh_tree = "default",
        monkey = "default",
        mushroom = "default",
        mushtree = "default",
        reeds = "default",
        rocky = "default",
        slurtles = "default",
        snurtles = "default",
        tentacles = "default",
        trees = "default",
        
        -- 洞穴资源
        flint = "default",
        rock = "default",
        rock_ice = "default",
        
        -- 特殊设置
        spawnmode = "fixed",
        spawnprotection = "default",
        start_location = "default",
    }
}
EOF

    log_info "✅ 世界配置文件已生成"
}

# 显示配置信息
show_config_info() {
    echo ""
    echo "📋 配置信息"
    echo "================================"
    echo "配置文件目录: $CONFIG_DIR/$CLUSTER_NAME/"
    echo "世界存档路径: $WORLD_PATH"
    echo "真实存档路径: $HOME/.klei/DoNotStarveTogether"
    echo ""
    echo "文件结构："
    echo "  $CONFIG_DIR/$CLUSTER_NAME/"
    echo "  ├── cluster.ini                    # 集群配置"
    echo "  ├── cluster_token.txt              # 服务器令牌"
    echo "  ├── Master/"
    echo "  │   ├── server.ini                 # 主世界服务器配置"
    echo "  │   └── worldgenoverride.lua       # 主世界生成配置"
    echo "  └── Caves/"
    echo "      ├── server.ini                 # 洞穴服务器配置"
    echo "      └── worldgenoverride.lua       # 洞穴生成配置"
    echo ""
    echo " 下一步："
    echo "  1. 确保 cluster_token.txt 已正确配置"
    echo "  2. 根据需要修改配置文件"
    echo "  3. 运行管理脚本启动服务器"
    echo ""
}

# 显示帮助
show_help() {
    echo "饥荒服务器配置脚本"
    echo ""
    echo "使用方法: $0 [命令]"
    echo ""
    echo "命令："
    echo "  setup        完整配置流程"
    echo "  token        配置 cluster_token"
    echo "  world        配置世界路径"
    echo "  config       生成配置文件"
    echo "  info         显示配置信息"
    echo "  help         显示此帮助信息"
    echo ""
    echo "示例："
    echo "  $0 setup     # 完整配置"
    echo "  $0 token     # 仅配置 token"
    echo "  $0 info      # 查看配置信息"
}

# 保存配置状态到JSON文件
save_config_state() {
    local key="$1"
    local value="$2"
    
    # 如果jq命令不存在，则跳过保存
    if ! command -v jq &> /dev/null; then
        return 0
    fi
    
    # 创建或更新JSON文件
    if [ ! -f "$CONFIG_STATE_FILE" ]; then
        echo "{}" > "$CONFIG_STATE_FILE"
    fi
    
    # 更新JSON文件
    jq --arg key "$key" --arg value "$value" '.[$key] = $value' "$CONFIG_STATE_FILE" > "${CONFIG_STATE_FILE}.tmp" && mv "${CONFIG_STATE_FILE}.tmp" "$CONFIG_STATE_FILE"
}

# 主函数
main() {
    case "${1:-}" in
        setup)
            log_info "开始完整配置流程..."
            setup_cluster_token
            setup_world_path
            generate_config_files
            create_world_config
            show_config_info
            ;;
        token)
            setup_cluster_token
            ;;
        world)
            setup_world_path
            ;;
        config)
            generate_config_files
            create_world_config
            ;;
        info)
            show_config_info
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