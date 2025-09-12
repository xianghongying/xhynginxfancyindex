# 阶段1：构建环境准备
FROM debian:bookworm-slim AS builder

# 创建并设置清华源
RUN echo "deb http://mirrors.tuna.tsinghua.edu.cn/debian/ bookworm main contrib non-free" > /etc/apt/sources.list && \
    echo "deb http://mirrors.tuna.tsinghua.edu.cn/debian/ bookworm-updates main contrib non-free" >> /etc/apt/sources.list && \
    echo "deb http://mirrors.tuna.tsinghua.edu.cn/debian-security/ bookworm-security main contrib non-free" >> /etc/apt/sources.list

# 设置编译环境变量
ARG NGINX_VERSION=1.29.1
ARG FANCYINDEX_VERSION=0.5.2
ARG PCRE_VERSION=8.45
ARG ZLIB_VERSION=1.3.1
ARG OPENSSL_VERSION=3.5.2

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
    wget http://down.linuxsb.com/mytmp/ngx-fancyindex-${FANCYINDEX_VERSION}.tar.xz -O ngx-fancyindex.tar.gz && \
    tar -Jxvf ngx-fancyindex.tar.gz && \
    wget http://down.linuxsb.com/software/pcre-${PCRE_VERSION}.tar.gz && \
    tar -zxvf pcre-${PCRE_VERSION}.tar.gz && \
    wget http://down.linuxsb.com/software/zlib-${ZLIB_VERSION}.tar.gz && \
    tar -zxvf zlib-${ZLIB_VERSION}.tar.gz && \
    wget http://down.linuxsb.com/software/openssl-${OPENSSL_VERSION}.tar.gz && \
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
    --with-pcre=/usr/src/pcre-${PCRE_VERSION} \
    --with-pcre-jit \
    --with-zlib=/usr/src/zlib-${ZLIB_VERSION} \
    --with-openssl=/usr/src/openssl-${OPENSSL_VERSION} \
    --with-openssl-opt=no-nextprotoneg \
    --add-module=/usr/src/ngx-fancyindex-${FANCYINDEX_VERSION}

# 显式创建所有目录结构
RUN mkdir -p /var/log/nginx/ \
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
FROM debian:bookworm-slim

# 创建并设置清华源（使用更稳定的阿里云源可选）
RUN echo "deb http://mirrors.aliyun.com/debian/ bookworm main contrib non-free" > /etc/apt/sources.list && \
    echo "deb http://mirrors.aliyun.com/debian/ bookworm-updates main contrib non-free" >> /etc/apt/sources.list && \
    echo "deb http://mirrors.aliyun.com/debian-security/ bookworm-security main contrib non-free" >> /etc/apt/sources.list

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

# 自定义配置
COPY nginx.conf /etc/nginx/nginx.conf

# 设置启动命令
CMD ["nginx", "-g", "daemon off;"]

# 暴露端口
EXPOSE 80
