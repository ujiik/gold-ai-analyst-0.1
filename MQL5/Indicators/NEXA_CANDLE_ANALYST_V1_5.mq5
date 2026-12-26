//+------------------------------------------------------------------+
//| NEXA CANDLE ANALYST V1.5                                        |
//| NEXA AI MEDIA - Historical MTF Correction                        |
//+------------------------------------------------------------------+
#property copyright "NEXA AI MEDIA"
#property version   "1.50"
#property description "Candle RSI EMA Analyzer with time-aligned MTF filter"
#property indicator_chart_window
#property indicator_buffers 2
#property indicator_plots   2
#property indicator_label1  "BUY"
#property indicator_type1   DRAW_ARROW
#property indicator_color1  clrLime
#property indicator_width1  2
#property indicator_label2  "SELL"
#property indicator_type2   DRAW_ARROW
#property indicator_color2  clrRed
#property indicator_width2  2

input bool EnableDashboard = true;
input bool EnableAlerts = false;
input bool EnableMTFFilter = true;
input int MinimumSignalScore = 5;
input int MinimumHTFConfirmations = 2;
input int ArrowDistancePoints = 50;

input int RSI_Fast = 7;
input int RSI_Medium = 14;
input int RSI_Slow = 21;
input double RSI_Midline = 50.0;

input int EMA_Fast = 20;
input int EMA_Medium = 50;
input int EMA_Slow = 200;

input double StrongBodyPercent = 70.0;
input double DojiPercent = 10.0;
input double WickRatio = 2.0;

double BuyBuffer[];
double SellBuffer[];

int hRSI7 = INVALID_HANDLE, hRSI14 = INVALID_HANDLE, hRSI21 = INVALID_HANDLE;
int hEMA20 = INVALID_HANDLE, hEMA50 = INVALID_HANDLE, hEMA200 = INVALID_HANDLE;

int hHTF20[3], hHTF50[3], hHTF200[3];
ENUM_TIMEFRAMES HigherTF[3];
int AvailableHTF = 0;
datetime LastAlertTime = 0;

//+------------------------------------------------------------------+
ENUM_TIMEFRAMES GetHigherTF(ENUM_TIMEFRAMES tf, int step)
{
   if(tf == PERIOD_M1)
   {
      if(step == 1) return PERIOD_M5;
      if(step == 2) return PERIOD_M15;
      if(step == 3) return PERIOD_M30;
   }
   if(tf == PERIOD_M5)
   {
      if(step == 1) return PERIOD_M15;
      if(step == 2) return PERIOD_M30;
      if(step == 3) return PERIOD_H1;
   }
   if(tf == PERIOD_M15)
   {
      if(step == 1) return PERIOD_M30;
      if(step == 2) return PERIOD_H1;
      if(step == 3) return PERIOD_H4;
   }
   if(tf == PERIOD_M30)
   {
      if(step == 1) return PERIOD_H1;
      if(step == 2) return PERIOD_H4;
      if(step == 3) return PERIOD_D1;
   }
   if(tf == PERIOD_H1)
   {
      if(step == 1) return PERIOD_H4;
      if(step == 2) return PERIOD_D1;
      if(step == 3) return PERIOD_W1;
   }
   if(tf == PERIOD_H4)
   {
      if(step == 1) return PERIOD_D1;
      if(step == 2) return PERIOD_W1;
      if(step == 3) return PERIOD_MN1;
   }
   if(tf == PERIOD_D1)
   {
      if(step == 1) return PERIOD_W1;
      if(step == 2) return PERIOD_MN1;
   }
   if(tf == PERIOD_W1 && step == 1)
      return PERIOD_MN1;
   return PERIOD_CURRENT;
}

//+------------------------------------------------------------------+
bool CreateHTFHandles()
{
   AvailableHTF = 0;
   for(int j = 0; j < 3; j++)
   {
      HigherTF[j] = GetHigherTF(_Period, j + 1);
      hHTF20[j] = INVALID_HANDLE;
      hHTF50[j] = INVALID_HANDLE;
      hHTF200[j] = INVALID_HANDLE;

      if(HigherTF[j] == PERIOD_CURRENT)
         continue;

      hHTF20[j] = iMA(_Symbol, HigherTF[j], EMA_Fast, 0, MODE_EMA, PRICE_CLOSE);
      hHTF50[j] = iMA(_Symbol, HigherTF[j], EMA_Medium, 0, MODE_EMA, PRICE_CLOSE);
      hHTF200[j] = iMA(_Symbol, HigherTF[j], EMA_Slow, 0, MODE_EMA, PRICE_CLOSE);

      if(hHTF20[j] == INVALID_HANDLE ||
         hHTF50[j] == INVALID_HANDLE ||
         hHTF200[j] == INVALID_HANDLE)
         return false;
      AvailableHTF++;
   }
   return true;
}

