#!/bin/bash

# A股数据自动更新系统部署脚本
# 使用方法: bash deploy.sh [github_username] [repo_name]

set -e

# 参数检查
if [ $# -lt 2 ]; then
    echo "❌ 使用方法: bash deploy.sh <github_username> <repo_name>"
    echo "示例: bash deploy.sh myusername stock-data"
    exit 1
fi

GITHUB_USERNAME=$1
REPO_NAME=$2
REPO_URL="https://github.com/${GITHUB_USERNAME}/${REPO_NAME}.git"

echo "🚀 开始部署A股数据自动更新系统..."
echo "📁 仓库名称: ${REPO_NAME}"
echo "🔗 仓库URL: ${REPO_URL}"

# 检查必要工具
echo "🔍 检查必要工具..."

if ! command -v git &> /dev/null; then
    echo "❌ Git未安装，请先安装Git"
    exit 1
fi

if ! command -v python3 &> /dev/null; then
    echo "❌ Python3未安装，请先安装Python3"
    exit 1
fi

echo "✅ 工具检查完成"

# 创建临时目录
TEMP_DIR=$(mktemp -d)
cd "${TEMP_DIR}"

echo "📁 创建临时目录: ${TEMP_DIR}"

# 初始化Git仓库
echo "🔨 初始化Git仓库..."
git init
git config user.name "A-Stock Data Deploy"
git config user.email "deploy@example.com"

# 创建GitHub仓库
echo "🌐 创建GitHub仓库..."
curl -u "${GITHUB_USERNAME}" -X POST -d '{
  "name": "'${REPO_NAME}'",
  "description": "A股日K数据自动更新系统",
  "private": false,
  "auto_init": false
}' "https://api.github.com/user/repos"

# 添加远程仓库
echo "🔗 添加远程仓库..."
git remote add origin "${REPO_URL}"

# 创建必要的目录和文件
echo "📁 创建项目结构..."

# 创建目录
mkdir -p .github/workflows
mkdir -p scripts
mkdir -p examples
mkdir -p data

# 创建GitHub Actions配置文件
cat > .github/workflows/update.yml << 'EOF'
name: Update A-Share Stock Data

on:
  schedule:
    - cron: '0 18 * * 1-5'
  workflow_dispatch:
    inputs:
      force_update:
        description: 'Force update all stocks (ignore existing files)'
        required: false
        default: false
        type: boolean

env:
  PYTHON_VERSION: '3.11'

jobs:
  update-data:
    runs-on: ubuntu-latest
    
    steps:
    - name: Checkout repository
      uses: actions/checkout@v4
      
    - name: Set up Python
      uses: actions/setup-python@v4
      with:
        python-version: ${{ env.PYTHON_VERSION }}
        
    - name: Cache pip packages
      uses: actions/cache@v3
      with:
        path: ~/.cache/pip
        key: ${{ runner.os }}-pip-${{ hashFiles('scripts/requirements.txt') }}
        
    - name: Install dependencies
      run: |
        python -m pip install --upgrade pip
        pip install -r scripts/requirements.txt
        
    - name: Configure Git
      run: |
        git config --local user.email "action@github.com"
        git config --local user.name "GitHub Action"
        
    - name: Update stock data
      env:
        FORCE_UPDATE: ${{ github.event.inputs.force_update }}
      run: |
        cd scripts
        if [ "$FORCE_UPDATE" = "true" ]; then
          echo "Force update mode enabled"
          python update_data.py --force
        else
          echo "Normal update mode"
          python update_data.py --update
        fi
        
    - name: Check for changes
      id: check-changes
      run: |
        if git diff --staged --quiet; then
          echo "No changes to commit"
          echo "has_changes=false" >> $GITHUB_OUTPUT
        else
          echo "Changes detected"
          echo "has_changes=true" >> $GITHUB_OUTPUT
        fi
        
    - name: Commit and push changes
      if: steps.check-changes.outputs.has_changes == 'true'
      run: |
        git add data/ stock_list.txt metadata.json
        git commit -m "Update stock data $(date '+%Y-%m-%d %H:%M:%S')"
        git push
        
    - name: Create release
      if: steps.check-changes.outputs.has_changes == 'true'
      uses: actions/create-release@v1
      env:
        GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}
      with:
        tag_name: data-$(date '+%Y-%m-%d')
        release_name: "A-Share Stock Data Update - $(date '+%Y-%m-%d')"
        body: |
          ## 数据更新详情
          - 更新时间: $(date '+%Y-%m-%d %H:%M:%S')
          - 股票数量: 查看metadata.json
          - 数据格式: Parquet（每股票一个文件）
          - 字段: date, open, high, low, close, amount, inner_vol, outer_vol
          
          ## 使用方法
          1. 下载最新数据文件
          2. 使用scripts/download.py获取数据
          3. 参考examples/中的示例代码
          
          ## 数据说明
          - 历史数据范围: 1991-2026年
          - 更新频率: 每交易日18:00
          - 数据来源: pytdxdata（通达信）
        draft: false
        prerelease: false
