//+------------------------------------------------------------------+
//|                                              IzgaraIndikator.mq5 |
//|              Yatay ve dikey sikligi ayarlanabilen izgara         |
//+------------------------------------------------------------------+
#property version   "1.00"
#property indicator_chart_window
#property indicator_plots 0

input group "Siklik"
input int             InpYatayPuan     = 500;          // Yatay cizgi araligi (puan)
input int             InpDikeyMum      = 20;           // Dikey cizgi araligi (mum)

input group "Gorunum"
input bool            InpYatayGoster   = true;         // Yatay cizgileri goster
input bool            InpDikeyGoster   = true;         // Dikey cizgileri goster
input color           InpYatayRenk     = clrDimGray;   // Yatay cizgi rengi
input color           InpDikeyRenk     = clrDimGray;   // Dikey cizgi rengi
input ENUM_LINE_STYLE InpStil          = STYLE_DOT;    // Cizgi stili
input int             InpKalinlik      = 1;            // Kalinlik (1'den buyukse cizgi duz olur)

input group "Butonlar"
input bool            InpButonGoster   = true;         // Butonlari goster
input int             InpPuanAdimi     = 50;           // Her tiklamada puan degisimi
input int             InpMumAdimi      = 5;            // Her tiklamada mum degisimi

#define ON_EK     "IZG_"
#define MAX_CIZGI 300

int    g_yatay;
int    g_dikey;
long   g_eskiGrid;
string g_sonDurum = "";

//+------------------------------------------------------------------+
string GvAdi(const string ek)
  {
   return ON_EK + IntegerToString(ChartID()) + "_" + ek;
  }

//+------------------------------------------------------------------+
int OnInit()
  {
   g_yatay = MathMax(1, InpYatayPuan);
   g_dikey = MathMax(1, InpDikeyMum);

   // Zaman dilimi degisince butonla secilen degerler korunur
   if(GlobalVariableCheck(GvAdi("Y")))
      g_yatay = (int)GlobalVariableGet(GvAdi("Y"));
   if(GlobalVariableCheck(GvAdi("D")))
      g_dikey = (int)GlobalVariableGet(GvAdi("D"));

   g_eskiGrid = ChartGetInteger(0, CHART_SHOW_GRID);
   ChartSetInteger(0, CHART_SHOW_GRID, false);

   if(InpButonGoster)
     {
      ButonOlustur("BTN_YA", "Yatay -",  10);
      ButonOlustur("BTN_YC", "Yatay +",  80);
      ButonOlustur("BTN_DA", "Dikey -", 160);
      ButonOlustur("BTN_DC", "Dikey +", 230);
     }

   g_sonDurum = "";
   Ciz();
   return INIT_SUCCEEDED;
  }

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   ObjectsDeleteAll(0, ON_EK);
   ChartSetInteger(0, CHART_SHOW_GRID, g_eskiGrid);

   // Ayarlar degistirilirse veya indikator kaldirilirsa hafizayi sil
   if(reason == REASON_PARAMETERS || reason == REASON_REMOVE || reason == REASON_CHARTCLOSE)
     {
      GlobalVariableDel(GvAdi("Y"));
      GlobalVariableDel(GvAdi("D"));
     }
   Comment("");
   ChartRedraw();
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
   Ciz();
   return rates_total;
  }

//+------------------------------------------------------------------+
void OnChartEvent(const int id,
                  const long &lparam,
                  const double &dparam,
                  const string &sparam)
  {
   if(id == CHARTEVENT_CHART_CHANGE)
     {
      Ciz();
      return;
     }

   if(id != CHARTEVENT_OBJECT_CLICK || StringFind(sparam, ON_EK + "BTN_") != 0)
      return;

   if(sparam == ON_EK + "BTN_YA") g_yatay = MathMax(1, g_yatay - InpPuanAdimi);
   if(sparam == ON_EK + "BTN_YC") g_yatay += InpPuanAdimi;
   if(sparam == ON_EK + "BTN_DA") g_dikey = MathMax(1, g_dikey - InpMumAdimi);
   if(sparam == ON_EK + "BTN_DC") g_dikey += InpMumAdimi;

   GlobalVariableSet(GvAdi("Y"), g_yatay);
   GlobalVariableSet(GvAdi("D"), g_dikey);
   ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
   Ciz();
  }

