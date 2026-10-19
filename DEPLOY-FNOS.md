# 在飞牛 fnOS 上部署 musicdl Web 界面

本方案复用项目自带的 Web 界面，并把下载完成的文件写到 NAS 挂载目录。
容器设置为不自动重启，适合需要时手动启动。

## 本机快速运行

```bash
cp .env.example .env
docker compose build
docker compose up -d
```

浏览器打开 `http://本机IP:5080`。不用时停止：

```bash
docker compose down
```

下载文件保留在 `.env` 的 `MUSICDL_DOWNLOAD_DIR` 中。默认值是项目下的
`./downloads`。

## 构建并推送到私人镜像仓库

先从 ACR 控制台的“访问凭证”页面复制准确的公网登录域名，再把 `.env` 中的
`MUSICDL_IMAGE` 改成完整镜像名。旧版个人实例以杭州地域为例（将 `<your-namespace>` 替换为你的命名空间）：

```dotenv
MUSICDL_IMAGE=registry.cn-hangzhou.aliyuncs.com/<your-namespace>/musicdl-web:latest
```

登录后构建并推送：

```bash
docker login --username=你的镜像仓库登录名 registry.cn-hangzhou.aliyuncs.com
docker buildx build --platform linux/amd64 \
  --provenance=false --sbom=false --load \
  -t registry.cn-hangzhou.aliyuncs.com/<your-namespace>/musicdl-web:latest .
docker push registry.cn-hangzhou.aliyuncs.com/<your-namespace>/musicdl-web:latest
```

关闭 provenance 和 SBOM 是为了兼容不支持新 OCI attestation 清单的旧版 ACR。

不要把仓库密码写进 `.env` 或 Compose 文件。

## 在 fnOS 中运行仓库镜像

1. 在 NAS 上新建一个 Compose 项目目录。
2. 上传 `docker-compose.registry.yml` 和 `.env.example`，分别改名为
   `docker-compose.yml` 和 `.env`。
3. 把 `MUSICDL_IMAGE` 改成刚才推送的完整镜像名。
4. 把 `MUSICDL_DOWNLOAD_DIR` 改成 NAS 上保存音乐的绝对路径。
5. 在飞牛 Docker 管理器中从这个目录创建 Compose 项目并拉取镜像。
6. 启动后打开 `http://NAS-IP:5080`。

fnOS 上的 `.env` 示例：

```dotenv
MUSICDL_IMAGE=registry.cn-hangzhou.aliyuncs.com/<your-namespace>/musicdl-web:latest
MUSICDL_PORT=5080
MUSICDL_DOWNLOAD_DIR=/替换为/飞牛上的/音乐目录
TZ=Asia/Shanghai
SEARCH_SIZE_PER_SOURCE=8
PER_SOURCE_TIMEOUT=35
```

以后只需在飞牛 Docker 界面点“启动”和“停止”。即使删除容器，已下载文件也
仍保留在 `MUSICDL_DOWNLOAD_DIR`。

> **与飞牛音乐联动**：Web 端点击下载后，服务端会直接把最终音频文件（如 `.mp3` / `.flac`，无需手动解压）写入 `MUSICDL_DOWNLOAD_DIR/<平台>/` 目录。如果飞牛音乐的媒体库正好引用了该目录，下载完成后就会自动扫描并更新音乐列表。
>
> **安全提示**：Web 服务默认无登录鉴权，建议仅在局域网内使用；如需暴露到公网，请在反向代理层配置身份认证。

## NAS 的 CPU 架构不同怎么办

在 NAS 终端执行 `uname -m`：

- `x86_64` 对应 `linux/amd64`
- `aarch64` 或 `arm64` 对应 `linux/arm64`

从其他电脑构建指定架构镜像：

```bash
docker buildx build --platform linux/amd64 \
  -t registry.cn-hangzhou.aliyuncs.com/<your-namespace>/musicdl-web:latest \
  --push .
```

ARM64 NAS 把 `linux/amd64` 换成 `linux/arm64`。也可以同时指定两个平台，
构建一个多架构镜像。
