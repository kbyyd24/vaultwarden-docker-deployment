# Vaultwarden + Docker Compose

Vaultwarden（Bitwarden 的自托管版本）的完整 Docker Compose 配置，包含：

- ✅ 自动 HTTPS（Let's Encrypt + Cloudflare DNS）
- ✅ 三层备份策略（监听 + 定时 + 云同步）
- ✅ 数据持久化
- ✅ 完全配置化，适合提交到 Git

---

## 快速开始

### 1. 配置环境变量

```bash
cp .env.sample .env
```

编辑 `.env` 文件，填入以下信息：

| 变量 | 说明 | 示例 |
|------|------|------|
| `CF_Token` | Cloudflare API Token | 从 [Cloudflare Dashboard](https://dash.cloudflare.com/profile/api-tokens) 获取 |
| `CF_Email` | Cloudflare 邮箱 | your@email.com |
| `VAULTWARDEN_DOMAIN` | 域名 | vault.example.com |

### 2. 配置 Rclone（可选 - 用于云备份）

要启用云备份同步，需要配置 rclone：

```bash
rclone config
```

按提示操作。配置完成后，更新 `.env` 中的远程名称和目标路径。

### 3. DNS 配置

在 Cloudflare 中配置 A 记录：

```
vault.example.com → 你的服务器 IP
```

### 4. 启动服务

```bash
docker compose up -d
```

首次启动会自动申请 Let's Encrypt 证书。

---

## 服务说明

| 服务 | 作用 |
|------|------|
| `vaultwarden` | 密码管理服务 |
| `cert-service` | 证书生成（启动时运行一次） |
| `cert-renew` | 证书续期（定时） |
| `backup-watch` | 监听备份，数据库变化后备份 |
| `backup-scheduled` | 定时备份（每周） |
| `backup-sync` | 云同步（定时，需配置 rclone） |

---

## 备份策略

### 三层备份系统

```
vaultwarden 数据 → 本地备份 (./backups)
                        ↓
                    云同步 (rclone)
                        ↓
                 云存储
```

### 监听备份
- **触发条件**：数据库文件被修改
- **防抖时间**：可配置
- **最小间隔**：可配置
- **保留数量**：可配置

### 定时备份
- **触发时间**：每周
- **保留数量**：可配置

### 云同步
- **触发时间**：定时
- **目标目录**：通过 `.env` 中的 `RCLONE_REMOTE` 配置
- **要求**：在宿主机上配置 rclone

**优势**：
- **可靠性**：本地备份始终可用，不依赖网络
- **冗余性**：双重保护（本地 + 云端）
- **稳定性**：不依赖 FUSE 挂载或系统特定路径

---

## 配置选项

所有配置选项都在 `.env` 文件中：

### 备份配置
```bash
BACKUP_WATCH_RETENTION=15      # 监听备份保留数量
BACKUP_SCHEDULED_RETENTION=5   # 定时备份保留数量
BACKUP_WATCH_DEBOUNCE=300       # 防抖时间（秒）
```

### Rclone 配置
```bash
RCLONE_REMOTE=remote_name:xxx  # 云端目标
RCLONE_CONFIG_HOST=~/.config/rclone        # Rclone 配置目录
```

### 端口配置
```bash
VAULTWARDEN_HTTP_PORT=8080
VAULTWARDEN_HTTPS_PORT=8443
```

---

## 常用命令

```bash
# 启动所有服务
docker compose up -d

# 停止所有服务
docker compose down

# 查看日志
docker logs vaultwarden
docker logs backup-watch
docker logs backup-sync

# 查看备份日志
cat logs/backup_watch.log
cat logs/backup_scheduled.log
cat logs/backup_sync.log

# 重启证书服务（重新申请证书）
docker compose restart cert-service

# 测试 rclone 配置
docker exec backup-sync rclone listremotes
```

---

## 目录结构

```
vaultwarden/
├── .env                # 敏感配置（不提交）
├── .env.sample         # 配置模板（提交）
├── docker-compose.yml  # 服务编排
├── backups/            # 本地备份目录（不提交）
├── certs/              # 证书目录（不提交）
├── data/               # 数据目录（不提交）
├── logs/               # 日志目录（不提交）
└── scripts/
    ├── gen_cert.sh            # 证书生成脚本
    ├── backup_watch.sh        # 监听备份脚本
    ├── backup_scheduled.sh    # 定时备份脚本
    └── backup_sync.sh        # 云同步脚本
```

---

## 故障排查

### 证书申请失败
1. 检查 DNS A 记录是否正确配置
2. 检查 Cloudflare API Token 权限（需要 Zone DNS Edit）
3. 查看日志：`docker logs cert-service`

### 备份失败
1. 检查备份目录是否可写
2. 检查 rclone 配置：`docker exec backup-sync rclone listremotes`
3. 查看日志：`cat logs/backup_watch.log` 或 `cat logs/backup_sync.log`

### 云同步不工作
1. 确保已配置 rclone：在宿主机运行 `rclone config`
2. 检查 `.env` 中的 `RCLONE_CONFIG_HOST` 是否正确
3. 验证远程可访问：`docker exec backup-sync rclone ls <remote>`

### 无法访问 HTTPS
1. 检查防火墙是否开放配置的 HTTPS 端口
2. 检查证书是否有效：`docker logs vaultwarden`

---

## 安全建议

1. 定期检查备份是否正常工作
2. 定期更新 vaultwarden 镜像：`docker compose pull && docker compose up -d`
3. Cloudflare API Token 使用最小权限原则
4. 定期检查 `.env` 文件权限：`chmod 600 .env`
5. 绝不将 `.env`、`certs/`、`data/` 或 `backups/` 提交到 Git

---

## 许可证

MIT License
