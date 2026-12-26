//+------------------------------------------------------------------+
//|              NEXA CANDLE ANALYST V1.1                            |
//|              NEXA AI MEDIA                                       |
//|              XAUUSD - All Timeframes                             |
//+------------------------------------------------------------------+
#property copyright "NEXA AI MEDIA"
#property version   "1.10"
#property description "Advanced Candlestick Pattern and Momentum Reader"
#property indicator_chart_window
#property indicator_buffers 2
#property indicator_plots   2

// BUY
#property indicator_label1 "BUY"
#property indicator_type1 DRAW_ARROW
#property indicator_color1 clrLime
#property indicator_width1 2

// SELL
#property indicator_label2 "SELL"
#property indicator_type2 DRAW_ARROW
#property indicator_color2 clrRed
#property indicator_width2 2

//--- Settings
input double DojiPercent = 10.0;
input double StrongBodyPercent = 70.0;
input double MarubozuPercent = 90.0;
input double WickRatio = 2.0;
input bool EnableAlerts = false;
input bool EnableDashboard = true;
input bool EnableMomentumSignals = true;
input int ArrowDistancePoints = 50;

//--- Buffers
double BuyBuffer[];
double SellBuffer[];

//--- Alert control
datetime LastAlertTime = 0;

//+------------------------------------------------------------------+
//| Candle functions                                                 |
//+------------------------------------------------------------------+
double Body(const int i,
            const double &open[],
            const double &close[])
{
   return MathAbs(close[i] - open[i]);
}

double CandleRange(const int i,
                   const double &high[],
                   const double &low[])
{
   return high[i] - low[i];
}

double UpperWick(const int i,
                 const double &open[],
                 const double &high[],
                 const double &close[])
{
   return high[i] - MathMax(open[i], close[i]);
}

double LowerWick(const int i,
                 const double &open[],
                 const double &low[],
                 const double &close[])
{
   return MathMin(open[i], close[i]) - low[i];
}

bool Bull(const int i,
          const double &open[],
          const double &close[])
{
   return close[i] > open[i];
}

bool Bear(const int i,
          const double &open[],
          const double &close[])
{
   return close[i] < open[i];
}

double BodyHigh(const int i,
                const double &open[],
                const double &close[])
{
   return MathMax(open[i], close[i]);
}

double BodyLow(const int i,
               const double &open[],
               const double &close[])
{
   return MathMin(open[i], close[i]);
}