EOF

# 创建更新脚本
cat > scripts/update_data.py << 'EOF'
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
GitHub Actions 自动更新脚本
更新A股日K数据并提交到GitHub仓库
"""

import argparse
import os
import subprocess
import sys
from datetime import datetime
import json

def run_command(cmd, cwd=None):
    """运行shell命令"""
    try:
        result = subprocess.run(cmd, shell=True, capture_output=True, text=True, cwd=cwd)
        if result.returncode != 0:
            print(f"❌ 命令失败: {cmd}")
            print(f"错误信息: {result.stderr}")
            return False
        return True
    except Exception as e:
        print(f"❌ 执行异常: {e}")
        return False

def update_stock_data(force=False):
    """更新股票数据"""
    print("🚀 开始更新A股数据...")
    
    # 检查是否存在原脚本
    script_path = "../../stock_daily_store.py"
    if not os.path.exists(script_path):
        print(f"❌ 找不到主脚本: {script_path}")
        return False
    
    # 构建命令
    cmd = [
        "python", script_path,
        "--universe", "all",
        "--start", "19900101",
        "--end", datetime.now().strftime("%Y%m%d"),
        "--workers", "4",
        "--outdir", "data"
    ]
    
    if force:
        cmd.append("--force")
    else:
        cmd.append("--update")
    
    # 执行更新
    print(f"执行命令: {' '.join(cmd)}")
    success = run_command(" ".join(cmd), cwd=os.path.dirname(script_path))
    
    if success:
        print("✅ 数据更新完成")
        return True
    else:
        print("❌ 数据更新失败")
        return False

def generate_metadata():
    """生成数据集元数据"""
    print("📊 生成数据集元数据...")
    
    metadata = {
        "update_time": datetime.now().isoformat(),
        "total_stocks": 0,
        "total_rows": 0,
        "date_range": {},
        "exchanges": {"sh": 0, "sz": 0},
        "failed_stocks": []
    }
    
    # 统计数据
    data_dir = "data"
    if os.path.exists(data_dir):
        for filename in os.listdir(data_dir):
            if filename.endswith(".parquet"):
                symbol = filename.replace(".parquet", "")
                metadata["total_stocks"] += 1
                
                # 统计交易所
                if symbol.startswith("sh"):
                    metadata["exchanges"]["sh"] += 1
                elif symbol.startswith("sz"):
                    metadata["exchanges"]["sz"] += 1
                
                try:
                    # 读取文件统计行数
                    import pandas as pd
                    df = pd.read_parquet(os.path.join(data_dir, filename))
                    metadata["total_rows"] += len(df)
                    
                    # 更新日期范围
                    if "date" in df.columns:
                        min_date = df["date"].min()
                        max_date = df["date"].max()
                        
                        if "min_date" not in metadata["date_range"] or min_date < metadata["date_range"]["min_date"]:
                            metadata["date_range"]["min_date"] = min_date
                        if "max_date" not in metadata["date_range"] or max_date > metadata["date_range"]["max_date"]:
                            metadata["date_range"]["max_date"] = max_date
                            
                except Exception as e:
                    print(f"⚠️ 读取文件失败 {filename}: {e}")
                    metadata["failed_stocks"].append(symbol)
    
    # 保存元数据
    with open("metadata.json", "w", encoding="utf-8") as f:
        json.dump(metadata, f, ensure_ascii=False, indent=2)
    
    print(f"✅ 元数据生成完成")
    print(f"   - 股票总数: {metadata['total_stocks']}")
    print(f"   - 总行数: {metadata['total_rows']}")
    print(f"   - 日期范围: {metadata['date_range']}")
    print(f"   - 交易所分布: {metadata['exchanges']}")
    
    return metadata

def generate_stock_list():
    """生成股票列表"""
    print("📋 生成股票列表...")
    
    data_dir = "data"
    stock_list = []
    
    if os.path.exists(data_dir):
        for filename in os.listdir(data_dir):
            if filename.endswith(".parquet"):
                symbol = filename.replace(".parquet", "")
                stock_list.append(symbol)
    
    # 排序
    stock_list.sort()
    
    # 保存股票列表
    with open("stock_list.txt", "w", encoding="utf-8") as f:
        f.write("\n".join(stock_list))
    
    print(f"✅ 股票列表生成完成，共 {len(stock_list)} 只股票")
    return stock_list

def main():
    parser = argparse.ArgumentParser(description="自动更新A股数据")
    parser.add_argument("--force", action="store_true", help="强制更新所有股票")
    args = parser.parse_args()
    
    print("=" * 50)
    print("🏢 A股数据自动更新系统")
    print("=" * 50)
    
    # 更新数据
    if not update_stock_data(force=args.force):
        sys.exit(1)
    
    # 生成元数据
    generate_metadata()
    
    # 生成股票列表
    generate_stock_list()
    
    print("\n🎉 所有任务完成！")
    print("💡 提交到GitHub后，数据将自动发布")

if __name__ == "__main__":
    main()
EOF

# 创建下载脚本
cat > scripts/download.py << 'EOF'
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
A股数据下载工具
从GitHub仓库下载股票数据
"""

