
//+------------------------------------------------------------------+
//|             NEXA CANDLE ANALYST V1.2                             |
//|             NEXA AI MEDIA                                        |
//|             RSI + EMA + Candle Momentum                          |
//+------------------------------------------------------------------+
#property copyright "NEXA AI MEDIA"
#property version "1.20"
#property description "Candlestick RSI EMA Momentum Analyzer"
#property indicator_chart_window
#property indicator_buffers 2
#property indicator_plots 2

#property indicator_label1 "BUY"
#property indicator_type1 DRAW_ARROW
#property indicator_color1 clrLime
#property indicator_width1 2

#property indicator_label2 "SELL"
#property indicator_type2 DRAW_ARROW
#property indicator_color2 clrRed
#property indicator_width2 2

//--- Signal settings
input bool UseRSIFilter = true;
input bool UseEMAFilter = true;
input bool EnableAlerts = false;
input bool EnableDashboard = true;

//--- RSI settings
input int RSI_Fast = 7;
input int RSI_Medium = 14;
input int RSI_Slow = 21;
input double RSI_Midline = 50.0;

//--- EMA settings
input int EMA_Fast = 20;
input int EMA_Medium = 50;
input int EMA_Slow = 200;

//--- Candle settings
input double StrongBodyPercent = 70.0;
input double DojiPercent = 10.0;
input double WickRatio = 2.0;
input int ArrowDistancePoints = 50;

//--- Indicator buffers
double BuyBuffer[];
double SellBuffer[];

//--- Indicator handles
int hRSI7 = INVALID_HANDLE;
int hRSI14 = INVALID_HANDLE;
int hRSI21 = INVALID_HANDLE;

int hEMA20 = INVALID_HANDLE;
int hEMA50 = INVALID_HANDLE;
int hEMA200 = INVALID_HANDLE;

//--- Alert control
datetime LastAlertTime = 0;

//+------------------------------------------------------------------+
//| Initialization                                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   SetIndexBuffer(0, BuyBuffer, INDICATOR_DATA);
   SetIndexBuffer(1, SellBuffer, INDICATOR_DATA);

   ArraySetAsSeries(BuyBuffer, true);
   ArraySetAsSeries(SellBuffer, true);

   PlotIndexSetInteger(0, PLOT_ARROW, 233);
   PlotIndexSetInteger(1, PLOT_ARROW, 234);

   PlotIndexSetDouble(0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   PlotIndexSetDouble(1, PLOT_EMPTY_VALUE, EMPTY_VALUE);

   hRSI7 = iRSI(_Symbol, _Period, RSI_Fast, PRICE_CLOSE);
   hRSI14 = iRSI(_Symbol, _Period, RSI_Medium, PRICE_CLOSE);
   hRSI21 = iRSI(_Symbol, _Period, RSI_Slow, PRICE_CLOSE);

   hEMA20 = iMA(_Symbol, _Period, EMA_Fast, 0,
                MODE_EMA, PRICE_CLOSE);
   hEMA50 = iMA(_Symbol, _Period, EMA_Medium, 0,
                MODE_EMA, PRICE_CLOSE);
   hEMA200 = iMA(_Symbol, _Period, EMA_Slow, 0,
                 MODE_EMA, PRICE_CLOSE);

   if(hRSI7 == INVALID_HANDLE ||
      hRSI14 == INVALID_HANDLE ||
      hRSI21 == INVALID_HANDLE ||
      hEMA20 == INVALID_HANDLE ||
      hEMA50 == INVALID_HANDLE ||
      hEMA200 == INVALID_HANDLE)
   {
      Print("NEXA: Failed to create indicator handles.");
      return INIT_FAILED;
   }

   IndicatorSetString(
      INDICATOR_SHORTNAME,
      "NEXA CANDLE ANALYST V1.2"
   );

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Release handles                                                  |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   if(hRSI7 != INVALID_HANDLE)
      IndicatorRelease(hRSI7);

   if(hRSI14 != INVALID_HANDLE)
      IndicatorRelease(hRSI14);

   if(hRSI21 != INVALID_HANDLE)
      IndicatorRelease(hRSI21);

   if(hEMA20 != INVALID_HANDLE)
      IndicatorRelease(hEMA20);

   if(hEMA50 != INVALID_HANDLE)
      IndicatorRelease(hEMA50);

   if(hEMA200 != INVALID_HANDLE)
      IndicatorRelease(hEMA200);

   Comment("");
}

