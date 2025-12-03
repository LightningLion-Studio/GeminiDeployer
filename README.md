# Gemini Deployer
在iOS设备上本地部署Gemini生成的前端项目

## 使用方法

- 把Gemini生成的前端项目下载下来
- 运行npm run build
- 选中dist文件夹（整个文件夹，不是文件夹里的内容），打压缩包，重命名为dist.zip
- 把dist.zip发到手机上
- 在手机上安装这个项目（Gemini Deployer）
- 点击右上角加号选择dist.zip
- 在网站列表里出现新的网站
- 点击“启动“，然后点击“浏览“
- ✓正常使用

## 原理

在iOS App启动一个本地服务器，把网站文件夹挂在上去，然后访问localhost+对应的端口号去访问这个网站。

## ToDo

欢迎提PR

- [ ] 使用SwiftData（而不是简单的UserDefaults）以便数据格式（数据模型架构）的升级、迁移。

- [ ] 为每个网站分配唯一的端口号，以便网站的LocalStorage可以正常工作。（localhost的每一个端口有各自的LocalStorage）

- [ ] 后台运行支持