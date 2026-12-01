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
    import json
    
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