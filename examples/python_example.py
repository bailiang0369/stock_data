#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
A股数据使用示例 - Python
"""

import pandas as pd
import os
from datetime import datetime
import matplotlib.pyplot as plt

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

def plot_stock_price(symbol, data_dir="data", save_path=None):
    """绘制股票价格走势图"""
    df = load_stock_data(symbol, data_dir)
    
    fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(12, 8))
    
    # 价格走势
    ax1.plot(df['date'], df['close'], label='收盘价', linewidth=1)
    ax1.set_title(f'{symbol} 价格走势')
    ax1.set_ylabel('价格')
    ax1.grid(True, alpha=0.3)
    ax1.legend()
    
    # 成交量
    ax2.bar(df['date'], df['amount'], width=1, alpha=0.7)
    ax2.set_title('成交额')
    ax2.set_ylabel('成交额')
    ax2.grid(True, alpha=0.3)
    
    plt.tight_layout()
    
    if save_path:
        plt.savefig(save_path, dpi=300, bbox_inches='tight')
        print(f"📊 图表已保存: {save_path}")
    
    plt.show()

def calculate_technical_indicators(df):
    """计算技术指标"""
    # 移动平均
    df['ma5'] = df['close'].rolling(window=5).mean()
    df['ma10'] = df['close'].rolling(window=10).mean()
    df['ma20'] = df['close'].rolling(window=20).mean()
    df['ma60'] = df['close'].rolling(window=60).mean()
    
    # 相对强弱指数
    delta = df['close'].diff()
    gain = (delta.where(delta > 0, 0)).rolling(window=14).mean()
    loss = (-delta.where(delta < 0, 0)).rolling(window=14).mean()
    rs = gain / loss
    df['rsi'] = 100 - (100 / (1 + rs))
    
    # MACD
    exp1 = df['close'].ewm(span=12).mean()
    exp2 = df['close'].ewm(span=26).mean()
    df['macd'] = exp1 - exp2
    df['macd_signal'] = df['macd'].ewm(span=9).mean()
    df['macd_histogram'] = df['macd'] - df['macd_signal']
    
    return df

def backtest_strategy(df, strategy_func):
    """策略回测"""
    df = strategy_func(df)
    
    # 计算收益
    df['strategy_return'] = df['strategy_signal'].shift(1) * df['return']
    df['cumulative_return'] = (1 + df['strategy_return']).cumprod()
    df['buy_hold_return'] = (1 + df['return']).cumprod()
    
    # 统计
    total_return = df['cumulative_return'].iloc[-1] - 1
    buy_hold_return = df['buy_hold_return'].iloc[-1] - 1
    sharpe_ratio = df['strategy_return'].mean() / df['strategy_return'].std() * np.sqrt(252)
    
    print(f"📈 策略收益: {total_return:.2%}")
    print(f"📈 买入持有收益: {buy_hold_return:.2%}")
    print(f"📈 夏普比率: {sharpe_ratio:.2f}")
    
    return df

def ma_crossover_strategy(df):
    """均线交叉策略"""
    df = calculate_technical_indicators(df)
    
    # 生成信号
    df['signal'] = 0
    df.loc[df['ma5'] > df['ma20'], 'signal'] = 1
    df.loc[df['ma5'] < df['ma20'], 'signal'] = -1
    
    # 平仓信号
    df['strategy_signal'] = df['signal'].diff()
    
    return df

def main():
    # 示例股票代码
    symbol = "sh600000"  # 浦发银行
    
    try:
        # 分析数据
        df = analyze_stock(symbol)
        
        # 计算技术指标
        df = calculate_technical_indicators(df)
        
        # 绘制图表
        plot_stock_price(symbol, save_path=f"{symbol}_price_chart.png")
        
        # 简单策略回测
        df = backtest_strategy(df, ma_crossover_strategy)
        
        print(f"\n🎉 分析完成！")
        
    except Exception as e:
        print(f"❌ 分析失败: {e}")

if __name__ == "__main__":
    import numpy as np
    main()