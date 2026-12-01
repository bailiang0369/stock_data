#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
下载最新Release中的数据包
用于初始化数据目录
"""

import os
import requests
import zipfile
import shutil
from datetime import datetime

def download_latest_release(repo_url, output_dir="data"):
    """下载最新Release"""
    print("📥 下载最新Release数据包...")
    
    # 解析repo_url
    if "github.com" in repo_url:
        # 格式: https://github.com/username/repo
        parts = repo_url.rstrip('/').split('/')
        username = parts[-2]
        repo_name = parts[-1]
        api_url = f"https://api.github.com/repos/{username}/{repo_name}/releases/latest"
    else:
        print("❌ 不支持的仓库URL格式")
        return False
    
    try:
        # 获取最新Release信息
        response = requests.get(api_url, timeout=30)
        response.raise_for_status()
        release_info = response.json()
        
        # 查找数据包文件
        download_url = None
        for asset in release_info.get("assets", []):
            if asset["name"] == "data_package.zip":
                download_url = asset["browser_download_url"]
                break
        
        if not download_url:
            print("❌ 在Release中未找到数据包文件")
            return False
        
        print(f"📦 找到数据包: {release_info['name']}")
        print(f"📅 发布时间: {release_info['published_at']}")
        print(f"📊 文件大小: {len(release_info.get('assets', []))} 个文件")
        
        # 下载数据包
        print(f"📥 开始下载...")
        response = requests.get(download_url, timeout=300)  # 5分钟超时
        response.raise_for_status()
        
        # 保存数据包
        zip_path = "data_package.zip"
        with open(zip_path, 'wb') as f:
            f.write(response.content)
        
        print(f"✅ 下载完成: {zip_path}")
        
        # 解压数据包
        print("📦 解压数据包...")
        with zipfile.ZipFile(zip_path, 'r') as zipf:
            zipf.extractall(output_dir)
        
        print(f"✅ 解压完成: {output_dir}")
        
        # 删除临时文件
        os.remove(zip_path)
        
        return True
        
    except Exception as e:
        print(f"❌ 下载失败: {e}")
        return False

def initialize_data_from_release(repo_url):
    """从Release初始化数据目录"""
    print("=" * 50)
    print("📥 从Release初始化数据")
    print("=" * 50)
    
    output_dir = "data"
    
    # 如果数据目录已存在，备份它
    if os.path.exists(output_dir):
        backup_dir = f"data_backup_{datetime.now().strftime('%Y%m%d_%H%M%S')}"
        shutil.move(output_dir, backup_dir)
        print(f"📁 备份现有数据到: {backup_dir}")
    
    # 下载并解压数据包
    if download_latest_release(repo_url, output_dir):
        print("🎉 数据初始化完成！")
        return True
    else:
        print("❌ 数据初始化失败")
        return False

def main():
    parser = argparse.ArgumentParser(description="从Release下载数据包")
    parser.add_argument("--repo", required=True, help="GitHub仓库URL")
    parser.add_argument("--output", default="data", help="输出目录")
    
    args = parser.parse_args()
    
    # 初始化数据
    if initialize_data_from_release(args.repo):
        print("✅ 初始化成功")
    else:
        print("❌ 初始化失败")
        exit(1)

if __name__ == "__main__":
    main()