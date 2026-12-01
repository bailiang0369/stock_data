# A股日K数据自动更新系统

## 🎯 目标
实现类似GitHub的自动更新机制，每天自动下载A股最新数据，并提供方便的数据获取方式。

## 📊 数据现状
- **股票数量**: 5,220只（沪深A股）
- **历史数据**: 1991-2026年，1,682.9万行
- **更新频率**: 每日盘后18:00自动更新
- **数据格式**: Parquet（每股票一个文件）

## 🚀 推荐方案

### 方案1：GitHub + GitHub Actions（推荐）
**优势**: 免费、稳定、易于使用、版本控制、社区友好

**实现方式**:
1. 创建GitHub仓库存储数据
2. 使用GitHub Actions定时更新
3. 通过GitHub Releases或直接下载提供数据
4. 提供Python/R/SQL等加载脚本

### 方案2：Kaggle + Kaggle Notebooks
**优势**: 机器学习友好、内置数据处理、API支持好

**实现方式**:
1. 创建Kaggle数据集
2. 使用Kaggle Notebooks定时更新
3. 通过Kaggle API获取数据
4. 集成到Jupyter环境

## 🛠️ GitHub实施方案

### 1. 仓库结构
```
stock-data/
├── data/                    # 数据文件
│   ├── sh000001.parquet
│   ├── sz000001.parquet
│   └── ...
├── scripts/                 # 更新脚本
│   ├── update_data.py      # 主更新脚本
│   ├── requirements.txt    # 依赖包
│   └── download.sh         # 下载脚本
├── README.md               # 说明文档
├── .github/workflows/      # GitHub Actions
│   └── update.yml          # 定时更新任务
└── examples/               # 使用示例
    ├── python_example.py
    └── R_example.R
```

### 2. GitHub Actions配置
```yaml
name: Update A-Share Data
on:
  schedule:
    - cron: '0 18 * * 1-5'  # 每周一到五18:00
  workflow_dispatch:

jobs:
  update:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Setup Python
        uses: actions/setup-python@v4
        with:
          python-version: '3.11'
      - name: Install dependencies
        run: pip install -r scripts/requirements.txt
      - name: Update data
        run: python scripts/update_data.py
      - name: Commit and push
        run: |
          git config --local user.email "action@github.com"
          git config --local user.name "GitHub Action"
          git add data/
          git diff --staged --quiet || git commit -m "Update stock data $(date '+%Y-%m-%d')"
          git push
```

### 3. 数据获取脚本
```python
# scripts/download.py
import requests
import os
from pathlib import Path

def download_stock_data(symbol, output_dir="data"):
    """下载单个股票数据"""
    url = f"https://raw.githubusercontent.com/your-username/stock-data/main/data/{symbol}.parquet"
    response = requests.get(url)
    
    if response.status_code == 200:
        os.makedirs(output_dir, exist_ok=True)
        with open(f"{output_dir}/{symbol}.parquet", "wb") as f:
            f.write(response.content)
        return True
    return False

def download_all_data(output_dir="data"):
    """下载所有股票数据"""
    # 获取股票列表
    stock_list_url = "https://raw.githubusercontent.com/your-username/stock-data/main/stock_list.txt"
    response = requests.get(stock_list_url)
    
    if response.status_code == 200:
        stocks = response.text.strip().split('\n')
        for stock in stocks:
            if download_stock_data(stock, output_dir):
                print(f"✅ {stock}")
            else:
                print(f"❌ {stock}")
```

## 📈 Kaggle实施方案

### 1. 数据集结构
```
A-Share Daily Stock Data/
├── data/
│   ├── all_stocks.parquet    # 合并后的数据
│   ├── stock_list.csv       # 股票列表
│   └── metadata.json        # 数据集信息
└── notebooks/
    └── update_data.ipynb    # 更新notebook
```

### 2. 更新Notebook
```python
# Kaggle Notebook更新代码
import pandas as pd
from kaggle.api import KaggleApi

def update_kaggle_dataset():
    # 下载最新数据
    !python /path/to/stock_daily_store.py --universe all --update --workers 4
    
    # 合并数据
    all_data = []
    for file in os.listdir("data"):
        if file.endswith(".parquet"):
            df = pd.read_parquet(f"data/{file}")
            df["symbol"] = file.replace(".parquet", "")
            all_data.append(df)
    
    combined = pd.concat(all_data, ignore_index=True)
    combined.to_parquet("data/all_stocks.parquet", index=False)
    
    # 上传到Kaggle
    api = KaggleApi()
    api.authenticate()
    api.dataset_create_version(
        f"data/all_stocks.parquet",
        f"Update for {pd.Timestamp.now().strftime('%Y-%m-%d')}"
    )
```

## 💡 使用建议

### 对于个人用户
**推荐GitHub方案**:
- 免费且稳定
- 版本控制便于回滚
- 可以私有仓库
- 支持自定义更新时间

### 对于团队/研究机构
**推荐Kaggle方案**:
- 更好的数据管理
- 内置数据处理环境
- API支持完善
- 社区资源丰富

### 对于生产环境
**混合方案**:
- GitHub存储源数据
- Kaggle提供数据API
- 自建缓存服务

## 🔧 快速开始

### GitHub方案
1. Fork这个仓库
2. 配置GitHub Actions
3. 设置访问令牌
4. 定时运行更新

### Kaggle方案
1. 创建Kaggle数据集
2. 创建更新Notebook
3. 设置定时运行
4. 配置API访问

## 📊 数据更新日志
- **2026-12-01**: 初始版本，5,220只股票，1,682.9万行数据
- **更新频率**: 每交易日18:00
- **数据范围**: 1991-2026年完整历史

## 🤝 贡献
欢迎提交Issue和Pull Request来改进这个项目！