//+------------------------------------------------------------------+
//| Main calculation                                                 |
//+------------------------------------------------------------------+
int OnCalculate(
   const int rates_total,
   const int prev_calculated,
   const datetime &time[],
   const double &open[],
   const double &high[],
   const double &low[],
   const double &close[],
   const long &tick_volume[],
   const long &volume[],
   const int &spread[]
)
{
   if(rates_total < EMA_Slow + 5)
      return 0;

   ArraySetAsSeries(time, true);
   ArraySetAsSeries(open, true);
   ArraySetAsSeries(high, true);
   ArraySetAsSeries(low, true);
   ArraySetAsSeries(close, true);

   ArraySetAsSeries(BuyBuffer, true);
   ArraySetAsSeries(SellBuffer, true);

   //--- Prepare indicator data
   double rsi7[], rsi14[], rsi21[];
   double ema20[], ema50[], ema200[];

   ArrayResize(rsi7, rates_total);
   ArrayResize(rsi14, rates_total);
   ArrayResize(rsi21, rates_total);

   ArrayResize(ema20, rates_total);
   ArrayResize(ema50, rates_total);
   ArrayResize(ema200, rates_total);

   ArraySetAsSeries(rsi7, true);
   ArraySetAsSeries(rsi14, true);
   ArraySetAsSeries(rsi21, true);

   ArraySetAsSeries(ema20, true);
   ArraySetAsSeries(ema50, true);
   ArraySetAsSeries(ema200, true);

   //--- Copy RSI data
   if(CopyBuffer(hRSI7, 0, 0, rates_total, rsi7) < rates_total)
      return prev_calculated;

   if(CopyBuffer(hRSI14, 0, 0, rates_total, rsi14) < rates_total)
      return prev_calculated;

   if(CopyBuffer(hRSI21, 0, 0, rates_total, rsi21) < rates_total)
      return prev_calculated;

   //--- Copy EMA data
   if(CopyBuffer(hEMA20, 0, 0, rates_total, ema20) < rates_total)
      return prev_calculated;

   if(CopyBuffer(hEMA50, 0, 0, rates_total, ema50) < rates_total)
      return prev_calculated;

   if(CopyBuffer(hEMA200, 0, 0, rates_total, ema200) < rates_total)
      return prev_calculated;

   //--- Clear buffers
   for(int i = rates_total - 1; i >= 0; i--)
   {
      BuyBuffer[i] = EMPTY_VALUE;
      SellBuffer[i] = EMPTY_VALUE;
   }

   string latestPattern = "NORMAL";
   string latestTrend = "NEUTRAL";
   string latestMomentum = "NEUTRAL";
   string latestSignal = "WAIT";

   //--- Analyze closed candles
   for(int i = rates_total - 3; i >= 1; i--)
   {
      double range = high[i] - low[i];
      double body = MathAbs(close[i] - open[i]);

      if(range <= 0)
         continue;

      double upper =
         high[i] - MathMax(open[i], close[i]);

      double lower =
         MathMin(open[i], close[i]) - low[i];

      double bodyPercent = body / range * 100.0;

      bool bullish = close[i] > open[i];
      bool bearish = close[i] < open[i];

      //--- Candle recognition
      bool bullEngulf =
         bullish &&
         close[i+1] < open[i+1] &&
         MathMax(open[i], close[i]) >=
         MathMax(open[i+1], close[i+1]) &&
         MathMin(open[i], close[i]) <=
         MathMin(open[i+1], close[i+1]);

      bool bearEngulf =
         bearish &&
         close[i+1] > open[i+1] &&
         MathMax(open[i], close[i]) >=
         MathMax(open[i+1], close[i+1]) &&
         MathMin(open[i], close[i]) <=
         MathMin(open[i+1], close[i+1]);

      bool hammer =
         body > 0 &&
         lower >= body * WickRatio &&
         upper <= body * 0.5;

      bool shootingStar =
         body > 0 &&
         upper >= body * WickRatio &&
         lower <= body * 0.5;

      bool strongBull =
         bullish && bodyPercent >= StrongBodyPercent;

      bool strongBear =
         bearish && bodyPercent >= StrongBodyPercent;

      bool bullPattern =
         bullEngulf ||
         (hammer && bullish) ||
         strongBull;

      bool bearPattern =
         bearEngulf ||
         (shootingStar && bearish) ||
         strongBear;

      string pattern = "NORMAL";

      if(bodyPercent <= DojiPercent)
         pattern = "DOJI";

      if(bullEngulf)
         pattern = "BULLISH ENGULFING";

      if(bearEngulf)
         pattern = "BEARISH ENGULFING";

      if(hammer)
         pattern = "HAMMER SHAPE";

      if(shootingStar)
         pattern = "SHOOTING STAR SHAPE";

      if(strongBull)
         pattern = "BULLISH MOMENTUM";

      if(strongBear)
         pattern = "BEARISH MOMENTUM";

      //--- RSI direction
      bool rsiBull =
         rsi7[i] > RSI_Midline &&
         rsi14[i] > RSI_Midline &&
         rsi21[i] > RSI_Midline;

      bool rsiBear =
         rsi7[i] < RSI_Midline &&
         rsi14[i] < RSI_Midline &&
         rsi21[i] < RSI_Midline;

      //--- EMA direction
      bool emaBull =
         ema20[i] > ema50[i] &&
         ema50[i] > ema200[i] &&
         close[i] > ema20[i];

      bool emaBear =
         ema20[i] < ema50[i] &&
         ema50[i] < ema200[i] &&
         close[i] < ema20[i];

      //--- Filter control
      bool buyFilter =
         (!UseRSIFilter || rsiBull) &&
         (!UseEMAFilter || emaBull);

      bool sellFilter =
         (!UseRSIFilter || rsiBear) &&
         (!UseEMAFilter || emaBear);

      bool buySignal = bullPattern && buyFilter;
      bool sellSignal = bearPattern && sellFilter;

      if(buySignal && sellSignal)
      {
         buySignal = false;
         sellSignal = false;
      }

      double offset =
         ArrowDistancePoints * _Point;

      if(buySignal)
         BuyBuffer[i] = low[i] - offset;

      if(sellSignal)
         SellBuffer[i] = high[i] + offset;

      //--- Latest closed candle
      if(i == 1)
      {
         latestPattern = pattern;

         latestTrend =
            emaBull ? "BULLISH" :
            emaBear ? "BEARISH" : "NEUTRAL";

         latestMomentum =
            rsiBull ? "BULLISH" :
            rsiBear ? "BEARISH" : "MIXED";

         latestSignal =
            buySignal ? "BUY" :
            sellSignal ? "SELL" : "WAIT";
      }
   }

   //--- Dashboard
   if(EnableDashboard)
   {
      Comment(
         "===== NEXA CANDLE ANALYST V1.2 =====\n",
         "Symbol: ", _Symbol, "\n",
         "Timeframe: ", EnumToString(_Period), "\n",
         "Candle: ", latestPattern, "\n",
         "EMA Trend: ", latestTrend, "\n",
         "RSI Momentum: ", latestMomentum, "\n",
         "RSI 7: ", DoubleToString(rsi7[1], 1), "\n",
         "RSI 14: ", DoubleToString(rsi14[1], 1), "\n",
         "RSI 21: ", DoubleToString(rsi21[1], 1), "\n",
         "Signal: ", latestSignal, "\n",
         "Status: CLOSED CANDLE ANALYSIS\n",
         "===================================="
      );
   }
   else
   {
      Comment("");
   }

   //--- Alerts
   if(EnableAlerts && time[1] != LastAlertTime)
   {
      if(latestSignal == "BUY" ||
         latestSignal == "SELL")
      {
         Alert(
            "NEXA CANDLE ANALYST ",
            latestSignal,
            " | ",
            _Symbol,
            " | ",
            EnumToString(_Period)
         );
      }

      LastAlertTime = time[1];
   }

   return rates_total;
}
//+------------------------------------------------------------------+
