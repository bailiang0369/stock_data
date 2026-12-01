# A股数据使用示例 - R

library(tidyverse)
library(lubridate)
library(ggplot2)
library(arrow)
library(PerformanceAnalytics)

# 设置中文字体
theme_set(theme_minimal())

load_stock_data <- function(symbol, data_dir = "data") {
  "加载单个股票数据"
  
  file_path <- file.path(data_dir, paste0(symbol, ".parquet"))
  
  if (!file.exists(file_path)) {
    stop("数据文件不存在: ", file_path)
  }
  
  # 使用arrow读取parquet文件
  df <- read_parquet(file_path) %>%
    mutate(date = ymd(date)) %>%
    arrange(date) %>%
    as_tibble()
  
  return(df)
}

analyze_stock <- function(symbol, data_dir = "data") {
  "分析股票数据"
  
  cat("📊 分析股票:", symbol, "\n")
  
  # 加载数据
  df <- load_stock_data(symbol, data_dir)
  
  cat("📅 数据范围:", min(df$date), "~", max(df$date), "\n")
  cat("📈 总交易日数:", nrow(df), "\n")
  cat("💰 当前价格:", tail(df$close, 1), "\n")
  
  # 基本统计
  cat("\n📊 价格统计:\n")
  print(summary(df[, c("open", "high", "low", "close")]))
  
  # 计算收益率
  df <- df %>%
    mutate(
      return = (close / lag(close) - 1) * 100,
      log_return = log(close / lag(close)) * 100
    )
  
  cat("\n📈 收益率统计:\n")
  cat("   日收益率均值:", mean(df$return, na.rm = TRUE), "%\n")
  cat("   日收益率标准差:", sd(df$return, na.rm = TRUE), "%\n")
  cat("   年化收益率:", mean(df$return, na.rm = TRUE) * 252, "%\n")
  cat("   年化波动率:", sd(df$return, na.rm = TRUE) * sqrt(252), "%\n")
  
  return(df)
}

plot_stock_price <- function(symbol, data_dir = "data", save_path = NULL) {
  "绘制股票价格走势图"
  
  df <- load_stock_data(symbol, data_dir)
  
  p <- ggplot(df, aes(x = date)) +
    geom_line(aes(y = close, color = "收盘价"), linewidth = 1) +
    geom_line(aes(y = ma20, color = "MA20"), linewidth = 1, linetype = "dashed") +
    labs(
      title = paste0(symbol, " 价格走势"),
      y = "价格",
      x = "日期"
    ) +
    scale_color_manual(values = c("收盘价" = "blue", "MA20" = "red")) +
    theme_minimal() +
    theme(plot.title = element_text(hjust = 0.5))
  
  if (!is.null(save_path)) {
    ggsave(save_path, plot = p, dpi = 300, width = 12, height = 6)
    cat("📊 图表已保存:", save_path, "\n")
  }
  
  print(p)
}

calculate_technical_indicators <- function(df) {
  "计算技术指标"
  
  df <- df %>%
    mutate(
      ma5 = rollmean(close, width = 5, fill = NA, align = "right"),
      ma10 = rollmean(close, width = 10, fill = NA, align = "right"),
      ma20 = rollmean(close, width = 20, fill = NA, align = "right"),
      ma60 = rollmean(close, width = 60, fill = NA, align = "right"),
      
      # RSI
      gain = ifelse(diff(close) > 0, diff(close), 0),
      loss = ifelse(diff(close) < 0, -diff(close), 0),
      avg_gain = rollmean(gain, width = 14, fill = NA, align = "right"),
      avg_loss = rollmean(loss, width = 14, fill = NA, align = "right"),
      rs = avg_gain / avg_loss,
      rsi = ifelse(is.na(rs), NA, 100 - (100 / (1 + rs))),
      
      # MACD
      ema12 = EMA(close, n = 12),
      ema26 = EMA(close, n = 26),
      macd = ema12 - ema26,
      macd_signal = EMA(macd, n = 9),
      macd_histogram = macd - macd_signal
    )
  
  return(df)
}

backtest_strategy <- function(df, strategy_func) {
  "策略回测"
  
  df <- strategy_func(df)
  
  # 计算收益
  df <- df %>%
    mutate(
      strategy_return = lag(strategy_signal) * return / 100,
      cumulative_return = cumprod(1 + strategy_return / 100),
      buy_hold_return = cumprod(1 + return / 100)
    )
  
  # 统计
  total_return <- tail(df$cumulative_return, 1) - 1
  buy_hold_return <- tail(df$buy_hold_return, 1) - 1
  sharpe_ratio <- mean(df$strategy_return, na.rm = TRUE) / sd(df$strategy_return, na.rm = TRUE) * sqrt(252)
  
  cat("📈 策略收益:", total_return * 100, "%\n")
  cat("📈 买入持有收益:", buy_hold_return * 100, "%\n")
  cat("📈 夏普比率:", sharpe_ratio, "\n")
  
  return(df)
}

ma_crossover_strategy <- function(df) {
  "均线交叉策略"
  
  df <- calculate_technical_indicators(df)
  
  # 生成信号
  df <- df %>%
    mutate(
      signal = ifelse(ma5 > ma20, 1, ifelse(ma5 < ma20, -1, 0)),
      strategy_signal = c(NA, diff(signal))
    )
  
  return(df)
}

main <- function() {
  # 示例股票代码
  symbol <- "sh600000"  # 浦发银行
  
  tryCatch({
    # 分析数据
    df <- analyze_stock(symbol)
    
    # 计算技术指标
    df <- calculate_technical_indicators(df)
    
    # 绘制图表
    plot_stock_price(symbol, save_path = paste0(symbol, "_price_chart.png"))
    
    # 简单策略回测
    df <- backtest_strategy(df, ma_crossover_strategy)
    
    cat("\n🎉 分析完成！\n")
    
  }, error = function(e) {
    cat("❌ 分析失败:", e$message, "\n")
  })
}

# 运行主函数
main()