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
import pandas as pd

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