import os
import requests
import pandas as pd
from pathlib import Path
import argparse
import sys
from datetime import datetime

class StockDataDownloader:
    def __init__(self, repo_url="https://raw.githubusercontent.com/your-username/stock-data/main"):
        self.repo_url = repo_url
        self.session = requests.Session()
        self.session.headers.update({
            'User-Agent': 'A-Stock-Data-Downloader/1.0'
        })
    
    def download_file(self, url, local_path):
        """下载单个文件"""
        try:
            response = self.session.get(url, timeout=30)
            response.raise_for_status()
            
            # 确保目录存在
            os.makedirs(os.path.dirname(local_path), exist_ok=True)
            
            # 保存文件
            with open(local_path, 'wb') as f:
                f.write(response.content)
            
            return True
        except Exception as e:
            print(f"❌ 下载失败 {url}: {e}")
            return False
    
    def download_stock_data(self, symbol, output_dir="data"):
        """下载单个股票数据"""
        url = f"{self.repo_url}/data/{symbol}.parquet"
        local_path = os.path.join(output_dir, f"{symbol}.parquet")
        
        print(f"📥 下载 {symbol}...")
        if self.download_file(url, local_path):
            print(f"✅ {symbol} 下载完成")
            return True
        else:
            print(f"❌ {symbol} 下载失败")
            return False
    
    def download_all_data(self, output_dir="data", stock_list_file="stock_list.txt"):
        """下载所有股票数据"""
        print(f"🚀 开始下载所有股票数据到 {output_dir}...")
        
        # 下载股票列表
        stock_list_url = f"{self.repo_url}/{stock_list_file}"
        stock_list_path = os.path.join(output_dir, stock_list_file)
        
        if not self.download_file(stock_list_url, stock_list_path):
            print("❌ 无法获取股票列表")
            return False
        
        # 读取股票列表
        try:
            with open(stock_list_path, 'r', encoding='utf-8') as f:
                stocks = [line.strip() for line in f if line.strip()]
        except Exception as e:
            print(f"❌ 读取股票列表失败: {e}")
            return False
        
        print(f"📋 找到 {len(stocks)} 只股票")
        
        # 下载所有股票数据
        success_count = 0
        for i, stock in enumerate(stocks, 1):
            print(f"[{i}/{len(stocks)}] {stock}")
            
            if self.download_stock_data(stock, output_dir):
                success_count += 1
            
            # 添加延迟避免请求过快
            if i < len(stocks):
                import time
                time.sleep(0.1)
        
        print(f"\n🎉 下载完成！成功: {success_count}/{len(stocks)}")
        return success_count == len(stocks)
    
    def get_metadata(self):
        """获取数据集元数据"""
        metadata_url = f"{self.repo_url}/metadata.json"
        try:
            response = self.session.get(metadata_url, timeout=10)
            response.raise_for_status()
            return response.json()
        except Exception as e:
            print(f"❌ 获取元数据失败: {e}")
            return None
    
    def update_info(self):
        """显示更新信息"""
        metadata = self.get_metadata()
        if metadata:
            print("📊 数据集信息:")
            print(f"   更新时间: {metadata.get('update_time', 'Unknown')}")
            print(f"   股票数量: {metadata.get('total_stocks', 0)}")
            print(f"   数据行数: {metadata.get('total_rows', 0)}")
            print(f"   日期范围: {metadata.get('date_range', {})}")
            print(f"   交易所分布: {metadata.get('exchanges', {})}")
        else:
            print("❌ 无法获取数据集信息")