// Returns 1 bullish, -1 bearish, 0 neutral/unavailable.
// Uses only the last fully closed higher-timeframe candle.
int GetHTFTrendAtTime(const int index, const datetime chartCloseTime, bool &ready)
{
   ready = false;
   if(index < 0 || index >= 3 ||
      hHTF20[index] == INVALID_HANDLE ||
      hHTF50[index] == INVALID_HANDLE ||
      hHTF200[index] == INVALID_HANDLE)
      return 0;

   if(BarsCalculated(hHTF20[index]) < EMA_Slow + 5 ||
      BarsCalculated(hHTF50[index]) < EMA_Slow + 5 ||
      BarsCalculated(hHTF200[index]) < EMA_Slow + 5)
      return 0;

   int containingShift = iBarShift(_Symbol, HigherTF[index], chartCloseTime, false);
   if(containingShift < 0)
      return 0;

   int closedShift = containingShift + 1;
   double ema20[1], ema50[1], ema200[1];

   if(CopyBuffer(hHTF20[index], 0, closedShift, 1, ema20) != 1)
      return 0;
   if(CopyBuffer(hHTF50[index], 0, closedShift, 1, ema50) != 1)
      return 0;
   if(CopyBuffer(hHTF200[index], 0, closedShift, 1, ema200) != 1)
      return 0;

   if(ema20[0] == EMPTY_VALUE || ema50[0] == EMPTY_VALUE ||
      ema200[0] == EMPTY_VALUE)
      return 0;

   ready = true;
   if(ema20[0] > ema50[0] && ema50[0] > ema200[0]) return 1;
   if(ema20[0] < ema50[0] && ema50[0] < ema200[0]) return -1;
   return 0;
}

//+------------------------------------------------------------------+
int OnInit()
{
   if(MinimumSignalScore < 1 || MinimumSignalScore > 7 ||
      MinimumHTFConfirmations < 1 || MinimumHTFConfirmations > 3 ||
      RSI_Fast < 2 || RSI_Medium < 2 || RSI_Slow < 2 ||
      EMA_Fast < 2 || EMA_Medium < 2 || EMA_Slow < 2 ||
      StrongBodyPercent <= 0 || StrongBodyPercent > 100 ||
      DojiPercent < 0 || DojiPercent >= 100 ||
      WickRatio <= 0 || ArrowDistancePoints < 0)
      return INIT_PARAMETERS_INCORRECT;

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
   hEMA20 = iMA(_Symbol, _Period, EMA_Fast, 0, MODE_EMA, PRICE_CLOSE);
   hEMA50 = iMA(_Symbol, _Period, EMA_Medium, 0, MODE_EMA, PRICE_CLOSE);
   hEMA200 = iMA(_Symbol, _Period, EMA_Slow, 0, MODE_EMA, PRICE_CLOSE);

   if(hRSI7 == INVALID_HANDLE || hRSI14 == INVALID_HANDLE ||
      hRSI21 == INVALID_HANDLE || hEMA20 == INVALID_HANDLE ||
      hEMA50 == INVALID_HANDLE || hEMA200 == INVALID_HANDLE)
      return INIT_FAILED;

   if(!CreateHTFHandles())
      return INIT_FAILED;

   IndicatorSetString(INDICATOR_SHORTNAME, "NEXA CANDLE ANALYST V1.5");
   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   if(hRSI7 != INVALID_HANDLE) IndicatorRelease(hRSI7);
   if(hRSI14 != INVALID_HANDLE) IndicatorRelease(hRSI14);
   if(hRSI21 != INVALID_HANDLE) IndicatorRelease(hRSI21);
   if(hEMA20 != INVALID_HANDLE) IndicatorRelease(hEMA20);
   if(hEMA50 != INVALID_HANDLE) IndicatorRelease(hEMA50);
   if(hEMA200 != INVALID_HANDLE) IndicatorRelease(hEMA200);

   for(int j = 0; j < 3; j++)
   {
      if(hHTF20[j] != INVALID_HANDLE) IndicatorRelease(hHTF20[j]);
      if(hHTF50[j] != INVALID_HANDLE) IndicatorRelease(hHTF50[j]);
      if(hHTF200[j] != INVALID_HANDLE) IndicatorRelease(hHTF200[j]);
   }
   Comment("");
}

