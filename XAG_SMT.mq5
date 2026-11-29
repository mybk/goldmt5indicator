//+------------------------------------------------------------------+
//| XAG_SMT.mq5                                                      |
//| Alt pencerede XAGUSD mumlari + XAUUSD / XAGUSD SMT uyumsuzlugu   |
//+------------------------------------------------------------------+
#property copyright "XAG SMT"
#property version   "1.00"
#property indicator_separate_window
#property indicator_buffers 5
#property indicator_plots   1

#property indicator_label1  "O;H;L;C"
#property indicator_type1   DRAW_COLOR_CANDLES
#property indicator_color1  clrLimeGreen, clrTomato

//--- girdiler
input string InpSymbol       = "XAGUSD";      // Ikincil sembol (brokerdaki tam ad)
input int    InpMaxBars      = 2000;          // Hesaplanacak mum sayisi
input int    InpLeft         = 3;             // Pivot: soldaki mum sayisi
input int    InpRight        = 3;             // Pivot: sagdaki mum sayisi (onay)
input int    InpTolerance    = 2;             // Gumus tepe/dip arama toleransi (+/- mum)
input int    InpMaxDistance  = 60;            // Iki pivot arasi en fazla mum
input color  InpBearColor    = clrRed;        // Ayi SMT rengi
input color  InpBullColor    = clrDodgerBlue; // Boga SMT rengi
input int    InpLineWidth    = 2;             // Cizgi kalinligi
input bool   InpAlert        = true;          // Ekran uyarisi
input bool   InpPush         = false;         // Telefona bildirim

//--- bufferlar
double BufO[], BufH[], BufL[], BufC[], BufColor[];

//--- genel degiskenler
string   g_shortName;
string   g_prefix;
datetime g_lastBar   = 0;
datetime g_lastBull  = 0;
datetime g_lastBear  = 0;
int      g_tolerance = 0;

//+------------------------------------------------------------------+
int OnInit()
  {
   if(InpLeft < 1 || InpRight < 1 || InpMaxBars < 100 || InpTolerance < 0)
     {
      Print("XAG_SMT: gecersiz girdi degeri.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   if(!SymbolSelect(InpSymbol, true))
     {
      Print("XAG_SMT: sembol bulunamadi: ", InpSymbol,
            " (Piyasa Gozlemi'ndeki tam adi girin)");
      return(INIT_FAILED);
     }

   // Tolerans onay mumlarini asamaz
   g_tolerance = MathMin(InpTolerance, InpRight);

   SetIndexBuffer(0, BufO,     INDICATOR_DATA);
   SetIndexBuffer(1, BufH,     INDICATOR_DATA);
   SetIndexBuffer(2, BufL,     INDICATOR_DATA);
   SetIndexBuffer(3, BufC,     INDICATOR_DATA);
   SetIndexBuffer(4, BufColor, INDICATOR_COLOR_INDEX);
   PlotIndexSetDouble(0, PLOT_EMPTY_VALUE, EMPTY_VALUE);

   g_shortName = StringFormat("SMT %s (%d,%d,%d)", InpSymbol,
                              InpLeft, InpRight, g_tolerance);
   g_prefix    = "XAGSMT_" + InpSymbol + "_";
   IndicatorSetString(INDICATOR_SHORTNAME, g_shortName);
   IndicatorSetInteger(INDICATOR_DIGITS,
                       (int)SymbolInfoInteger(InpSymbol, SYMBOL_DIGITS));

   g_lastBar = 0;
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   ObjectsDeleteAll(0, g_prefix);
  }

//+------------------------------------------------------------------+
//| Ikincil sembolu grafik zamanlarina hizalayarak buffera yaz       |
//+------------------------------------------------------------------+
bool FillSecondary(const datetime &time[], const int from, const int total)
  {
   MqlRates r[];
   ArraySetAsSeries(r, false);
   int n = CopyRates(InpSymbol, _Period, time[from], time[total - 1], r);
   if(n <= 0)
      return(false);

   int j = 0;
   for(int i = from; i < total; i++)
     {
      while(j < n && r[j].time < time[i])
         j++;

      if(j < n && r[j].time == time[i])
        {
         BufO[i]     = r[j].open;
         BufH[i]     = r[j].high;
         BufL[i]     = r[j].low;
         BufC[i]     = r[j].close;
         BufColor[i] = (r[j].close >= r[j].open) ? 0 : 1;
        }
      else
        {
         BufO[i] = BufH[i] = BufL[i] = BufC[i] = EMPTY_VALUE;
         BufColor[i] = 0;
        }
     }
   return(true);
  }

//+------------------------------------------------------------------+
bool IsPivotHigh(const double &high[], const int p)
  {
   for(int k = 1; k <= InpLeft; k++)
      if(high[p - k] >= high[p])
         return(false);
   for(int k = 1; k <= InpRight; k++)
      if(high[p + k] > high[p])
         return(false);
   return(true);
  }

//+------------------------------------------------------------------+
bool IsPivotLow(const double &low[], const int p)
  {
   for(int k = 1; k <= InpLeft; k++)
      if(low[p - k] <= low[p])
         return(false);
   for(int k = 1; k <= InpRight; k++)
      if(low[p + k] < low[p])
         return(false);
   return(true);
  }

//+------------------------------------------------------------------+
//| Pivot cevresinde ikincil sembolun uc degerini bul                |
//+------------------------------------------------------------------+
int SecondaryExtreme(const int p, const bool isHigh, const int lastClosed)
  {
   int best = -1;
   int a = MathMax(0, p - g_tolerance);
   int b = MathMin(lastClosed, p + g_tolerance);

   for(int i = a; i <= b; i++)
     {
      if(BufH[i] == EMPTY_VALUE)
         continue;
      if(best < 0 ||
         (isHigh  && BufH[i] > BufH[best]) ||
         (!isHigh && BufL[i] < BufL[best]))
         best = i;
     }
   return(best);
  }

//+------------------------------------------------------------------+
void DrawLine(const string name, const int window,
              const datetime t1, const double p1,
              const datetime t2, const double p2, const color clr)
  {
   if(!ObjectCreate(0, name, OBJ_TREND, window, t1, p1, t2, p2))
      return;
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, InpLineWidth);
   ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
  }

//+------------------------------------------------------------------+
void DrawLabel(const string name, const datetime t, const double price,
               const string text, const color clr, const bool above)
  {
   if(!ObjectCreate(0, name, OBJ_TEXT, 0, t, price))
      return;
   ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, 8);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR, above ? ANCHOR_LOWER : ANCHOR_UPPER);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
  }

