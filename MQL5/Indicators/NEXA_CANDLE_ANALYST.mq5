//+------------------------------------------------------------------+
//|                 NEXA CANDLE ANALYST                              |
//|                 Version 1.0                                      |
//|                 Instrument: XAUUSD                               |
//|                 All Timeframes                                   |
//+------------------------------------------------------------------+
#property copyright "NEXA AI MEDIA"
#property version   "1.00"
#property description "Candle Pattern and Momentum Analyzer"
#property indicator_chart_window
#property indicator_buffers 2
#property indicator_plots   2

// BUY Arrow
#property indicator_label1  "BUY Signal"
#property indicator_type1   DRAW_ARROW
#property indicator_color1  clrLime
#property indicator_width1  2

// SELL Arrow
#property indicator_label2  "SELL Signal"
#property indicator_type2   DRAW_ARROW
#property indicator_color2  clrRed
#property indicator_width2  2

//--- Input settings
input double DojiBodyPercent = 10.0;
input double StrongBodyPercent = 70.0;
input bool EnableEngulfing = true;
input bool EnableHammer = true;
input bool EnableMomentum = true;
input bool EnableAlerts = false;

//--- Indicator buffers
double BuyBuffer[];
double SellBuffer[];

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
      "NEXA CANDLE ANALYST V1.0"
   );

   return(INIT_SUCCEEDED);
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
   if(rates_total < 3)
      return(0);

   ArraySetAsSeries(open, true);
   ArraySetAsSeries(high, true);
   ArraySetAsSeries(low, true);
   ArraySetAsSeries(close, true);

   ArraySetAsSeries(time, true);

   ArraySetAsSeries(BuyBuffer, true);
   ArraySetAsSeries(SellBuffer, true);

   // Clear old signals
   for(int i = rates_total - 1; i >= 0; i--)
   {
      BuyBuffer[i] = EMPTY_VALUE;
      SellBuffer[i] = EMPTY_VALUE;
   }

   // Analyze CLOSED candles only
   for(int i = rates_total - 2; i >= 1; i--)
   {
      double body = MathAbs(close[i] - open[i]);
      double range = high[i] - low[i];

      if(range <= 0)
         continue;

      double upper = high[i] - MathMax(open[i], close[i]);
      double lower = MathMin(open[i], close[i]) - low[i];

      double bodyPercent = body / range * 100.0;

      bool bullish = close[i] > open[i];
      bool bearish = close[i] < open[i];

      bool bullishEngulfing = false;
      bool bearishEngulfing = false;
      bool hammer = false;
      bool shootingStar = false;

      // Engulfing patterns
      if(EnableEngulfing)
      {
         bullishEngulfing =
            bullish &&
            close[i+1] < open[i+1] &&
            open[i] <= close[i+1] &&
            close[i] >= open[i+1];

         bearishEngulfing =
            bearish &&
            close[i+1] > open[i+1] &&
            open[i] >= close[i+1] &&
            close[i] <= open[i+1];
      }

      // Hammer and Shooting Star
      if(EnableHammer && body > 0)
      {
         hammer =
            lower >= body * 2.0 &&
            upper <= body * 0.5;

         shootingStar =
            upper >= body * 2.0 &&
            lower <= body * 0.5;
      }

      // Momentum candle
      bool strongBull =
         EnableMomentum &&
         bullish &&
         bodyPercent >= StrongBodyPercent;

      bool strongBear =
         EnableMomentum &&
         bearish &&
         bodyPercent >= StrongBodyPercent;

      // BUY conditions
      bool buySignal =
         bullishEngulfing ||
         (hammer && bullish) ||
         strongBull;

      // SELL conditions
      bool sellSignal =
         bearishEngulfing ||
         (shootingStar && bearish) ||
         strongBear;

      // Draw arrows
      double offset = range * 0.25;

      if(buySignal)
         BuyBuffer[i] = low[i] - offset;

      if(sellSignal)
         SellBuffer[i] = high[i] + offset;
   }

   // Latest closed candle information
   int c = 1;

   double latestBody = MathAbs(close[c] - open[c]);
   double latestRange = high[c] - low[c];

   string candleType = "NORMAL";
   string momentum = "WEAK / NEUTRAL";

   if(latestRange > 0)
   {
      double ratio = latestBody / latestRange * 100.0;

      if(ratio <= DojiBodyPercent)
         candleType = "DOJI";

      if(EnableEngulfing &&
         close[c] > open[c] &&
         close[c+1] < open[c+1] &&
         open[c] <= close[c+1] &&
         close[c] >= open[c+1])
         candleType = "BULLISH ENGULFING";

      if(EnableEngulfing &&
         close[c] < open[c] &&
         close[c+1] > open[c+1] &&
         open[c] >= close[c+1] &&
         close[c] <= open[c+1])
         candleType = "BEARISH ENGULFING";

      if(EnableHammer && latestBody > 0)
      {
         double up = high[c] - MathMax(open[c],close[c]);
         double down = MathMin(open[c],close[c]) - low[c];

         if(down >= latestBody * 2.0 &&
            up <= latestBody * 0.5)
            candleType = "HAMMER";

         if(up >= latestBody * 2.0 &&
            down <= latestBody * 0.5)
            candleType = "SHOOTING STAR";
      }

      if(ratio >= StrongBodyPercent)
      {
         if(close[c] > open[c])
         {
            candleType = "BULLISH MOMENTUM";
            momentum = "STRONG BULLISH";
         }
         else if(close[c] < open[c])
         {
            candleType = "BEARISH MOMENTUM";
            momentum = "STRONG BEARISH";
         }
      }
   }

   Comment(
      "NEXA CANDLE ANALYST V1.0\n",
      "Symbol: ", _Symbol, "\n",
      "Timeframe: ", EnumToString(_Period), "\n",
      "Last Candle: ", candleType, "\n",
      "Momentum: ", momentum, "\n",
      "Signal: ",
      BuyBuffer[1] != EMPTY_VALUE ? "BUY" :
      SellBuffer[1] != EMPTY_VALUE ? "SELL" : "WAIT",
      "\n",
      "Analysis: Closed Candle"
   );

   return(rates_total);
}
//+------------------------------------------------------------------+
