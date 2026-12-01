# 🚀 快速开始指南

## 📋 系统概述

这是一个完整的A股日K数据自动更新系统，具有以下特点：

- ✅ **自动更新**: 每交易日18:00自动下载最新数据
- ✅ **版本控制**: 基于Git，支持历史版本回溯
- ✅ **多语言支持**: 提供Python/R示例代码
- ✅ **数据质量**: 包含异常检测和修复机制
- ✅ **完全免费**: 基于GitHub，无需额外费用

## 🎯 快速部署

### 第一步：创建GitHub仓库

1. 登录GitHub
2. 创建新仓库，命名为`stock-data`
3. 将以下文件推送到仓库：
   ```
   auto_update/
   ├── .github/workflows/
   │   └── update.yml         # GitHub Actions配置
   ├── scripts/
   │   ├── update_data.py    # 主更新脚本
   │   ├── download.py       # 数据下载脚本
   │   └── requirements.txt  # 依赖包列表
   ├── examples/
   │   ├── python_example.py # Python使用示例
   │   └── R_example.R       # R语言使用示例
   ├── setup.py             # 安装脚本
   ├── .gitignore           # Git忽略文件
   └── README.md            # 说明文档
   ```

### 第二步：配置GitHub Actions

1. 在仓库设置中启用Actions
2. 确保`update.yml`文件已正确推送
3. 检查Actions是否正常运行

### 第三步：设置访问权限

1. 在GitHub仓库设置中创建Personal Access Token
2. 将token作为Secret命名为`GITHUB_TOKEN`
3. 或者使用默认的GITHUB_TOKEN（Actions自动提供）

## 📊 数据使用方法

### 方法一：直接下载

```bash
# 下载所有股票数据
python scripts/download.py --all --output my_data

# 下载特定股票
python scripts/download.py --symbol sh600000 --output my_data

# 查看数据集信息
python scripts/download.py --info
```

### 方法二：作为Python包使用

```bash
# 安装包
pip install -e .

# 下载数据
astock-download --all --output my_data

# 运行示例
python examples/python_example.py
```

### 方法三：R语言使用

```r
# 安装依赖
install.packages(c("tidyverse", "lubridate", "arrow", "PerformanceAnalytics"))

# 运行示例
source("examples/R_example.R")
```

## 📈 数据更新日志

系统会自动记录每次更新的详细信息：

- 更新时间
- 股票数量
- 数据行数
- 日期范围
- 交易所分布

更新记录会保存在`metadata.json`文件中。

## 🔧 自定义配置

### 修改更新时间

编辑`.github/workflows/update.yml`文件中的cron表达式：

```yaml
schedule:
  - cron: '0 18 * * 1-5'  # 每周一到五18:00
```

### 添加自定义股票池

修改`scripts/update_data.py`中的股票获取逻辑：

```python
# 添加自定义股票列表
custom_stocks = ["sh600000", "sz000001"]
```

### 自定义数据处理

在`scripts/update_data.py`中添加数据清洗逻辑：

```python
def clean_data(df):
    """自定义数据清洗"""
    # 添加你的清洗逻辑
    return df
```

## 🎨 数据可视化

系统提供了完整的可视化示例：

```python
# Python可视化示例
python examples/python_example.py

# R语言可视化示例
Rscript examples/R_example.R
```

## 🚨 故障排除

### 常见问题

1. **Actions运行失败**
   - 检查Python依赖是否正确安装
   - 确认GitHub Token权限
   - 查看详细的错误日志

2. **数据下载失败**
   - 检查网络连接
   - 确认仓库URL正确
   - 验证文件是否存在

3. **数据格式问题**
   - 使用`scripts/verify_data.py`检查数据完整性
   - 参考异常处理机制

### 联系支持

如果遇到问题，请：
1. 查看GitHub Actions日志
2. 检查Issues页面
3. 创建新的Issue描述问题

## 📚 相关文档

- [详细文档](README.md)
- [API文档](docs/api.md)
- [示例代码](examples/)
- [更新日志](CHANGELOG.md)

## 🎉 下一步

1. 运行首次更新
2. 检查数据质量
3. 开始你的量化分析之旅！

---

**注意**: 首次运行需要下载历史数据，可能需要较长时间。后续更新只需下载新增数据，速度很快。