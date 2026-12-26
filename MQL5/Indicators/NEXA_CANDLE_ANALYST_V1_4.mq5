//+------------------------------------------------------------------+
//| NEXA CANDLE ANALYST V1.4                                        |
//| NEXA AI MEDIA - Multi Timeframe Signal Engine                    |
//+------------------------------------------------------------------+
#property copyright "NEXA AI MEDIA"
#property version "1.40"
#property description "Candle RSI EMA Multi Timeframe Analyzer"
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

//--- General settings
input bool EnableDashboard = true;
input bool EnableAlerts = false;
input bool EnableMTFFilter = true;
input int MinimumSignalScore = 5;
input int MinimumHTFConfirmations = 2;
input int ArrowDistancePoints = 50;

//--- RSI
input int RSI_Fast = 7;
input int RSI_Medium = 14;
input int RSI_Slow = 21;
input double RSI_Midline = 50.0;

//--- EMA
input int EMA_Fast = 20;
input int EMA_Medium = 50;
input int EMA_Slow = 200;

//--- Candle
input double StrongBodyPercent = 70.0;
input double DojiPercent = 10.0;
input double WickRatio = 2.0;

//--- Buffers
double BuyBuffer[];
double SellBuffer[];

//--- Current timeframe handles
int hRSI7, hRSI14, hRSI21;
int hEMA20, hEMA50, hEMA200;

//--- Higher timeframe handles
int hHTF20[3];
int hHTF50[3];
int hHTF200[3];

ENUM_TIMEFRAMES HigherTF[3];

int AvailableHTF = 0;
datetime LastAlertTime = 0;

//+------------------------------------------------------------------+
//| Get next higher timeframe                                        |
//+------------------------------------------------------------------+
ENUM_TIMEFRAMES GetHigherTF(
   ENUM_TIMEFRAMES tf,
   int step
)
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
//| Create higher timeframe handles                                  |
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

      hHTF20[j] = iMA(
         _Symbol, HigherTF[j], EMA_Fast, 0,
         MODE_EMA, PRICE_CLOSE
      );

      hHTF50[j] = iMA(
         _Symbol, HigherTF[j], EMA_Medium, 0,
         MODE_EMA, PRICE_CLOSE
      );

      hHTF200[j] = iMA(
         _Symbol, HigherTF[j], EMA_Slow, 0,
         MODE_EMA, PRICE_CLOSE
      );

      if(hHTF20[j] == INVALID_HANDLE ||
         hHTF50[j] == INVALID_HANDLE ||
         hHTF200[j] == INVALID_HANDLE)
      {
         return false;
      }

      AvailableHTF++;
   }

   return true;
}

//+------------------------------------------------------------------+
//| Read higher timeframe trend                                      |
//+------------------------------------------------------------------+
int GetHTFTrend(int index)
{
   double a[1], b[1], c[1];

   if(CopyBuffer(hHTF20[index], 0, 1, 1, a) != 1)
      return 0;

   if(CopyBuffer(hHTF50[index], 0, 1, 1, b) != 1)
      return 0;

   if(CopyBuffer(hHTF200[index], 0, 1, 1, c) != 1)
      return 0;

   if(a[0] > b[0] && b[0] > c[0])
      return 1;

   if(a[0] < b[0] && b[0] < c[0])
      return -1;

   return 0;
}