//+------------------------------------------------------------------+
void Notify(const string side, const datetime t)
  {
   string msg = StringFormat("%s / %s %s: %s SMT (%s)",
                             _Symbol, InpSymbol,
                             StringSubstr(EnumToString((ENUM_TIMEFRAMES)_Period), 7),
                             side, TimeToString(t));
   if(InpAlert)
      Alert(msg);
   if(InpPush)
      SendNotification(msg);
  }

//+------------------------------------------------------------------+
//| isHigh=true: tepelerde ayi SMT, false: diplerde boga SMT         |
//+------------------------------------------------------------------+
void ScanSMT(const bool isHigh, const datetime &time[],
             const double &high[], const double &low[],
             const int from, const int total, const int window)
  {
   int lastClosed = total - 2;
   int prevP = -1;   // onceki altin pivotu
   int prevS = -1;   // onceki gumus uc noktasi

   for(int p = from + InpLeft; p + InpRight <= lastClosed; p++)
     {
      bool pivot = isHigh ? IsPivotHigh(high, p) : IsPivotLow(low, p);
      if(!pivot)
         continue;

      int s = SecondaryExtreme(p, isHigh, lastClosed);
      if(s < 0)
        {
         prevP = -1;
         continue;
        }

      if(prevP >= 0 && p - prevP <= InpMaxDistance)
        {
         double g1 = isHigh ? high[prevP] : low[prevP];
         double g2 = isHigh ? high[p]     : low[p];
         double s1 = isHigh ? BufH[prevS] : BufL[prevS];
         double s2 = isHigh ? BufH[s]     : BufL[s];

         // Biri yeni tepe/dip yaparken digeri yapamiyorsa SMT
         bool goldBreak   = isHigh ? (g2 > g1) : (g2 < g1);
         bool silverBreak = isHigh ? (s2 > s1) : (s2 < s1);

         if(goldBreak != silverBreak)
           {
            color  clr  = isHigh ? InpBearColor : InpBullColor;
            string side = isHigh ? "AYI" : "BOGA";
            string id   = g_prefix + side + "_" + IntegerToString((long)time[p]);

            DrawLine(id + "_G", 0, time[prevP], g1, time[p], g2, clr);
            if(window > 0)
               DrawLine(id + "_S", window, time[prevS], s1, time[s], s2, clr);

            // Etikette yeni tepe/dip yapan sembol yazar
            string who = goldBreak ? _Symbol : InpSymbol;
            DrawLabel(id + "_T", time[p], g2, "SMT (" + who + ")", clr, isHigh);

            // Sadece yeni onaylanan sinyalde uyar
            if(p + InpRight == lastClosed)
              {
               if(isHigh && g_lastBear != time[p])
                 {
                  g_lastBear = time[p];
                  Notify(side, time[p]);
                 }
               if(!isHigh && g_lastBull != time[p])
                 {
                  g_lastBull = time[p];
                  Notify(side, time[p]);
                 }
              }
           }
        }

      prevP = p;
      prevS = s;
     }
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
   if(rates_total < InpLeft + InpRight + 10)
      return(0);

   ArraySetAsSeries(time, false);
   ArraySetAsSeries(high, false);
   ArraySetAsSeries(low,  false);

   if(prev_calculated == 0)
     {
      ArrayInitialize(BufO, EMPTY_VALUE);
      ArrayInitialize(BufH, EMPTY_VALUE);
      ArrayInitialize(BufL, EMPTY_VALUE);
      ArrayInitialize(BufC, EMPTY_VALUE);
      ArrayInitialize(BufColor, 0);
      g_lastBar = 0;
     }

   int  from   = MathMax(0, rates_total - InpMaxBars);
   bool newBar = (time[rates_total - 1] != g_lastBar);

   // Yeni mumda tamamini, tick'lerde sadece son mumlari guncelle
   int fillFrom = newBar ? from : MathMax(from, rates_total - 10);
   if(!FillSecondary(time, fillFrom, rates_total))
     {
      Comment("XAG_SMT: ", InpSymbol, " verisi yukleniyor...");
      return(0);   // sonraki tick'te tekrar dene
     }
   Comment("");

   if(newBar)
     {
      ObjectsDeleteAll(0, g_prefix);
      int window = ChartWindowFind(0, g_shortName);
      ScanSMT(true,  time, high, low, from, rates_total, window);
      ScanSMT(false, time, high, low, from, rates_total, window);
      g_lastBar = time[rates_total - 1];
      ChartRedraw();
     }

   return(rates_total);
  }
//+------------------------------------------------------------------+
