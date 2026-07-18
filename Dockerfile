# 阶段1：构建环境准备
FROM docker.1ms.run/debian:bookworm-slim AS builder

# 创建并设置 https 清华源
RUN cat > /etc/apt/sources.list.d/debian.sources << 'EOF'
Types: deb
URIs: http://mirrors.tuna.tsinghua.edu.cn/debian
Suites: bookworm bookworm-updates
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg

Types: deb
URIs: http://mirrors.tuna.tsinghua.edu.cn/debian-security
Suites: bookworm-security
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg
EOF

RUN apt-get update && \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends ca-certificates && \
    rm -rf /var/lib/apt/lists/*

# 切回 HTTPS 清华源，装正式依赖
RUN cat > /etc/apt/sources.list.d/debian.sources << 'EOF'
Types: deb
URIs: https://mirrors.tuna.tsinghua.edu.cn/debian
Suites: bookworm bookworm-updates
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg

Types: deb
URIs: https://mirrors.tuna.tsinghua.edu.cn/debian-security
Suites: bookworm-security
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg
EOF

# 设置编译环境变量
ARG NGINX_VERSION=1.31.3
ARG FANCYINDEX_VERSION=0.6.0
ARG PCRE2_VERSION=10.47
ARG ZLIB_VERSION=1.3.2
ARG OPENSSL_VERSION=4.0.1

# 安装编译依赖
RUN apt-get update && \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    build-essential \
    git \
    wget \
    libpcre3-dev \
    zlib1g-dev \
    libxslt1-dev \
    libgd-dev \
    libgeoip-dev \
    libperl-dev \
    libmaxminddb-dev \
    ca-certificates && \
    rm -rf /var/lib/apt/lists/*

# 下载所有源码
WORKDIR /usr/src
RUN wget https://mirrors.huaweicloud.com/nginx/nginx-${NGINX_VERSION}.tar.gz && \
    tar -zxvf nginx-${NGINX_VERSION}.tar.gz && \
    wget https://gh.linuxsb.com/github.com/aperezdc/ngx-fancyindex/releases/download/v${FANCYINDEX_VERSION}/ngx-fancyindex-${FANCYINDEX_VERSION}.tar.xz -O ngx-fancyindex.tar.xz && \
    tar -Jxvf ngx-fancyindex.tar.xz && \
    wget https://gh.linuxsb.com/github.com/PCRE2Project/pcre2/releases/download/pcre2-${PCRE2_VERSION}/pcre2-${PCRE2_VERSION}.tar.gz && \
    tar -zxvf pcre2-${PCRE2_VERSION}.tar.gz && \
    wget https://gh.linuxsb.com/github.com/madler/zlib/releases/download/v${ZLIB_VERSION}/zlib-${ZLIB_VERSION}.tar.gz && \
    tar -zxvf zlib-${ZLIB_VERSION}.tar.gz && \
    wget https://gh.linuxsb.com/github.com/openssl/openssl/releases/download/openssl-${OPENSSL_VERSION}/openssl-${OPENSSL_VERSION}.tar.gz && \
    tar -zxvf openssl-${OPENSSL_VERSION}.tar.gz

# 配置编译选项（包含FancyIndex模块）
WORKDIR /usr/src/nginx-${NGINX_VERSION}
RUN mkdir -p /var/cache/nginx /var/log/nginx/ && \
    ./configure \
    --prefix=/etc/nginx \
    --sbin-path=/usr/sbin/nginx \
    --modules-path=/usr/lib/nginx/modules \
    --conf-path=/etc/nginx/nginx.conf \
    --error-log-path=/var/log/nginx/error.log \
    --http-log-path=/var/log/nginx/access.log \
    --pid-path=/var/run/nginx.pid \
    --lock-path=/var/run/nginx.lock \
    --http-client-body-temp-path=/var/cache/nginx/client_temp \
    --http-proxy-temp-path=/var/cache/nginx/proxy_temp \
    --http-fastcgi-temp-path=/var/cache/nginx/fastcgi_temp \
    --http-uwsgi-temp-path=/var/cache/nginx/uwsgi_temp \
    --http-scgi-temp-path=/var/cache/nginx/scgi_temp \
    --user=nginx \
    --group=nginx \
    --with-compat \
    --with-file-aio \
    --with-threads \
    --with-http_addition_module \
    --with-http_auth_request_module \
    --with-http_dav_module \
    --with-http_flv_module \
    --with-http_gunzip_module \
    --with-http_gzip_static_module \
    --with-http_mp4_module \
    --with-http_random_index_module \
    --with-http_realip_module \
    --with-http_secure_link_module \
    --with-http_slice_module \
    --with-http_ssl_module \
    --with-http_stub_status_module \
    --with-http_sub_module \
    --with-http_v2_module \
    --with-mail \
    --with-mail_ssl_module \
    --with-stream \
    --with-stream_realip_module \
    --with-stream_ssl_module \
    --with-stream_ssl_preread_module \
    --with-pcre=/usr/src/pcre2-${PCRE2_VERSION} \
    --with-pcre-jit \
    --with-zlib=/usr/src/zlib-${ZLIB_VERSION} \
    --with-openssl=/usr/src/openssl-${OPENSSL_VERSION} \
    --with-openssl-opt=no-nextprotoneg \
    --add-module=/usr/src/ngx-fancyindex-${FANCYINDEX_VERSION}

# 显式创建所有目录结构
RUN mkdir -p /var/log/nginx/ && \
    mkdir -p /usr/lib/nginx/modules && \
    mkdir -p /var/cache/nginx && \
    mkdir -p /var/cache/nginx/client_temp && \
    mkdir -p /var/cache/nginx/proxy_temp && \
    mkdir -p /var/cache/nginx/fastcgi_temp && \
    mkdir -p /var/cache/nginx/uwsgi_temp && \
    mkdir -p /var/cache/nginx/scgi_temp && \
    touch /var/log/nginx/access.log /var/log/nginx/error.log

# 编译安装
RUN make -j$(nproc) && make install

# 阶段2：创建最小化运行时镜像
FROM docker.1ms.run/debian:bookworm-slim

# 创建并设置 https 清华源
RUN cat > /etc/apt/sources.list.d/debian.sources << 'EOF'
Types: deb
URIs: http://mirrors.tuna.tsinghua.edu.cn/debian
Suites: bookworm bookworm-updates
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg

Types: deb
URIs: http://mirrors.tuna.tsinghua.edu.cn/debian-security
Suites: bookworm-security
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg
EOF

RUN apt-get update && \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends ca-certificates && \
    rm -rf /var/lib/apt/lists/*

# 切回 HTTPS 清华源，装正式依赖
RUN cat > /etc/apt/sources.list.d/debian.sources << 'EOF'
Types: deb
URIs: https://mirrors.tuna.tsinghua.edu.cn/debian
Suites: bookworm bookworm-updates
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg

Types: deb
URIs: https://mirrors.tuna.tsinghua.edu.cn/debian-security
Suites: bookworm-security
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg
EOF

# 安装运行时依赖
RUN apt-get update && \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    libpcre3 \
    zlib1g \
    libssl3 \
    libxml2 \
    libxslt1.1 \
    libgd3 \
    libgeoip1 \
    perl \
    libmaxminddb0 \
    ca-certificates && \
    rm -rf /var/lib/apt/lists/* && \
    groupadd -r nginx && \
    useradd -r -g nginx -s /sbin/nologin nginx

# 从构建阶段复制文件
COPY --from=builder /etc/nginx /etc/nginx
COPY --from=builder /usr/sbin/nginx /usr/sbin/nginx
COPY --from=builder /usr/lib/nginx/modules /usr/lib/nginx/modules
COPY --from=builder /var/cache/nginx /var/cache/nginx

# 创建必要的目录
RUN mkdir -p /var/log/nginx/ && \
    chown -R nginx:nginx /var/log/nginx /var/cache/nginx

# 配置环境信息
COPY ./my_Bashrc_Diy01_v1 /etc/profile.d/custom_bash.sh
COPY ./my_Vimrc_Diy01_v2 /root/.vimrc
RUN chmod 644 /etc/profile.d/custom_bash.sh \
    && chmod 644 /root/.vimrc

# 自定义配置
COPY nginx.conf /etc/nginx/nginx.conf

# 设置启动命令
CMD ["nginx", "-g", "daemon off;"]

# 暴露端口
EXPOSE 80
EXPOSE 443
