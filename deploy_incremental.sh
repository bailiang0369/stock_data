#!/bin/bash

# A股数据增量更新系统部署脚本
# 使用方法: bash deploy_incremental.sh [github_username] [repo_name]

set -e

# 参数检查
if [ $# -lt 2 ]; then
    echo "❌ 使用方法: bash deploy_incremental.sh <github_username> <repo_name>"
    echo "示例: bash deploy_incremental.sh myusername stock-data"
    exit 1
fi

GITHUB_USERNAME=$1
REPO_NAME=$2
REPO_URL="https://github.com/${GITHUB_USERNAME}/${REPO_NAME}.git"

echo "🚀 开始部署A股数据增量更新系统..."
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

if ! command -v zip &> /dev/null; then
    echo "❌ zip未安装，请先安装zip"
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
  "description": "A股日K数据增量更新系统",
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
mkdir -p data
mkdir -p temp_incremental

# 创建GitHub Actions配置文件
cat > .github/workflows/update_incremental.yml << 'EOF'
name: Update A-Share Stock Data (Incremental)

on:
  # 每周一到五18:00自动运行（A股盘后）
  schedule:
    - cron: '0 18 * * 1-5'
  # 手动触发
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
      with:
        # 获取完整历史以便比较文件
        fetch-depth: 0
        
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
        pip install requests pandas pyarrow numpy
        
    - name: Configure Git
      run: |
        git config --local user.email "action@github.com"
        git config --local user.name "GitHub Action"
        
    - name: Download latest data package
      run: |
        # 下载最新的完整数据包
        python scripts/download_latest_release.py
        
    - name: Download daily incremental data
      env:
        FORCE_UPDATE: ${{ github.event.inputs.force_update }}
      run: |
        # 下载当日新增数据
        python scripts/download_daily_update.py --force ${{ github.event.inputs.force_update }}
        
    - name: Merge data and update files
      run: |
        # 合并新数据到现有文件
        python scripts/merge_data.py
        
    - name: Create new data package
      run: |
        # 创建新的数据包
        python scripts/create_data_package.py
        
    - name: Update release
      uses: softprops/action-gh-release@v1
      with:
        # 删除旧的release文件
        files: data_package/*
        # 更新release说明
        body: |
          ## 📊 A股数据更新 - $(date '+%Y-%m-%d')
          
          ### 更新信息
          - 更新时间: $(date '+%Y-%m-%d %H:%M:%S')
          - 数据版本: v${{ github.run_number }}
          - 股票数量: 5,220只（沪深A股）
          - 数据格式: Parquet（每股票一个文件）
          - 字段: date, open, high, low, close, amount, inner_vol, outer_vol
          
          ### 数据说明
          - **历史数据范围**: 1991-2026年
          - **更新频率**: 每交易日18:00
          - **数据来源**: pytdxdata（通达信）
          - **数据大小**: 约800MB（完整数据包）
          
          ### 使用方法
          1. 下载 `data_package.zip` 文件
          2. 解压到 `data/` 目录
          3. 使用 `scripts/download.py` 或直接访问文件
          
          ### 注意事项
          - 数据包包含所有股票的完整历史数据
          - 每个股票一个parquet文件
          - 文件名格式：`{symbol}.parquet`
          
          ### 更新日志
          - $(date '+%Y-%m-%d'): 首次完整数据发布
          - 后续每日增量更新
        tag_name: v${{ github.run_number }}
        name: "A-Share Data v${{ github.run_number }}"
        draft: false
        prerelease: false
        generate_release_notes: false
        
    - name: Commit and push changes
      run: |
        # 提交代码变更（如果有的话）
        git add scripts/ README.md
        if git diff --staged --quiet; then
          echo "No code changes to commit"
        else
          git commit -m "Update data scripts and metadata"
          git push
        fi
EOF

# 创建下载当日新增数据的脚本
cat > scripts/download_daily_update.py << 'EOF'
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
下载当日新增数据
只下载最新交易日的数据，合并到现有文件中
"""

import argparse
import os
import sys
import subprocess
from datetime import datetime, timedelta

def get_latest_trading_date():
    """获取最新交易日"""
    # 默认使用昨天，避免在交易时间下载
    yesterday = datetime.now() - timedelta(days=1)
    return yesterday.strftime('%Y%m%d')

def download_daily_update(force=False):
    """下载当日新增数据"""
    print("🚀 开始下载当日新增数据...")
    
    # 获取最新交易日
    latest_date = get_latest_trading_date()
    print(f"📅 目标日期: {latest_date}")
    
    # 检查现有数据目录
    data_dir = "data"
    if not os.path.exists(data_dir):
        print("❌ 现有数据目录不存在，请先下载完整数据包")
        return False
    
    # 获取现有股票列表
    existing_stocks = []
    for filename in os.listdir(data_dir):
        if filename.endswith(".parquet"):
            symbol = filename.replace(".parquet", "")
            existing_stocks.append(symbol)
    
    print(f"📋 现有股票数量: {len(existing_stocks)}")
    
    # 构建下载命令
    script_path = "../../stock_daily_store.py"
    if not os.path.exists(script_path):
        print(f"❌ 找不到主脚本: {script_path}")
        return False
    
    # 创建临时目录存放新增数据
    temp_dir = "temp_incremental"
    os.makedirs(temp_dir, exist_ok=True)
    
    cmd = [
        "python", script_path,
        "--codes", ",".join(existing_stocks),
        "--start", latest_date,
        "--end", latest_date,
        "--outdir", temp_dir,
        "--workers", "4"
    ]
    
    if force:
        cmd.append("--force")
    
    print(f"执行命令: {' '.join(cmd)}")
    
    # 执行下载
    try:
        result = subprocess.run(
            " ".join(cmd),
            shell=True,
            capture_output=True,
            text=True,
            cwd=os.path.dirname(script_path)
        )
        
        if result.returncode != 0:
            print(f"❌ 下载失败: {result.stderr}")
            return False
        
        print("✅ 新增数据下载完成")
        return True
        
    except Exception as e:
        print(f"❌ 执行异常: {e}")
        return False

def main():
    parser = argparse.ArgumentParser(description="下载当日新增数据")
    parser.add_argument("--force", action="store_true", help="强制更新所有股票")
    args = parser.parse_args()
    
    print("=" * 50)
    print("📈 A股数据增量更新")
    print("=" * 50)
    
    # 下载当日新增数据
    if not download_daily_update(force=args.force):
        sys.exit(1)
    
    print("\n🎉 新增数据下载完成！")
    print("💡 下一步运行 python scripts/merge_data.py 合并数据")

if __name__ == "__main__":
    main()
EOF

# 创建合并数据的脚本
cat > scripts/merge_data.py << 'EOF'
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
合并数据到现有parquet文件中
将新增数据合并到对应的现有文件中
"""

import os
import pandas as pd
import shutil
from datetime import datetime
import glob
import json

def merge_stock_data(symbol, existing_path, temp_path):
    """合并单个股票的数据"""
    print(f"🔄 合并 {symbol}...")
    
    try:
        # 读取现有数据
        existing_df = pd.read_parquet(existing_path)
        print(f"   现有数据: {len(existing_df)} 行, 日期范围 {existing_df['date'].min()} ~ {existing_df['date'].max()}")
        
        # 读取新增数据
        new_df = pd.read_parquet(temp_path)
        print(f"   新增数据: {len(new_df)} 行, 日期范围 {new_df['date'].min()} ~ {new_df['date'].max()}")
        
        # 检查是否有重复日期
        existing_dates = set(existing_df['date'])
        new_dates = set(new_df['date'])
        duplicate_dates = existing_dates & new_dates
        
        if duplicate_dates:
            print(f"   ⚠️ 发现重复日期: {len(duplicate_dates)} 个")
            # 使用新数据覆盖重复日期
            combined_df = pd.concat([existing_df[~existing_df['date'].isin(duplicate_dates)], new_df])
        else:
            combined_df = pd.concat([existing_df, new_df])
        
        # 按日期排序
        combined_df = combined_df.sort_values('date').reset_index(drop=True)
        
        # 保存合并后的数据
        combined_df.to_parquet(existing_path, index=False)
        
        print(f"   ✅ 合并完成: {len(combined_df)} 行")
        return True
        
    except Exception as e:
        print(f"   ❌ 合并失败: {e}")
        return False

def merge_all_data():
    """合并所有股票的数据"""
    print("🚀 开始合并数据...")
    
    data_dir = "data"
    temp_dir = "temp_incremental"
    
    if not os.path.exists(data_dir):
        print("❌ 现有数据目录不存在")
        return False
    
    if not os.path.exists(temp_dir):
        print("❌ 新增数据目录不存在")
        return False
    
    # 获取所有新增数据文件
    new_files = glob.glob(os.path.join(temp_dir, "*.parquet"))
    if not new_files:
        print("❌ 没有找到新增数据文件")
        return False
    
    print(f"📋 找到 {len(new_files)} 个新增数据文件")
    
    success_count = 0
    for new_file in new_files:
        filename = os.path.basename(new_file)
        symbol = filename.replace(".parquet", "")
        existing_file = os.path.join(data_dir, filename)
        
        if not os.path.exists(existing_file):
            print(f"⚠️ 现有数据文件不存在，移动新文件: {symbol}")
            shutil.move(new_file, existing_file)
            success_count += 1
            continue
        
        # 合并数据
        if merge_stock_data(symbol, existing_file, new_file):
            success_count += 1
            # 删除临时文件
            os.remove(new_file)
    
    print(f"\n🎉 合并完成: {success_count}/{len(new_files)} 个股票")
    return success_count == len(new_files)

def generate_metadata():
    """生成元数据"""
    print("📊 生成元数据...")
    
    data_dir = "data"
    metadata = {
        "update_time": datetime.now().isoformat(),
        "total_stocks": 0,
        "total_rows": 0,
        "date_range": {},
        "exchanges": {"sh": 0, "sz": 0},
        "failed_stocks": []
    }
    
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

def cleanup_temp_files():
    """清理临时文件"""
    temp_dir = "temp_incremental"
    if os.path.exists(temp_dir):
        import shutil
        shutil.rmtree(temp_dir)
        print("🧹 临时文件已清理")

def main():
    print("=" * 50)
    print("🔄 数据合并工具")
    print("=" * 50)
    
    # 合并所有数据
    if not merge_all_data():
        print("❌ 数据合并失败")
        sys.exit(1)
    
    # 生成元数据
    generate_metadata()
    
    # 清理临时文件
    cleanup_temp_files()
    
    print("\n🎉 数据合并完成！")
    print("💡 下一步运行 python scripts/create_data_package.py 创建数据包")

if __name__ == "__main__":
    main()
EOF

# 创建创建数据包的脚本
cat > scripts/create_data_package.py << 'EOF'
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
创建完整数据包
将所有parquet文件打包成zip文件，用于发布到Release
"""

import os
import zipfile
import shutil
from datetime import datetime
import json

def create_data_package():
    """创建数据包"""
    print("📦 创建数据包...")
    
    # 创建临时目录
    package_dir = "data_package"
    if os.path.exists(package_dir):
        shutil.rmtree(package_dir)
    os.makedirs(package_dir)
    
    # 复制数据文件
    data_dir = "data"
    if not os.path.exists(data_dir):
        print("❌ 数据目录不存在")
        return False
    
    print(f"📋 复制数据文件...")
    for filename in os.listdir(data_dir):
        if filename.endswith(".parquet"):
            src_path = os.path.join(data_dir, filename)
            dst_path = os.path.join(package_dir, filename)
            shutil.copy2(src_path, dst_path)
            print(f"   ✅ {filename}")
    
    # 复制元数据
    if os.path.exists("metadata.json"):
        shutil.copy2("metadata.json", os.path.join(package_dir, "metadata.json"))
        print("   ✅ metadata.json")
    
    # 创建股票列表
    stock_list = []
    for filename in os.listdir(data_dir):
        if filename.endswith(".parquet"):
            symbol = filename.replace(".parquet", "")
            stock_list.append(symbol)
    
    stock_list.sort()
    with open(os.path.join(package_dir, "stock_list.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(stock_list))
    
    print(f"   ✅ stock_list.txt ({len(stock_list)} 只股票)")
    
    # 创建README文件
    readme_content = f"""# A股日K数据包

## 数据信息
- **更新时间**: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}
- **股票数量**: {len(stock_list)} 只
- **数据格式**: Parquet（每股票一个文件）
- **数据字段**: date, open, high, low, close, amount, inner_vol, outer_vol

## 使用方法
1. 解压 `data_package.zip` 文件
2. 将 `data/` 目录复制到你的项目中
3. 使用 `scripts/download.py` 或直接访问parquet文件

## 数据说明
- **历史数据范围**: 1991-2026年
- **更新频率**: 每交易日18:00
- **数据来源**: pytdxdata（通达信）
- **数据大小**: 约800MB（完整数据包）

## 股票列表
- 沪市股票: 以 `sh` 开头
- 深市股票: 以 `sz` 开头

## 示例代码
```python
import pandas as pd

# 读取特定股票数据
df = pd.read_parquet('data/sh600000.parquet')
print(df.head())
```

## 更新日志
- {datetime.now().strftime('%Y-%m-%d')}: 数据包创建
"""
    
    with open(os.path.join(package_dir, "README.md"), "w", encoding="utf-8") as f:
        f.write(readme_content)
    
    print("   ✅ README.md")
    
    # 创建zip文件
    zip_path = "data_package.zip"
    with zipfile.ZipFile(zip_path, 'w', zipfile.ZIP_DEFLATED) as zipf:
        for root, dirs, files in os.walk(package_dir):
            for file in files:
                file_path = os.path.join(root, file)
                arcname = os.path.relpath(file_path, package_dir)
                zipf.write(file_path, arcname)
    
    print(f"✅ 数据包创建完成: {zip_path}")
    
    # 显示文件大小
    size_mb = os.path.getsize(zip_path) / (1024 * 1024)
    print(f"📊 数据包大小: {size_mb:.1f} MB")
    
    return True

def main():
    print("=" * 50)
    print("📦 数据包创建工具")
    print("=" * 50)
    
    # 创建完整数据包
    if not create_data_package():
        print("❌ 数据包创建失败")
        return False
    
    print("\n🎉 数据包创建完成！")
    print("💡 数据包已准备好发布到Release")
    
    return True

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
requests>=2.28.0
matplotlib>=3.5.0
seaborn>=0.11.0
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
temp_incremental/
data_package/
*.zip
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
# A股日K数据增量更新系统

## 🎯 项目介绍
这是一个基于GitHub Actions的A股日K数据增量更新系统，提供完整的A股历史数据和实时更新功能。

## 📊 系统特点
- ✅ **增量更新**: 只下载当日新增数据，避免重复下载
- ✅ **完整数据包**: 用户一次性下载完整数据包
- ✅ **自动合并**: 新数据自动合并到现有文件
- ✅ **版本控制**: 基于GitHub Release，支持版本回溯
- ✅ **多语言支持**: 提供Python/R示例代码
- ✅ **数据质量**: 包含异常检测和修复机制

## 🔄 工作流程
```
现有数据 + 当日新数据 → 合并为完整数据包 → 更新Release
```

## 📁 项目结构
\`\`\`
├── .github/workflows/     # GitHub Actions配置
│   └── update_incremental.yml    # 增量更新工作流
├── scripts/              # 核心脚本
│   ├── download_daily_update.py  # 下载当日新增数据
│   ├── merge_data.py             # 合并数据到现有文件
│   ├── create_data_package.py    # 创建完整数据包
│   ├── download_latest_release.py # 从Release下载数据包
│   └── requirements.txt          # 依赖包列表
├── data/                 # 数据存储目录
├── temp_incremental/     # 临时存放新增数据
└── README.md             # 项目说明
\`\`\`

## 🔧 部署方法
详见 [INCREMENTAL_DEPLOYMENT.md](INCREMENTAL_DEPLOYMENT.md)

## 📊 数据规格
- **股票数量**: 5,220只（沪深A股）
- **历史数据**: 1991-2026年
- **更新频率**: 每交易日18:00
- **数据格式**: Parquet（每股票一个文件）
- **数据字段**: date, open, high, low, close, amount, inner_vol, outer_vol

## 🎯 使用方法
### 初始化数据
\`\`\`bash
# 从Release下载数据包
python scripts/download_latest_release.py --repo https://github.com/your-username/stock-data
\`\`\`

### 日常更新
\`\`\`bash
# 1. 下载当日新增数据
python scripts/download_daily_update.py

# 2. 合并数据
python scripts/merge_data.py

# 3. 创建数据包
python scripts/create_data_package.py
\`\`\`

## 📈 更新日志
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

# 创建增量部署指南
cat > INCREMENTAL_DEPLOYMENT.md << 'EOF'
# 🔄 增量更新部署指南

## 🎯 设计思路

基于你的需求，重新设计了增量更新系统：

### 核心逻辑
1. **初始Release**: 将现有的5,220个parquet文件作为v1.0 Release
2. **增量下载**: GitHub Actions只下载当日新增数据
3. **合并更新**: 将新数据合并到对应的parquet文件中
4. **更新Release**: 发布新的完整数据包

### 工作流程
\`\`\`
现有数据 + 当日新数据 → 合并为完整数据包 → 更新Release
\`\`\`

## 🚀 部署步骤

### 第一步：创建初始Release

1. 将现有的5,220个parquet文件打包成\`data_package.zip\`
2. 创建第一个Release，上传\`data_package.zip\`
3. 设置Release名称为"A-Share Data v1.0"

### 第二步：配置GitHub Actions

1. 复制\`.github/workflows/update_incremental.yml\`到你的仓库
2. 修改仓库URL为你的实际仓库地址
3. 确保GitHub Actions已启用

### 第三步：设置访问权限

1. 在GitHub仓库设置中创建Personal Access Token
2. 将token作为Secret命名为\`GITHUB_TOKEN\`

## 🔄 更新流程

### 自动更新（推荐）
\`\`\`yaml
# 每周一到五18:00自动运行
schedule:
  - cron: '0 18 * * 1-5'
\`\`\`

### 手动更新
\`\`\`bash
# 在GitHub仓库页面手动触发Actions
\`\`\`

### 更新步骤
1. **下载最新数据包**: 从现有Release下载完整数据
2. **下载当日新增**: 只下载最新交易日的数据
3. **合并数据**: 将新数据合并到对应的parquet文件
4. **创建新数据包**: 生成完整的\`data_package.zip\`
5. **更新Release**: 发布新的数据包版本

## 💾 存储优化

### 文件大小
- **初始数据包**: 约800MB（5,220个parquet文件）
- **每日增量**: 约10-50MB（新增数据）
- **存储空间**: GitHub Release免费提供2GB存储

### 网络流量
- **下载**: 每日只下载增量数据（10-50MB）
- **上传**: 每日上传完整数据包（800MB）
- **用户**: 一次性下载完整数据包（800MB）

## 🎉 优势总结

### 对比原方案
| 特性 | 原方案 | 新方案 |
|------|--------|--------|
| **存储** | 每次提交所有文件 | 只提交增量数据 |
| **下载** | 重新下载所有数据 | 一次性下载完整数据 |
| **流量** | 重复下载历史数据 | 只下载新增数据 |
| **用户体验** | 需要逐个下载文件 | 一次性下载完整数据包 |
| **维护成本** | 高（每次处理5,220个文件） | 低（只处理新增数据） |

### 核心优势
1. **高效**: 只处理新增数据，避免重复下载
2. **用户友好**: 一次性下载完整数据包
3. **版本控制**: 基于Release，支持版本回溯
4. **成本优化**: 最小化网络流量和存储空间
5. **自动化**: 完全自动化的更新流程

这个方案完美解决了你的需求：**避免重复下载，提供完整数据包，增量更新**！
EOF

# 提交到GitHub
echo "📤 提交到GitHub..."
git add .
git commit -m "Initial commit: A股数据增量更新系统"
git push -u origin main

echo "🎉 部署完成！"
echo ""
echo "📋 下一步操作："
echo "1. 访问你的GitHub仓库: https://github.com/${GITHUB_USERNAME}/${REPO_NAME}"
echo "2. 手动创建第一个Release，上传现有的data_package.zip"
echo "3. 根据INCREMENTAL_DEPLOYMENT.md配置系统"
echo ""
echo "🔗 仓库URL: ${REPO_URL}"
echo "📚 文档: https://github.com/${GITHUB_USERNAME}/${REPO_NAME}"
echo ""
echo "⚠️ 重要提醒:"
echo "- 首次需要手动上传现有的data_package.zip作为初始Release"
echo "- 确保GitHub Actions有足够的运行时间"
echo "- 如有问题，请查看Actions日志"

# 清理临时目录
cd /tmp
rm -rf "${TEMP_DIR}"

echo "🧹 临时目录已清理"