//+------------------------------------------------------------------+
//| Initialization                                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   if(MinimumSignalScore < 1 ||
      MinimumSignalScore > 7 ||
      MinimumHTFConfirmations < 1 ||
      MinimumHTFConfirmations > 3 ||
      RSI_Fast < 2 || RSI_Medium < 2 ||
      RSI_Slow < 2 ||
      EMA_Fast < 2 || EMA_Medium < 2 ||
      EMA_Slow < 2)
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
      return INIT_FAILED;

   if(!CreateHTFHandles())
      return INIT_FAILED;

   IndicatorSetString(
      INDICATOR_SHORTNAME,
      "NEXA CANDLE ANALYST V1.4"
   );

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Release resources                                                |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   IndicatorRelease(hRSI7);
   IndicatorRelease(hRSI14);
   IndicatorRelease(hRSI21);

   IndicatorRelease(hEMA20);
   IndicatorRelease(hEMA50);
   IndicatorRelease(hEMA200);

   for(int j = 0; j < 3; j++)
   {
      if(hHTF20[j] != INVALID_HANDLE)
         IndicatorRelease(hHTF20[j]);

      if(hHTF50[j] != INVALID_HANDLE)
         IndicatorRelease(hHTF50[j]);

      if(hHTF200[j] != INVALID_HANDLE)
         IndicatorRelease(hHTF200[j]);
   }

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

   double r7[], r14[], r21[];
   double e20[], e50[], e200[];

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

   if(CopyBuffer(hRSI7, 0, 0, rates_total, r7) != rates_total)
      return prev_calculated;

   if(CopyBuffer(hRSI14, 0, 0, rates_total, r14) != rates_total)
      return prev_calculated;

   if(CopyBuffer(hRSI21, 0, 0, rates_total, r21) != rates_total)
      return prev_calculated;

   if(CopyBuffer(hEMA20, 0, 0, rates_total, e20) != rates_total)
      return prev_calculated;

   if(CopyBuffer(hEMA50, 0, 0, rates_total, e50) != rates_total)
      return prev_calculated;

   if(CopyBuffer(hEMA200, 0, 0, rates_total, e200) != rates_total)
      return prev_calculated;

   int htfBull = 0;
   int htfBear = 0;
   int htfReady = 0;

   if(EnableMTFFilter)
   {
      for(int j = 0; j < 3; j++)
      {
         if(hHTF20[j] == INVALID_HANDLE)
            continue;

         int trend = GetHTFTrend(j);

         if(trend == 1)
         {
            htfBull++;
            htfReady++;
         }
         else if(trend == -1)
         {
            htfBear++;
            htfReady++;
         }
         else
         {
            double test[1];

            if(CopyBuffer(hHTF20[j], 0, 1, 1, test) == 1)
               htfReady++;
         }
      }
   }

   int requiredHTF = MathMin(
      MinimumHTFConfirmations,
      AvailableHTF
   );

   bool mtfBull =
      !EnableMTFFilter ||
      (htfReady == AvailableHTF &&
       htfBull >= requiredHTF);

   bool mtfBear =
      !EnableMTFFilter ||
      (htfReady == AvailableHTF &&
       htfBear >= requiredHTF);

   for(int i = rates_total - 1; i >= 0; i--)
   {
      BuyBuffer[i] = EMPTY_VALUE;
      SellBuffer[i] = EMPTY_VALUE;
   }

   int buyScoreLatest = 0;
   int sellScoreLatest = 0;

   string latestPattern = "NORMAL";
   string latestSignal = "WAIT";

   bool dataReady =
      !EnableMTFFilter ||
      (AvailableHTF > 0 && htfReady == AvailableHTF);

   for(int i = rates_total - 3; i >= 1; i--)
   {
      double range = high[i] - low[i];
      double body = MathAbs(close[i] - open[i]);

      if(range <= 0 || body <= 0)
         continue;

      double upper =
         high[i] - MathMax(open[i], close[i]);

      double lower =
         MathMin(open[i], close[i]) - low[i];

      double percent = body / range * 100.0;

      bool bull = close[i] > open[i];
      bool bear = close[i] < open[i];

      //--- Candle patterns
      bool bullEngulf =
         bull && close[i+1] < open[i+1] &&
         MathMax(open[i],close[i]) >=
         MathMax(open[i+1],close[i+1]) &&
         MathMin(open[i],close[i]) <=
         MathMin(open[i+1],close[i+1]);

      bool bearEngulf =
         bear && close[i+1] > open[i+1] &&
         MathMax(open[i],close[i]) >=
         MathMax(open[i+1],close[i+1]) &&
         MathMin(open[i],close[i]) <=
         MathMin(open[i+1],close[i+1]);

      bool hammer =
         lower >= body * WickRatio &&
         upper <= body * 0.5;

      bool shooting =
         upper >= body * WickRatio &&
         lower <= body * 0.5;

      bool bullMomentum =
         bull && percent >= StrongBodyPercent;

      bool bearMomentum =
         bear && percent >= StrongBodyPercent;

      bool bullPattern =
         bullEngulf || (hammer && bull);

      bool bearPattern =
         bearEngulf || (shooting && bear);

      string pattern = "NORMAL";

      if(percent <= DojiPercent)
         pattern = "DOJI";
      else if(bullEngulf)
         pattern = "BULLISH ENGULFING";
      else if(bearEngulf)
         pattern = "BEARISH ENGULFING";
      else if(hammer)
         pattern = "HAMMER";
      else if(shooting)
         pattern = "SHOOTING STAR";
      else if(bullMomentum)
         pattern = "BULLISH MOMENTUM";
      else if(bearMomentum)
         pattern = "BEARISH MOMENTUM";

      //--- RSI
      bool rsiBull =
         r7[i] > RSI_Midline &&
         r14[i] > RSI_Midline &&
         r21[i] > RSI_Midline;

      bool rsiBear =
         r7[i] < RSI_Midline &&
         r14[i] < RSI_Midline &&
         r21[i] < RSI_Midline;

      //--- Current EMA trend
      bool emaBull =
         e20[i] > e50[i] &&
         e50[i] > e200[i] &&
         close[i] > e20[i];

      bool emaBear =
         e20[i] < e50[i] &&
         e50[i] < e200[i] &&
         close[i] < e20[i];

      //--- Signal score
      int buyScore = 0;
      int sellScore = 0;

      if(bullPattern) buyScore += 2;
      if(bearPattern) sellScore += 2;

      if(rsiBull) buyScore += 2;
      if(rsiBear) sellScore += 2;

      if(emaBull) buyScore += 2;
      if(emaBear) sellScore += 2;

      if(bullMomentum) buyScore += 1;
      if(bearMomentum) sellScore += 1;

      //--- Final signal and MTF filter
      bool buySignal =
         dataReady &&
         bullPattern &&
         buyScore >= MinimumSignalScore &&
         buyScore > sellScore &&
         mtfBull;

      bool sellSignal =
         dataReady &&
         bearPattern &&
         sellScore >= MinimumSignalScore &&
         sellScore > buyScore &&
         mtfBear;

      if(buySignal)
         BuyBuffer[i] =
            low[i] - ArrowDistancePoints * _Point;

      if(sellSignal)
         SellBuffer[i] =
            high[i] + ArrowDistancePoints * _Point;

      if(i == 1)
      {
         buyScoreLatest = buyScore;
         sellScoreLatest = sellScore;
         latestPattern = pattern;

         latestSignal =
            buySignal ? "BUY" :
            sellSignal ? "SELL" : "WAIT";
      }
   }

   //--- Dashboard
   if(EnableDashboard)
   {
      Comment(
         "===== NEXA CANDLE ANALYST V1.4 =====\n",
         "Symbol: ", _Symbol, "\n",
         "Chart TF: ", EnumToString(_Period), "\n",
         "Candle: ", latestPattern, "\n",
         "RSI 7: ", DoubleToString(r7[1],1), "\n",
         "RSI 14: ", DoubleToString(r14[1],1), "\n",
         "RSI 21: ", DoubleToString(r21[1],1), "\n",
         "HTF BULL: ", htfBull, "\n",
         "HTF BEAR: ", htfBear, "\n",
         "HTF READY: ", htfReady, "/", AvailableHTF, "\n",
         "BUY SCORE: ", buyScoreLatest, "/7\n",
         "SELL SCORE: ", sellScoreLatest, "/7\n",
         "SIGNAL: ", latestSignal, "\n",
         "STATUS: ",
         dataReady ? "DATA READY" : "LOADING HTF DATA",
         "\n===================================="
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
            "NEXA V1.4 ",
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
