# musicdl-web

基于 [CharlesPikachu/musicdl](https://github.com/CharlesPikachu/musicdl) 的自用 Web
音乐搜索、在线播放与下载界面，并提供 Docker、阿里云旧版 ACR 和飞牛 fnOS
部署配置。

## 功能

- 浏览器中搜索、在线播放、查看歌词和下载歌曲
- Web 界面支持咪咕、酷我、QQ 和网易云音乐
- 搜索结果通过 SSE 流式返回，单个平台卡住不会阻塞整个页面
- 支持 HTTP Range，浏览器可以分段加载音频
- 下载目录映射到宿主机或 NAS，删除容器不会删除音乐文件
- 容器默认不自动重启，适合需要时手动启动

## 功能展示

![声轨 Web 界面展示](examples/claudeai-modern-web-music-player/screenshot.png)

### Web 下载与飞牛音乐联动

- **直接落盘到下载目录**：在 Web 界面点击歌曲下载后，后端会直接把完整音频文件（如 `.mp3`、`.flac`，无需手动解压）保存到容器挂载的宿主机下载目录（`MUSICDL_DOWNLOAD_DIR/<平台>/<歌名> - <歌手>.<格式>`）。下载过程中使用 `.part` 临时文件，下载完成后自动重命名为正式音频文件。
- **自动更新飞牛音乐明细**：只要在飞牛 NAS 的 **飞牛音乐** 中将媒体库目录指向同一个 `MUSICDL_DOWNLOAD_DIR`（例如 `/vol1/1000/music/musicdl-downloads`），每次在 Web 端下载完新歌后，飞牛音乐就会自动识别新写入的音频文件并更新音乐明细与曲库，无需手动上传或二次整理。

## 项目结构

```text
musicdl/                                   musicdl 核心代码
examples/claudeai-modern-web-music-player/ Web GUI 与 Flask 后端
Dockerfile                                 镜像构建文件
docker-compose.yml                         本机构建和运行
docker-compose.registry.yml                从镜像仓库部署
.env.example                               环境变量示例
DEPLOY-FNOS.md                              飞牛 fnOS 部署说明
```

## 本地快速启动

环境要求：Docker Engine 和 Docker Compose。

```bash
git clone git@github.com:Alexhuihui/musicdl-web.git
cd musicdl-web
cp .env.example .env
docker compose up -d --build
```

浏览器打开：

```text
http://本机IP:5080
```

查看状态和日志：

```bash
docker compose ps
docker compose logs -f --tail=100
```

不用时停止：

```bash
docker compose down
```

下载文件默认保存在项目下的 `downloads/`。可以修改 `.env`：

```dotenv
MUSICDL_PORT=5080
MUSICDL_DOWNLOAD_DIR=./downloads
TZ=Asia/Shanghai
SEARCH_SIZE_PER_SOURCE=8
PER_SOURCE_TIMEOUT=35
```

## 构建 Docker 镜像

```bash
docker compose build
```

默认生成：

```text
musicdl-web:local
```

当前 Dockerfile 默认构建当前主机架构。在 `x86_64` 主机上生成
`linux/amd64` 镜像。

## 推送到阿里云旧版 ACR

先在 ACR 创建：

- 命名空间：`<your-namespace>`（替换为你在 ACR 创建的命名空间）
- 镜像仓库：`musicdl-web`

以下以杭州地域为例。其他地域请替换 ACR 域名。

```bash
export ACR_HOST='registry.cn-hangzhou.aliyuncs.com'
export ACR_IMAGE="${ACR_HOST}/<your-namespace>/musicdl-web:latest"

docker login --username='你的ACR登录名' "$ACR_HOST"
```

旧版 ACR 不支持新版 BuildKit 默认生成的 OCI provenance/attestation 清单，
构建时需要关闭 provenance 和 SBOM：

```bash
docker buildx build \
  --platform linux/amd64 \
  --provenance=false \
  --sbom=false \
  --load \
  -t "$ACR_IMAGE" \
  .

docker push "$ACR_IMAGE"
```

也可以给已经构建好的兼容镜像打标签：

```bash
docker tag musicdl-web:local "$ACR_IMAGE"
docker push "$ACR_IMAGE"
```

推送成功时会显示镜像摘要：

```text
latest: digest: sha256:...
```

如果出现下面的错误，说明正在推送包含 attestation 的旧构建结果，请使用上面的
`docker buildx build --provenance=false --sbom=false --load` 重新构建：

```text
unknown manifest class for application/vnd.oci.empty.v1+json
```

## 部署到飞牛 fnOS

### 1. 确认 CPU 架构

在 NAS 终端执行：

```bash
uname -m
```

- `x86_64`：使用 `linux/amd64`
- `aarch64` 或 `arm64`：需要构建 `linux/arm64` 镜像

### 2. 创建目录

示例：

```text
/vol1/1000/docker/musicdl
/vol1/1000/music/musicdl-downloads
```

实际路径以你的飞牛存储空间为准。

### 3. 准备 Compose 配置

将 `docker-compose.registry.yml` 和 `.env.example` 上传到第一个目录，并分别
改名为：

```text
docker-compose.yml
.env
```

修改 NAS 上的 `.env`：

```dotenv
MUSICDL_IMAGE=registry.cn-hangzhou.aliyuncs.com/<your-namespace>/musicdl-web:latest
MUSICDL_PORT=5080
MUSICDL_DOWNLOAD_DIR=/vol1/1000/music/musicdl-downloads
TZ=Asia/Shanghai
SEARCH_SIZE_PER_SOURCE=8
PER_SOURCE_TIMEOUT=35
```

### 4. 登录私有仓库并拉取镜像

通过 SSH 登录飞牛后执行：

```bash
sudo -i
docker login --username='你的ACR登录名' registry.cn-hangzhou.aliyuncs.com
cd /vol1/1000/docker/musicdl
docker compose pull
```

### 5. 启动

可以在飞牛的 `Docker → Compose → 新增项目` 中选择该配置目录，也可以在终端
执行：

```bash
cd /vol1/1000/docker/musicdl
docker compose up -d
```

浏览器打开：

```text
http://飞牛NAS的IP:5080
```

需要时启动，不用时停止：

```bash
docker compose up -d
docker compose down
```

更新 ACR 镜像后：

```bash
docker compose pull
docker compose up -d --force-recreate
```

更完整的 NAS 说明参见 [DEPLOY-FNOS.md](DEPLOY-FNOS.md)。

## 常见问题

### `pull access denied`

确认 NAS 已登录 ACR，登录域名和镜像域名完全相同，并确认
`<your-namespace>/musicdl-web` 仓库已经创建。

### 页面无法访问

检查容器和日志：

```bash
docker compose ps
docker compose logs --tail=100
```

确认 `MUSICDL_PORT` 没有被其他服务占用，且访问的是 NAS 局域网 IP。

### 某个平台搜索较慢

可以在 `.env` 中调整：

```dotenv
SEARCH_SIZE_PER_SOURCE=8
PER_SOURCE_TIMEOUT=35
```

## 安全提示与免责声明

- **网络与鉴权**：Web 界面默认无登录认证，建议仅在局域网或 NAS 内网自用；如确需公网访问，请在反向代理（Nginx / Caddy / 飞牛反代等）层增加访问认证。
- **版权声明**：本项目仅供个人学习、技术研究与自用体验，请尊重音乐版权及各平台服务条款，切勿用于任何商业用途或公开分发侵权内容。

## 上游项目与许可

本项目是在 [CharlesPikachu/musicdl](https://github.com/CharlesPikachu/musicdl)
基础上增加 Web/Docker/NAS 部署配置。上游代码遵循 **PolyForm Noncommercial 1.0.0**（非商业许可），版权和使用条件以仓库中的
[LICENSE](LICENSE) 为准。
