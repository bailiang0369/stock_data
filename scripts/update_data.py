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