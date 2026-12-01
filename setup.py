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
    url="https://github.com/your-username/stock-data",
    
    packages=find_packages(),
    
    install_requires=[
        "pandas>=2.0.0",
        "pyarrow>=10.0.0",
        "numpy>=1.24.0",
        "requests>=2.28.0",
        "matplotlib>=3.5.0",
        "seaborn>=0.11.0",
    ],
    
    extras_require={
        "dev": [
            "pytest>=7.0.0",
            "black>=22.0.0",
            "flake8>=4.0.0",
        ],
        "all": [
            "scikit-learn>=1.0.0",
            "statsmodels>=0.13.0",
            "ta-lib>=0.4.0",
        ]
    },
    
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