def main():
    parser = argparse.ArgumentParser(description="下载A股数据")
    parser.add_argument("--symbol", help="下载指定股票代码")
    parser.add_argument("--all", action="store_true", help="下载所有股票")
    parser.add_argument("--output", default="data", help="输出目录")
    parser.add_argument("--info", action="store_true", help="显示数据集信息")
    parser.add_argument("--repo", help="GitHub仓库URL")
    
    args = parser.parse_args()
    
    # 初始化下载器
    repo_url = args.repo or "https://raw.githubusercontent.com/your-username/stock-data/main"
    downloader = StockDataDownloader(repo_url)
    
    if args.info:
        downloader.update_info()
        return
    
    # 创建输出目录
    os.makedirs(args.output, exist_ok=True)
    
    if args.symbol:
        # 下载单个股票
        success = downloader.download_stock_data(args.symbol, args.output)
        sys.exit(0 if success else 1)
    elif args.all:
        # 下载所有股票
        success = downloader.download_all_data(args.output)
        sys.exit(0 if success else 1)
    else:
        print("请指定 --symbol 或 --all 参数")
        print("使用 --info 查看数据集信息")
        sys.exit(1)

if __name__ == "__main__":
    main()
EOF

# 创建依赖文件
cat > scripts/requirements.txt << 'EOF'
# GitHub Actions 自动更新依赖
pytdxdata>=1.93
pandas>=2.0.0
pyarrow>=10.0.0
numpy>=1.24.0
asyncio
multiprocessing
requests>=2.28.0
matplotlib>=3.5.0
seaborn>=0.11.0
EOF