double BodyPercent(const int i,
                   const double &open[],
                   const double &high[],
                   const double &low[],
                   const double &close[])
{
   double r = CandleRange(i, high, low);

   if(r <= 0)
      return 0;

   return Body(i, open, close) / r * 100.0;
}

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

   IndicatorSetString(
      INDICATOR_SHORTNAME,
      "NEXA CANDLE ANALYST V1.1"
   );

   return INIT_SUCCEEDED;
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
   if(rates_total < 5)
      return 0;

   ArraySetAsSeries(time, true);
   ArraySetAsSeries(open, true);
   ArraySetAsSeries(high, true);
   ArraySetAsSeries(low, true);
   ArraySetAsSeries(close, true);

   ArraySetAsSeries(BuyBuffer, true);
   ArraySetAsSeries(SellBuffer, true);

   for(int i = 0; i < rates_total; i++)
   {
      BuyBuffer[i] = EMPTY_VALUE;
      SellBuffer[i] = EMPTY_VALUE;
   }

   string latestPattern = "NORMAL";
   string latestMomentum = "NEUTRAL";
   string latestSignal = "WAIT";

   // Closed candles only.
   // i+2 is needed for three-candle patterns.
   for(int i = rates_total - 3; i >= 1; i--)
   {
      double body = Body(i, open, close);
      double range = CandleRange(i, high, low);

      if(range <= 0 || body <= 0)
         continue;

      double upper = UpperWick(i, open, high, close);
      double lower = LowerWick(i, open, low, close);
      double percent = BodyPercent(i, open, high, low, close);

      bool bullish = Bull(i, open, close);
      bool bearish = Bear(i, open, close);

      bool buy = false;
      bool sell = false;
      string pattern = "NORMAL";

      // 1. DOJI
      if(percent <= DojiPercent)
         pattern = "DOJI";

      // 2. ENGULFING
      bool bullEngulf =
         bullish && Bear(i+1, open, close) &&
         BodyHigh(i, open, close) >= BodyHigh(i+1, open, close) &&
         BodyLow(i, open, close) <= BodyLow(i+1, open, close);

      bool bearEngulf =
         bearish && Bull(i+1, open, close) &&
         BodyHigh(i, open, close) >= BodyHigh(i+1, open, close) &&
         BodyLow(i, open, close) <= BodyLow(i+1, open, close);

      if(bullEngulf)
      {
         pattern = "BULLISH ENGULFING";
         buy = true;
      }

      if(bearEngulf)
      {
         pattern = "BEARISH ENGULFING";
         sell = true;
      }

      // 3. HAMMER FAMILY
      bool hammerShape =
         lower >= body * WickRatio &&
         upper <= body * 0.5;

      bool shootingShape =
         upper >= body * WickRatio &&
         lower <= body * 0.5;

      if(hammerShape)
      {
         if(Bear(i+1, open, close))
            pattern = "HAMMER / HANGING MAN";
         else
            pattern = "HAMMER SHAPE";
      }

      if(shootingShape)
      {
         if(Bull(i+1, open, close))
            pattern = "SHOOTING STAR / INVERTED";
         else
            pattern = "INVERTED HAMMER SHAPE";
      }

      // 4. THREE CANDLE PATTERNS
      double oldMid =
         (open[i+2] + close[i+2]) / 2.0;

      bool smallMiddle =
         Body(i+1, open, close) <
         Body(i+2, open, close) * 0.5;

      bool morningStar =
         Bear(i+2, open, close) &&
         smallMiddle &&
         bullish &&
         close[i] > oldMid;

      bool eveningStar =
         Bull(i+2, open, close) &&
         smallMiddle &&
         bearish &&
         close[i] < oldMid;

      if(morningStar)
      {
         pattern = "MORNING STAR";
         buy = true;
      }

      if(eveningStar)
      {
         pattern = "EVENING STAR";
         sell = true;
      }

      // 5. PIERCING LINE
      bool piercing =
         Bear(i+1, open, close) &&
         bullish &&
         open[i] < low[i+1] &&
         close[i] > oldMid &&
         close[i] < open[i+1];

      if(piercing)
      {
         pattern = "PIERCING LINE";
         buy = true;
      }

      // 6. DARK CLOUD COVER
      bool darkCloud =
         Bull(i+1, open, close) &&
         bearish &&
         open[i] > high[i+1] &&
         close[i] < oldMid &&
         close[i] > open[i+1];

      if(darkCloud)
      {
         pattern = "DARK CLOUD COVER";
         sell = true;
      }

      // 7. HARAMI
      bool bullHarami =
         Bear(i+1, open, close) &&
         bullish &&
         BodyHigh(i, open, close) < BodyHigh(i+1, open, close) &&
         BodyLow(i, open, close) > BodyLow(i+1, open, close);

      bool bearHarami =
         Bull(i+1, open, close) &&
         bearish &&
         BodyHigh(i, open, close) < BodyHigh(i+1, open, close) &&
         BodyLow(i, open, close) > BodyLow(i+1, open, close);

      if(bullHarami)
      {
         pattern = "BULLISH HARAMI";
         buy = true;
      }

      if(bearHarami)
      {
         pattern = "BEARISH HARAMI";
         sell = true;
      }

      // 8. MARUBOZU
      if(percent >= MarubozuPercent)
      {
         if(bullish)
         {
            pattern = "BULLISH MARUBOZU";
            buy = true;
         }
         else if(bearish)
         {
            pattern = "BEARISH MARUBOZU";
            sell = true;
         }
      }

      // 9. TWEEZER TOP / BOTTOM
      double tolerance = MathMax(
         range * 0.10,
         _Point * 2
      );

      bool tweezerTop =
         Bull(i+1, open, close) &&
         bearish &&
         MathAbs(high[i] - high[i+1]) <= tolerance;

      bool tweezerBottom =
         Bear(i+1, open, close) &&
         bullish &&
         MathAbs(low[i] - low[i+1]) <= tolerance;

      if(tweezerTop)
      {
         pattern = "TWEEZER TOP";
         sell = true;
      }

      if(tweezerBottom)
      {
         pattern = "TWEEZER BOTTOM";
         buy = true;
      }

      // 10. THREE WHITE SOLDIERS
      bool threeSoldiers =
         bullish &&
         Bull(i+1, open, close) &&
         Bull(i+2, open, close) &&
         close[i] > close[i+1] &&
         close[i+1] > close[i+2];

      bool threeCrows =
         bearish &&
         Bear(i+1, open, close) &&
         Bear(i+2, open, close) &&
         close[i] < close[i+1] &&
         close[i+1] < close[i+2];

      if(threeSoldiers)
      {
         pattern = "THREE WHITE SOLDIERS";
         buy = true;
      }

      if(threeCrows)
      {
         pattern = "THREE BLACK CROWS";
         sell = true;
      }

      // 11. MOMENTUM
      if(EnableMomentumSignals &&
         percent >= StrongBodyPercent)
      {
         if(bullish)
         {
            buy = true;
            if(pattern == "NORMAL")
               pattern = "BULLISH MOMENTUM";
         }
         else if(bearish)
         {
            sell = true;
            if(pattern == "NORMAL")
               pattern = "BEARISH MOMENTUM";
         }
      }

      // Avoid conflicting BUY and SELL signals.
      if(buy && sell)
      {
         buy = false;
         sell = false;
      }

      double offset = ArrowDistancePoints * _Point;

      if(buy)
         BuyBuffer[i] = low[i] - offset;

      if(sell)
         SellBuffer[i] = high[i] + offset;

      // Latest closed candle
      if(i == 1)
      {
         latestPattern = pattern;

         if(percent >= StrongBodyPercent)
            latestMomentum = bullish ?
               "STRONG BULLISH" : "STRONG BEARISH";
         else
            latestMomentum = bullish ?
               "BULLISH" : bearish ?
               "BEARISH" : "NEUTRAL";

         latestSignal = buy ? "BUY" :
                        sell ? "SELL" : "WAIT";
      }
   }

   // DASHBOARD
   if(EnableDashboard)
   {
      Comment(
         "===== NEXA CANDLE ANALYST V1.1 =====\n",
         "Symbol: ", _Symbol, "\n",
         "Timeframe: ", EnumToString(_Period), "\n",
         "Pattern: ", latestPattern, "\n",
         "Momentum: ", latestMomentum, "\n",
         "Signal: ", latestSignal, "\n",
         "Status: CLOSED CANDLE ANALYSIS\n",
         "===================================="
      );
   }
   else
   {
      Comment("");
   }

   // ALERT ONLY ONCE PER CLOSED CANDLE
   if(EnableAlerts && time[1] != LastAlertTime)
   {
      if(latestSignal == "BUY" ||
         latestSignal == "SELL")
      {
         Alert(
            "NEXA CANDLE ANALYST: ",
            latestSignal,
            " | ",
            _Symbol,
            " | ",
            EnumToString(_Period),
            " | ",
            latestPattern
         );
      }

      LastAlertTime = time[1];
   }

   return rates_total;
}
//+------------------------------------------------------------------+
