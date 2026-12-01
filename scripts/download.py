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