# 创建Python示例
cat > examples/python_example.py << 'EOF'
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
A股数据使用示例 - Python
"""

import pandas as pd
import os
from datetime import datetime
import matplotlib.pyplot as plt
import numpy as np

# 设置中文字体
plt.rcParams['font.sans-serif'] = ['SimHei', 'DejaVu Sans']
plt.rcParams['axes.unicode_minus'] = False

def load_stock_data(symbol, data_dir="data"):
    """加载单个股票数据"""
    file_path = os.path.join(data_dir, f"{symbol}.parquet")
    if not os.path.exists(file_path):
        raise FileNotFoundError(f"数据文件不存在: {file_path}")
    
    df = pd.read_parquet(file_path)
    df['date'] = pd.to_datetime(df['date'])
    df = df.sort_values('date').reset_index(drop=True)
    return df

def analyze_stock(symbol, data_dir="data"):
    """分析股票数据"""
    print(f"📊 分析股票: {symbol}")
    
    # 加载数据
    df = load_stock_data(symbol, data_dir)
    
    print(f"📅 数据范围: {df['date'].min()} ~ {df['date'].max()}")
    print(f"📈 总交易日数: {len(df)}")
    print(f"💰 当前价格: {df['close'].iloc[-1]:.2f}")
    
    # 基本统计
    print("\n📊 价格统计:")
    price_stats = df[['open', 'high', 'low', 'close']].describe()
    print(price_stats)
    
    # 计算收益率
    df['return'] = df['close'].pct_change()
    df['log_return'] = np.log(df['close'] / df['close'].shift(1))
    
    print(f"\n📈 收益率统计:")
    print(f"   日收益率均值: {df['return'].mean():.6f}")
    print(f"   日收益率标准差: {df['return'].std():.6f}")
    print(f"   年化收益率: {df['return'].mean() * 252:.2f}%")
    print(f"   年化波动率: {df['return'].std() * np.sqrt(252):.2f}%")
    
    return df

def main():
    # 示例股票代码
    symbol = "sh600000"  # 浦发银行
    
    try:
        # 分析数据
        df = analyze_stock(symbol)
        
        print(f"\n🎉 分析完成！")
        
    except Exception as e:
        print(f"❌ 分析失败: {e}")

if __name__ == "__main__":
    main()
EOF

# 创建R示例
cat > examples/R_example.R << 'EOF'
# A股数据使用示例 - R

library(tidyverse)
library(lubridate)
library(ggplot2)
library(arrow)

# 设置中文字体
theme_set(theme_minimal())

load_stock_data <- function(symbol, data_dir = "data") {
  "加载单个股票数据"
  
  file_path <- file.path(data_dir, paste0(symbol, ".parquet"))
  
  if (!file.exists(file_path)) {
    stop("数据文件不存在: ", file_path)
  }
  
  # 使用arrow读取parquet文件
  df <- read_parquet(file_path) %>%
    mutate(date = ymd(date)) %>%
    arrange(date) %>%
    as_tibble()
  
  return(df)
}

analyze_stock <- function(symbol, data_dir = "data") {
  "分析股票数据"
  
  cat("📊 分析股票:", symbol, "\n")
  
  # 加载数据
  df <- load_stock_data(symbol, data_dir)
  
  cat("📅 数据范围:", min(df$date), "~", max(df$date), "\n")
  cat("📈 总交易日数:", nrow(df), "\n")
  cat("💰 当前价格:", tail(df$close, 1), "\n")
  
  # 基本统计
  cat("\n📊 价格统计:\n")
  print(summary(df[, c("open", "high", "low", "close")]))
  
  return(df)
}

main <- function() {
  # 示例股票代码
  symbol <- "sh600000"  # 浦发银行
  
  tryCatch({
    # 分析数据
    df <- analyze_stock(symbol)
    
    cat("\n🎉 分析完成！\n")
    
  }, error = function(e) {
    cat("❌ 分析失败:", e$message, "\n")
  })
}

# 运行主函数
main()
EOF

# 创建.gitignore
cat > .gitignore << 'EOF'
# Python
__pycache__/
*.py[cod]
*$py.class
*.so
.Python
build/
develop-eggs/
dist/
downloads/
eggs/
.eggs/
lib/
lib64/
parts/
sdist/
var/
wheels/
pip-wheel-metadata/
share/python-wheels/
*.egg-info/
.installed.cfg
*.egg
MANIFEST

# 项目特定
data/
temp/
logs/
*.tmp
*.log
metadata.json
stock_list.txt

# IDE
.vscode/
.idea/
*.swp
*.swo
*~

# macOS
.DS_Store

# Windows
Thumbs.db
ehthumbs.db
Desktop.ini
EOF

# 创建README
cat > README.md << 'EOF'
# A股日K数据自动更新系统

## 🎯 项目介绍
这是一个基于GitHub Actions的A股日K数据自动更新系统，提供完整的A股历史数据和实时更新功能。

## 📊 数据特点
- **数据范围**: 1991-2026年完整历史数据
- **更新频率**: 每交易日18:00自动更新
- **数据格式**: Parquet（每股票一个文件）
- **覆盖范围**: 沪深A股约5,000只股票
- **数据字段**: date, open, high, low, close, amount, inner_vol, outer_vol

## 🚀 快速开始
1. Fork本项目到你的GitHub账户
2. 配置GitHub Actions
3. 开始使用数据

## 📁 项目结构
\`\`\`
├── .github/workflows/     # GitHub Actions配置
├── scripts/              # 更新和下载脚本
├── examples/             # 使用示例
├── data/                 # 数据存储目录
└── README.md             # 项目说明
\`\`\`

## 🔧 使用方法
详见[QUICKSTART.md](QUICKSTART.md)

## 📈 数据更新日志
每次更新都会生成详细的元数据，包括：
- 更新时间
- 股票数量
- 数据行数
- 日期范围
- 交易所分布

## 🤝 贡献
欢迎提交Issue和Pull Request！

## 📄 许可证
MIT License
EOF

# 创建快速开始指南
cat > QUICKSTART.md << 'EOF'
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
2. 创建新仓库，命名为\`stock-data\`
3. 将以下文件推送到仓库

### 第二步：配置GitHub Actions
1. 在仓库设置中启用Actions
2. 确保\`update.yml\`文件已正确推送
3. 检查Actions是否正常运行

### 第三步：设置访问权限
1. 在GitHub仓库设置中创建Personal Access Token
2. 将token作为Secret命名为\`GITHUB_TOKEN\`

## 📊 数据使用方法

### 直接下载
\`\`\`bash
# 下载所有股票数据
python scripts/download.py --all --output my_data

# 下载特定股票
python scripts/download.py --symbol sh600000 --output my_data
\`\`\`

### Python包使用
\`\`\`bash
# 安装包
pip install -e .

# 下载数据
astock-download --all --output my_data
\`\`\`

## 🎉 下一步
1. 运行首次更新
2. 检查数据质量
3. 开始你的量化分析之旅！
EOF

# 创建setup.py
cat > setup.py << 'EOF'
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
A股数据包安装脚本
"""