//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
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

   double r7[], r14[], r21[], e20[], e50[], e200[];
   ArrayResize(r7, rates_total);
   ArrayResize(r14, rates_total);
   ArrayResize(r21, rates_total);
   ArrayResize(e20, rates_total);
   ArrayResize(e50, rates_total);
   ArrayResize(e200, rates_total);
   ArraySetAsSeries(r7, true);
   ArraySetAsSeries(r14, true);
   ArraySetAsSeries(r21, true);
   ArraySetAsSeries(e20, true);
   ArraySetAsSeries(e50, true);
   ArraySetAsSeries(e200, true);

   if(BarsCalculated(hRSI7) < rates_total ||
      BarsCalculated(hRSI14) < rates_total ||
      BarsCalculated(hRSI21) < rates_total ||
      BarsCalculated(hEMA20) < rates_total ||
      BarsCalculated(hEMA50) < rates_total ||
      BarsCalculated(hEMA200) < rates_total)
      return prev_calculated;

   if(CopyBuffer(hRSI7, 0, 0, rates_total, r7) != rates_total) return prev_calculated;
   if(CopyBuffer(hRSI14, 0, 0, rates_total, r14) != rates_total) return prev_calculated;
   if(CopyBuffer(hRSI21, 0, 0, rates_total, r21) != rates_total) return prev_calculated;
   if(CopyBuffer(hEMA20, 0, 0, rates_total, e20) != rates_total) return prev_calculated;
   if(CopyBuffer(hEMA50, 0, 0, rates_total, e50) != rates_total) return prev_calculated;
   if(CopyBuffer(hEMA200, 0, 0, rates_total, e200) != rates_total) return prev_calculated;

   for(int i = 0; i < rates_total; i++)
   {
      BuyBuffer[i] = EMPTY_VALUE;
      SellBuffer[i] = EMPTY_VALUE;
   }

   int buyScoreLatest = 0, sellScoreLatest = 0;
   int htfBullLatest = 0, htfBearLatest = 0, htfReadyLatest = 0;
   string latestPattern = "NORMAL", latestSignal = "WAIT";
   bool latestDataReady = !EnableMTFFilter;
   int requiredHTF = MathMin(MinimumHTFConfirmations, AvailableHTF);

   // Bar 0 is forming; signals are calculated only for closed bars.
   for(int i = rates_total - 3; i >= 1; i--)
   {
      int htfBull = 0, htfBear = 0, htfReady = 0;
      if(EnableMTFFilter)
      {
         for(int j = 0; j < 3; j++)
         {
            if(hHTF20[j] == INVALID_HANDLE) continue;
            bool ready = false;
            int trend = GetHTFTrendAtTime(j, time[i-1], ready);
            if(ready)
            {
               htfReady++;
               if(trend == 1) htfBull++;
               if(trend == -1) htfBear++;
            }
         }
      }

      bool dataReady = !EnableMTFFilter ||
                       (AvailableHTF > 0 && htfReady == AvailableHTF);
      bool mtfBull = !EnableMTFFilter || (dataReady && htfBull >= requiredHTF);
      bool mtfBear = !EnableMTFFilter || (dataReady && htfBear >= requiredHTF);

      double range = high[i] - low[i];
      double body = MathAbs(close[i] - open[i]);
      if(range <= 0 || body <= 0) continue;

      double upper = high[i] - MathMax(open[i], close[i]);
      double lower = MathMin(open[i], close[i]) - low[i];
      double percent = body / range * 100.0;
      bool bull = close[i] > open[i];
      bool bear = close[i] < open[i];

      bool bullEngulf = bull && close[i+1] < open[i+1] &&
         MathMax(open[i], close[i]) >= MathMax(open[i+1], close[i+1]) &&
         MathMin(open[i], close[i]) <= MathMin(open[i+1], close[i+1]);
      bool bearEngulf = bear && close[i+1] > open[i+1] &&
         MathMax(open[i], close[i]) >= MathMax(open[i+1], close[i+1]) &&
         MathMin(open[i], close[i]) <= MathMin(open[i+1], close[i+1]);

      bool hammer = lower >= body * WickRatio && upper <= body * 0.5;
      bool shooting = upper >= body * WickRatio && lower <= body * 0.5;
      bool bullMomentum = bull && percent >= StrongBodyPercent;
      bool bearMomentum = bear && percent >= StrongBodyPercent;
      bool bullPattern = bullEngulf || (hammer && bull);
      bool bearPattern = bearEngulf || (shooting && bear);

      string pattern = "NORMAL";
      if(percent <= DojiPercent) pattern = "DOJI";
      else if(bullEngulf) pattern = "BULLISH ENGULFING";
      else if(bearEngulf) pattern = "BEARISH ENGULFING";
      else if(hammer) pattern = "HAMMER";
      else if(shooting) pattern = "SHOOTING STAR";
      else if(bullMomentum) pattern = "BULLISH MOMENTUM";
      else if(bearMomentum) pattern = "BEARISH MOMENTUM";

      bool rsiBull = r7[i] > RSI_Midline && r14[i] > RSI_Midline && r21[i] > RSI_Midline;
      bool rsiBear = r7[i] < RSI_Midline && r14[i] < RSI_Midline && r21[i] < RSI_Midline;
      bool emaBull = e20[i] > e50[i] && e50[i] > e200[i] && close[i] > e20[i];
      bool emaBear = e20[i] < e50[i] && e50[i] < e200[i] && close[i] < e20[i];

      int buyScore = 0, sellScore = 0;
      if(bullPattern) buyScore += 2;
      if(bearPattern) sellScore += 2;
      if(rsiBull) buyScore += 2;
      if(rsiBear) sellScore += 2;
      if(emaBull) buyScore += 2;
      if(emaBear) sellScore += 2;
      if(bullMomentum) buyScore += 1;
      if(bearMomentum) sellScore += 1;

      bool buySignal = dataReady && bullPattern &&
         buyScore >= MinimumSignalScore && buyScore > sellScore && mtfBull;
      bool sellSignal = dataReady && bearPattern &&
         sellScore >= MinimumSignalScore && sellScore > buyScore && mtfBear;

      if(buySignal) BuyBuffer[i] = low[i] - ArrowDistancePoints * _Point;
      if(sellSignal) SellBuffer[i] = high[i] + ArrowDistancePoints * _Point;

      if(i == 1)
      {
         buyScoreLatest = buyScore;
         sellScoreLatest = sellScore;
         latestPattern = pattern;
         latestSignal = buySignal ? "BUY" : sellSignal ? "SELL" : "WAIT";
         htfBullLatest = htfBull;
         htfBearLatest = htfBear;
         htfReadyLatest = htfReady;
         latestDataReady = dataReady;
      }
   }

   if(EnableDashboard)
   {
      Comment(
         "===== NEXA CANDLE ANALYST V1.5 =====\n",
         "Symbol: ", _Symbol, "\n",
         "Chart TF: ", EnumToString(_Period), "\n",
         "Candle: ", latestPattern, "\n",
         "RSI 7: ", DoubleToString(r7[1], 1), "\n",
         "RSI 14: ", DoubleToString(r14[1], 1), "\n",
         "RSI 21: ", DoubleToString(r21[1], 1), "\n",
         "HTF BULL: ", htfBullLatest, "\n",
         "HTF BEAR: ", htfBearLatest, "\n",
         "HTF READY: ", htfReadyLatest, "/", AvailableHTF, "\n",
         "BUY SCORE: ", buyScoreLatest, "/7\n",
         "SELL SCORE: ", sellScoreLatest, "/7\n",
         "SIGNAL: ", latestSignal, "\n",
         "STATUS: ", latestDataReady ? "DATA READY" : "LOADING HTF DATA",
         "\n===================================="
      );
   }
   else Comment("");

   if(EnableAlerts && time[1] != LastAlertTime)
   {
      if(latestSignal == "BUY" || latestSignal == "SELL")
         Alert("NEXA V1.5 ", latestSignal, " | ", _Symbol, " | ", EnumToString(_Period));
      LastAlertTime = time[1];
   }
   return rates_total;
}
//+------------------------------------------------------------------+
