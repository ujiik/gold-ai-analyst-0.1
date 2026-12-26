
 //+------------------------------------------------------------------+
 //| NEXA CANDLE ANALYST V1.3                                        |
 //| Advanced Signal Engine - NEXA AI MEDIA                          |
 //| XAUUSD | All Timeframes                                         |
 //+------------------------------------------------------------------+
 #property copyright "NEXA AI MEDIA"
 #property version "1.30"
 #property description "Advanced Candle RSI EMA Signal Scoring"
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
 input int MinimumSignalScore = 5;
 input int ArrowDistancePoints = 50;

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

 //--- Indicator buffers
 double BuyBuffer[];
 double SellBuffer[];

 //--- Handles
 int hRSI7 = INVALID_HANDLE;
 int hRSI14 = INVALID_HANDLE;
 int hRSI21 = INVALID_HANDLE;

 int hEMA20 = INVALID_HANDLE;
 int hEMA50 = INVALID_HANDLE;
 int hEMA200 = INVALID_HANDLE;

 datetime LastAlertTime = 0;

 //+------------------------------------------------------------------+
 //| Initialization                                                   |
 //+------------------------------------------------------------------+
 int OnInit()
 {
    if(MinimumSignalScore < 1 ||
       MinimumSignalScore > 7 ||
       RSI_Fast < 2 ||
       RSI_Medium < 2 ||
       RSI_Slow < 2 ||
       EMA_Fast < 2 ||
       EMA_Medium < 2 ||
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

    hEMA20 = iMA(_Symbol, _Period, EMA_Fast, 0, MODE_EMA, PRICE_CLOSE);
    hEMA50 = iMA(_Symbol, _Period, EMA_Medium, 0, MODE_EMA, PRICE_CLOSE);
    hEMA200 = iMA(_Symbol, _Period, EMA_Slow, 0, MODE_EMA, PRICE_CLOSE);

    if(hRSI7 == INVALID_HANDLE ||
       hRSI14 == INVALID_HANDLE ||
       hRSI21 == INVALID_HANDLE ||
       hEMA20 == INVALID_HANDLE ||
       hEMA50 == INVALID_HANDLE ||
       hEMA200 == INVALID_HANDLE)
    {
       Print("NEXA V1.3: Indicator handle error.");
       return INIT_FAILED;
    }

    IndicatorSetString(
       INDICATOR_SHORTNAME,
       "NEXA CANDLE ANALYST V1.3"
    );

    return INIT_SUCCEEDED;
 }

 //+------------------------------------------------------------------+
 //| Release resources                                                 |
 //+------------------------------------------------------------------+
 void OnDeinit(const int reason)
 {
    if(hRSI7 != INVALID_HANDLE) IndicatorRelease(hRSI7);
    if(hRSI14 != INVALID_HANDLE) IndicatorRelease(hRSI14);
    if(hRSI21 != INVALID_HANDLE) IndicatorRelease(hRSI21);

    if(hEMA20 != INVALID_HANDLE) IndicatorRelease(hEMA20);
    if(hEMA50 != INVALID_HANDLE) IndicatorRelease(hEMA50);
    if(hEMA200 != INVALID_HANDLE) IndicatorRelease(hEMA200);

    Comment("");
 }

 //+------------------------------------------------------------------+
 //| Main calculation                                                  |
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

    if(BarsCalculated(hRSI7) < rates_total ||
       BarsCalculated(hRSI14) < rates_total ||
       BarsCalculated(hRSI21) < rates_total ||
       BarsCalculated(hEMA20) < rates_total ||
       BarsCalculated(hEMA50) < rates_total ||
       BarsCalculated(hEMA200) < rates_total)
       return prev_calculated;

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

    for(int i = rates_total - 1; i >= 0; i--)
    {
       BuyBuffer[i] = EMPTY_VALUE;
       SellBuffer[i] = EMPTY_VALUE;
    }

    int latestBuyScore = 0;
    int latestSellScore = 0;

    string latestPattern = "NORMAL";
    string latestTrend = "NEUTRAL";
    string latestMomentum = "NEUTRAL";
    string latestSignal = "WAIT";

    for(int i = rates_total - 3; i >= 1; i--)
    {
       double range = high[i] - low[i];
       double body = MathAbs(close[i] - open[i]);

       if(range <= 0 || body <= 0)
          continue;

       double upper = high[i] - MathMax(open[i], close[i]);
       double lower = MathMin(open[i], close[i]) - low[i];

       double bodyPercent = body / range * 100.0;

       bool bull = close[i] > open[i];
       bool bear = close[i] < open[i];

       //--- Candle patterns
       bool bullEngulf =
          bull && bear == false &&
          close[i+1] < open[i+1] &&
          MathMax(open[i], close[i]) >=
          MathMax(open[i+1], close[i+1]) &&
          MathMin(open[i], close[i]) <=
          MathMin(open[i+1], close[i+1]);

       bool bearEngulf =
          bear &&
          close[i+1] > open[i+1] &&
          MathMax(open[i], close[i]) >=
          MathMax(open[i+1], close[i+1]) &&
          MathMin(open[i], close[i]) <=
          MathMin(open[i+1], close[i+1]);

       bool hammer =
          lower >= body * WickRatio &&
          upper <= body * 0.5;

       bool shootingStar =
          upper >= body * WickRatio &&
          lower <= body * 0.5;

       bool bullHarami =
          close[i+1] < open[i+1] &&
          bull &&
          MathMax(open[i], close[i]) <
          MathMax(open[i+1], close[i+1]) &&
          MathMin(open[i], close[i]) >
          MathMin(open[i+1], close[i+1]);

       bool bearHarami =
          close[i+1] > open[i+1] &&
          bear &&
          MathMax(open[i], close[i]) <
          MathMax(open[i+1], close[i+1]) &&
          MathMin(open[i], close[i]) >
          MathMin(open[i+1], close[i+1]);

       double previousMid =
          (open[i+2] + close[i+2]) / 2.0;

       bool smallMiddle =
          MathAbs(close[i+1] - open[i+1]) <
          MathAbs(close[i+2] - open[i+2]) * 0.5;

       bool morningStar =
          close[i+2] < open[i+2] &&
          smallMiddle &&
          bull &&
          close[i] > previousMid;

       bool eveningStar =
          close[i+2] > open[i+2] &&
          smallMiddle &&
          bear &&
          close[i] < previousMid;

       bool bullMomentum =
          bull && bodyPercent >= StrongBodyPercent;

       bool bearMomentum =
          bear && bodyPercent >= StrongBodyPercent;

       bool bullPattern =
          bullEngulf || bullHarami ||
          morningStar || (hammer && bull);

       bool bearPattern =
          bearEngulf || bearHarami ||
          eveningStar || (shootingStar && bear);

       string pattern = "NORMAL";

       if(bodyPercent <= DojiPercent)
          pattern = "DOJI";

       if(bullEngulf) pattern = "BULLISH ENGULFING";
       else if(bearEngulf) pattern = "BEARISH ENGULFING";
       else if(bullHarami) pattern = "BULLISH HARAMI";
       else if(bearHarami) pattern = "BEARISH HARAMI";
       else if(morningStar) pattern = "MORNING STAR";
       else if(eveningStar) pattern = "EVENING STAR";
       else if(hammer) pattern = "HAMMER SHAPE";
       else if(shootingStar) pattern = "SHOOTING STAR";
       else if(bullMomentum) pattern = "BULLISH MOMENTUM";
       else if(bearMomentum) pattern = "BEARISH MOMENTUM";

       //--- RSI confirmation
       bool rsiBull =
          r7[i] > RSI_Midline &&
          r14[i] > RSI_Midline &&
          r21[i] > RSI_Midline;

       bool rsiBear =
          r7[i] < RSI_Midline &&
          r14[i] < RSI_Midline &&
          r21[i] < RSI_Midline;

       //--- EMA confirmation
       bool emaBull =
          e20[i] > e50[i] &&
          e50[i] > e200[i] &&
          close[i] > e20[i];

       bool emaBear =
          e20[i] < e50[i] &&
          e50[i] < e200[i] &&
          close[i] < e20[i];

       //--- Score calculation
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

       //--- Final signal
       bool buySignal =
          bullPattern &&
          buyScore >= MinimumSignalScore &&
          buyScore > sellScore;

       bool sellSignal =
          bearPattern &&
          sellScore >= MinimumSignalScore &&
          sellScore > buyScore;

       double offset = ArrowDistancePoints * _Point;

       if(buySignal)
          BuyBuffer[i] = low[i] - offset;

       if(sellSignal)
          SellBuffer[i] = high[i] + offset;

       //--- Latest closed candle dashboard data
       if(i == 1)
       {
          latestBuyScore = buyScore;
          latestSellScore = sellScore;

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
          "===== NEXA CANDLE ANALYST V1.3 =====\n",
          "Symbol: ", _Symbol, "\n",
          "Timeframe: ", EnumToString(_Period), "\n",
          "Pattern: ", latestPattern, "\n",
          "Trend: ", latestTrend, "\n",
          "RSI Momentum: ", latestMomentum, "\n",
          "RSI 7: ", DoubleToString(r7[1], 1), "\n",
          "RSI 14: ", DoubleToString(r14[1], 1), "\n",
          "RSI 21: ", DoubleToString(r21[1], 1), "\n",
          "BUY SCORE: ", latestBuyScore, "/7\n",
          "SELL SCORE: ", latestSellScore, "/7\n",
          "SIGNAL: ", latestSignal, "\n",
          "STATUS: CLOSED CANDLE\n",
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
       if(latestSignal == "BUY" || latestSignal == "SELL")
       {
          Alert(
             "NEXA V1.3: ",
             latestSignal,
             " | ",
             _Symbol,
             " | ",
             EnumToString(_Period),
             " | BUY SCORE: ",
             latestBuyScore,
             " | SELL SCORE: ",
             latestSellScore
          );
       }

       LastAlertTime = time[1];
    }

    return rates_total;
 }
 //+------------------------------------------------------------------+
