## 插件介绍
### fancyindex插件
该插件是一个可以做Nginx目录美化的插件，且已得到官方支持。

## 插件安装
### 下载插件

```shell
root@nginx:~# wget https://github.com/aperezdc/ngx-fancyindex/releases/download/v0.5.2/ngx-fancyindex-0.5.2.tar.xz
root@nginx:~# tar -Jxvf ngx-fancyindex-0.5.2.tar.xz
```

### 安装Nginx
将Nginx以编译的方式进行安装，并将fancyindex模块编译进去即可。

```shell
root@nginx:~# https://nginx.org/download/nginx-1.31.3.tar.gz
root@nginx:~# tar -zxvf nginx-1.31.3.tar.gz
root@nginx:~# mv ngx-fancyindex-0.5.2 nginx-1.31.3/ngx-fancyindex

root@nginx:~# apt install -y autoconf build-essential git libtool libpcre3 libssl-dev libpcre3-dev zlib1g-dev

root@nginx:~# cd nginx-1.31.3
./configure \
    --prefix=/usr/local/nginx \
    --sbin-path=/usr/local/sbin/nginx \
    --modules-path=/usr/local/nginx/modules \
    --conf-path=/etc/nginx/nginx.conf \
    --error-log-path=/var/log/nginx/error.log \
    --http-log-path=/var/log/nginx/access.log \
    --pid-path=/run/nginx.pid \
    --lock-path=/run/nginx.lock \
    --user=nginx \
    --group=nginx \
    --http-client-body-temp-path=/var/cache/nginx/client_temp \
    --http-proxy-temp-path=/var/cache/nginx/proxy_temp \
    --http-fastcgi-temp-path=/var/cache/nginx/fastcgi_temp \
    --http-uwsgi-temp-path=/var/cache/nginx/uwsgi_temp \
    --http-scgi-temp-path=/var/cache/nginx/scgi_temp \
    --with-pcre \
    --with-pcre-jit \
    --with-threads \
    --with-file-aio \
    --with-http_ssl_module \
    --with-http_v2_module \
    --with-http_realip_module \
    --with-http_addition_module \
    --with-http_gzip_static_module \
    --with-http_sub_module \
    --with-http_flv_module \
    --with-http_mp4_module \
    --with-http_gunzip_module \
    --with-stream \
    --add-module=./ngx-fancyindex

make -j$(nproc) && make install

[root@nginx ~]# cat > /usr/lib/systemd/system/nginx.service <<'EOF'
[Unit]
Description=nginx - high performance web server
Documentation=http://nginx.org/en/docs/
After=network-online.target remote-fs.target nss-lookup.target
Wants=network-online.target

[Service]
Type=forking
PIDFile=/var/run/nginx.pid
ExecStart=/usr/local/sbin/nginx -c /etc/nginx/nginx.conf
ExecReload=/bin/kill -s HUP $MAINPID
ExecStop=/bin/kill -s TERM $MAINPID

[Install]
WantedBy=multi-user.target
EOF

[root@nginx ~]# systemctl daemon-reload
[root@nginx ~]# systemctl start nginx.service           #启动服务
[root@nginx ~]# systemctl enable nginx.service          #开机启动
```

### 最简代码
在不安装美化主题的情况下，也可开启插件基本支持的功能，如下为示例：

```shell
location ^~/data{
   alias /www/wwwroot/www.test.com/download;            # 映射地址
   fancyindex on;                                       # 启用fancyindex
   fancyindex_exact_size off;                           # 不显示精确大小
   fancyindex_time_format "%Y-%m-%d %H:%M";             # 文件日期
   fancyindex_localtime on;                             # 使用用户本地时间
}
```

### 下载主题
fancyindex插件安装后，可下载多个fancyindex的主题，常用的有如下几个：
+ Nginx-Fancyindex-Theme
+ nginx-fancyindex-flat-theme

本实验将两个主题均下载，但使用flat-theme。  

```shell
root@nginx:~# git clone https://github.com/Naereen/Nginx-Fancyindex-Theme
root@nginx:~# wget https://github.com/alehaa/nginx-fancyindex-flat-theme/releases/download/v1.2/nginx-fancyindex-flat-theme-1.2.tar.gz

root@nginx:~# mv Nginx-Fancyindex-Theme/ /data/download/fancyindex-theme/       #将主题放到一个统一的路径
root@nginx:~# mv flat-theme/ /data/download/fancyindex-theme/                   #flat也放到该路径下
```

### 配置主题
flat-theme其中样式资源URL使用cdn或者外部链接，有时候无法下载，可参考如下将资源下载哦本地。

参考：<a href="https://baijiahao.baidu.com/s?id=1783272605829934808&wfr=spider&for=pc" target="_blank">通过nginx-fancyindex-flat-theme主题美化Nginx静态文件服务器</a>

如下将/data/download/设置为文件主目录，同时开启FancyIndex，使用flat-theme主题。

```shell
root@nginx:~# cat /etc/nginx/conf.d/xz.conf 
# /etc/nginx/conf.d/xz.conf
server {
    listen 80;
    server_name xz.linuxsb.com;
    
    root /data/download/;
    autoindex off;
    
    # ===== FancyIndex核心配置 =====
    fancyindex on;
    fancyindex_localtime on;
    fancyindex_exact_size off;
    fancyindex_show_path off;
    fancyindex_time_format "%Y-%m-%d %H:%M:%S";
    fancyindex_name_length 255;
    
    # 正确指向light-theme(已修改为flat-theme)
    fancyindex_header "/fancyindex-theme/flat-theme/header.html";
    fancyindex_footer "/fancyindex-theme/flat-theme/footer.html";
    fancyindex_ignore "fancyindex-theme|lost+found|\.(git|svn)";
    
    # ===== 文件下载优化 =====
    location ~* \.(txt|doc|pdf|rar|gz|zip|docx|exe|xlsx|ppt|pptx|conf|repo|iso|img)$ {
        add_header Content-Disposition 'attachment;';
        
        # 大文件传输优化
        sendfile on;
        tcp_nopush on;
    }
    
    # ===== 主题文件处理 =====
    location ^~ /theme {
        alias /data/download/fancyindex-theme/flat-theme;
        access_log off;
        
        # 允许所有用户访问主题资源
        allow all;
        
        # 缓存设置
        expires 1d;
    }
    
    # ===== 基本安全设置 =====
    location ~ /\. {
        deny all;
        access_log off;
    }
}

root@nginx:~# systemctl restart nginx.service
```

浏览器访问进行测试。

### 其他事项
本实验基于flat-theme做了细节调整，调整了原主题的footer.html，调整后的效果参考：<a href="https://down.linuxsb.com/" target="_blank">ITer中国人下载站点</a>

### 容器化改造
*   获取文件
容器化改造需要基于Nginx源码进行重编译，重编译文件直接参考 dockerfile ,然后运行如下命令：

```shell
git clone https://github.com/xianghongying/xhynginxfancyindex.git
cd xhynginxfancyindex
```

*   构建镜像

```shell
docker buildx build \
    --platform linux/amd64,linux/arm64 \
    --cache-from=type=local,src=/root/.buildx-cache \
    --cache-to=type=local,dest=/root/.buildx-cache,mode=max \
    -t registry.cn-hangzhou.aliyuncs.com/xhyimages/xhynginx:1.31.3-fancyindex \
    --push .
```

+ 容器部署
使用docker compose进行部署：
```shell
docker compose up -d
```