//+------------------------------------------------------------------+
void ButonOlustur(const string ad, const string yazi, const int x)
  {
   string isim = ON_EK + ad;
   ObjectCreate(0, isim, OBJ_BUTTON, 0, 0, 0);
   ObjectSetInteger(0, isim, OBJPROP_CORNER, CORNER_LEFT_LOWER);
   ObjectSetInteger(0, isim, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, isim, OBJPROP_YDISTANCE, 40);
   ObjectSetInteger(0, isim, OBJPROP_XSIZE, 65);
   ObjectSetInteger(0, isim, OBJPROP_YSIZE, 22);
   ObjectSetInteger(0, isim, OBJPROP_FONTSIZE, 8);
   ObjectSetInteger(0, isim, OBJPROP_COLOR, clrBlack);
   ObjectSetInteger(0, isim, OBJPROP_BGCOLOR, clrSilver);
   ObjectSetInteger(0, isim, OBJPROP_SELECTABLE, false);
   ObjectSetString(0, isim, OBJPROP_TEXT, yazi);
  }

//+------------------------------------------------------------------+
void CizgiOlustur(const string isim, const ENUM_OBJECT tip,
                  const datetime zaman, const double fiyat, const color renk)
  {
   if(!ObjectCreate(0, isim, tip, 0, zaman, fiyat))
      return;
   ObjectSetInteger(0, isim, OBJPROP_COLOR, renk);
   ObjectSetInteger(0, isim, OBJPROP_STYLE, InpStil);
   ObjectSetInteger(0, isim, OBJPROP_WIDTH, InpKalinlik);
   ObjectSetInteger(0, isim, OBJPROP_BACK, true);
   ObjectSetInteger(0, isim, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, isim, OBJPROP_HIDDEN, true);
  }

//+------------------------------------------------------------------+
void Ciz()
  {
   double fiyatMin = ChartGetDouble(0, CHART_PRICE_MIN);
   double fiyatMax = ChartGetDouble(0, CHART_PRICE_MAX);
   int    ilkMum   = (int)ChartGetInteger(0, CHART_FIRST_VISIBLE_BAR);
   int    genislik = (int)ChartGetInteger(0, CHART_WIDTH_IN_BARS);
   datetime sonZaman = iTime(_Symbol, _Period, 0);

   if(fiyatMax <= fiyatMin || sonZaman == 0)
      return;

   // Gorunum degismediyse yeniden cizme
   string durum = StringFormat("%.8f|%.8f|%d|%d|%I64d|%d|%d",
                               fiyatMin, fiyatMax, ilkMum, genislik,
                               (long)sonZaman, g_yatay, g_dikey);
   if(durum == g_sonDurum)
      return;
   g_sonDurum = durum;

   ObjectsDeleteAll(0, ON_EK + "H_");
   ObjectsDeleteAll(0, ON_EK + "V_");

   // --- Yatay cizgiler
   if(InpYatayGoster)
     {
      double adim = g_yatay * _Point;
      // Cok sik secilirse grafik donmasin diye araligi katla
      while((fiyatMax - fiyatMin) / adim > MAX_CIZGI)
         adim *= 2;

      long bas = (long)MathCeil(fiyatMin / adim);
      long son = (long)MathFloor(fiyatMax / adim);
      for(long k = bas; k <= son; k++)
         CizgiOlustur(ON_EK + "H_" + IntegerToString(k), OBJ_HLINE,
                      0, NormalizeDouble(k * adim, _Digits), InpYatayRenk);
     }

   // --- Dikey cizgiler
   if(InpDikeyGoster)
     {
      long aralik = (long)g_dikey * PeriodSeconds();
      while(genislik * (long)PeriodSeconds() / aralik > MAX_CIZGI)
         aralik *= 2;

      int sagMum = ilkMum - genislik + 1;   // negatifse gelecekteki bos alan
      int basla  = (int)MathMax(sagMum, 0);

      datetime zamanlar[];
      int adet = CopyTime(_Symbol, _Period, basla, ilkMum - basla + 2, zamanlar);

      // Mevcut mumlar: yeni zaman blogu baslayan muma cizgi koy
      for(int i = 1; i < adet; i++)
         if((long)zamanlar[i] / aralik != (long)zamanlar[i - 1] / aralik)
            CizgiOlustur(ON_EK + "V_" + IntegerToString((long)zamanlar[i]), OBJ_VLINE,
                         zamanlar[i], 0, InpDikeyRenk);

      // Son mumun sagindaki bos alan
      datetime onceki = sonZaman;
      for(int s = 1; s <= -sagMum; s++)
        {
         datetime t = sonZaman + s * PeriodSeconds();
         if((long)t / aralik != (long)onceki / aralik)
            CizgiOlustur(ON_EK + "V_" + IntegerToString((long)t), OBJ_VLINE,
                         t, 0, InpDikeyRenk);
         onceki = t;
        }
     }

   Comment(StringFormat("Izgara  |  Yatay: %d puan  |  Dikey: %d mum", g_yatay, g_dikey));
   ChartRedraw();
  }
//+------------------------------------------------------------------+