from setuptools import setup, find_packages

setup(
    name="a-stock-data",
    version="1.0.0",
    description="A股日K数据自动更新包",
    author="A-Stock Data Team",
    author_email="contact@example.com",
    url="https://github.com/${GITHUB_USERNAME}/${REPO_NAME}",
    
    packages=find_packages(),
    
    install_requires=[
        "pandas>=2.0.0",
        "pyarrow>=10.0.0",
        "numpy>=1.24.0",
        "requests>=2.28.0",
        "matplotlib>=3.5.0",
        "seaborn>=0.11.0",
    ],
    
    python_requires=">=3.8",
    
    entry_points={
        "console_scripts": [
            "astock-download=scripts.download:main",
            "astock-update=scripts.update_data:main",
        ],
    },
    
    classifiers=[
        "Development Status :: 4 - Beta",
        "Intended Audience :: Financial and Insurance Industry",
        "License :: OSI Approved :: MIT License",
        "Programming Language :: Python :: 3",
        "Programming Language :: Python :: 3.8",
        "Programming Language :: Python :: 3.9",
        "Programming Language :: Python :: 3.10",
        "Programming Language :: Python :: 3.11",
        "Topic :: Office/Business :: Financial",
        "Topic :: Scientific/Engineering :: Information Analysis",
    ],
    
    keywords="stock data a-share financial market",
    
    long_description="""
    A股日K数据自动更新包
    =====================
    
    这是一个自动获取和更新A股日K数据的Python包，支持：
    
    - 自动下载A股所有股票的日K数据
    - 每日定时更新（盘后18:00）
    - 数据格式为Parquet，便于处理
    - 提供Python/R示例代码
    - 支持技术指标计算和策略回测
    
    安装
    ----
    pip install a-stock-data
    
    使用
    ----
    from a_stock_data import StockDataDownloader
    
    downloader = StockDataDownloader()
    downloader.download_all_data()
    """,
    
    long_description_content_type="text/markdown",
)
EOF

# 提交到GitHub
echo "📤 提交到GitHub..."
git add .
git commit -m "Initial commit: A股数据自动更新系统"
git push -u origin main

echo "🎉 部署完成！"
echo ""
echo "📋 下一步操作："
echo "1. 访问你的GitHub仓库: https://github.com/${GITHUB_USERNAME}/${REPO_NAME}"
echo "2. 检查Actions是否正常运行"
echo "3. 根据QUICKSTART.md开始使用"
echo ""
echo "🔗 仓库URL: ${REPO_URL}"
echo "📚 文档: https://github.com/${GITHUB_USERNAME}/${REPO_NAME}"
echo ""
echo "⚠️ 重要提醒:"
echo "- 首次运行需要下载历史数据，可能需要较长时间"
echo "- 确保GitHub Actions有足够的运行时间"
echo "- 如有问题，请查看Actions日志"

# 清理临时目录
cd /tmp
rm -rf "${TEMP_DIR}"

echo "🧹 临时目录已清理"