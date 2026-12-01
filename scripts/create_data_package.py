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

def create_incremental_package():
    """创建增量数据包（可选）"""
    print("📦 创建增量数据包...")
    
    # 这里可以创建只包含新增数据的增量包
    # 目前先返回True，因为主要需求是完整数据包
    return True

def main():
    print("=" * 50)
    print("📦 数据包创建工具")
    print("=" * 50)
    
    # 创建完整数据包
    if not create_data_package():
        print("❌ 数据包创建失败")
        return False
    
    # 创建增量数据包（可选）
    create_incremental_package()
    
    print("\n🎉 数据包创建完成！")
    print("💡 数据包已准备好发布到Release")
    
    return True

if __name__ == "__main__":
    main()