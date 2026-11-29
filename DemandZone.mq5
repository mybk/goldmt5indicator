//+------------------------------------------------------------------+
//|                                                   DemandZone.mq5 |
//|  Talep bölgesi indikatörü  v4                                    |
//|                                                                  |
//|  Mum isimlendirmesi (kapanmış mumlar, soldan sağa):              |
//|    mum 0 = (i-2), mum 1 = (i-1), mum 2 = (i)                     |
//|                                                                  |
//|  Şartlar:                                                        |
//|   1) Close[mum2] > High[mum1]   (iğne dahil)                     |
//|   2) Low[mum1]   < Low[mum0]                                     |
//|                                                                  |
//|  Bölge:  Üst = Close[mum2]    Alt = Low[mum1]                    |
//|  Başlangıç: mum 1                                                |
//|  Bitiş: bölgeden kopuştan sonraki ilk temas                      |
//|                                                                  |
//|  Yazılar (bölgenin sağ alt köşesi):                              |
//|   LSx : mum 0 low ile mum 1 low arasında kalan low sayısı        |
//|         (mum 0'dan geriye, mum 1 low'undan aşağı mum görülene    |
//|         kadar)                                                   |
//|   ULy : geriye bakıldığında mum 1 low'undan aşağıdaki muma       |
//|         kaçıncı mumda ulaşıldı (mum 1'e uzaklık, yoksa 0)        |
//|   BGz : bölge genişliği = (üst - alt) / ATR(InpAtrPeriod),        |
//|         ATR sinyal mumunda (mum 2) biten değerdir                |
//|   tp/sl : giriş = bölge üstü, stop = bölge altı, 1R = üst - alt  |
//|         Hedef 1R/2R/3R... Stop önce (veya aynı mumda) gelirse    |
//|         sl, hedef gelirse tp, sonuçlanmadıysa ?                  |
//|                                                                  |
//|  Sol üst tablo: bölgelerin seviye bazlı toplam sonuçları         |
//|   TP, SL, Net R = TP*seviye - SL, Ort R = Net R / işlem,         |
//|   Win% = TP / işlem, PF = TP*seviye / SL                         |
//|   (sonuçlanmamış '?' işlemler tabloya dahil edilmez)             |
//|   BE (InpUseBE açıkken, 2R ve üstü seviyeler): fiyat 1R'ye       |
//|   ulaşınca stop girişe çekilir; girişe dönerse be (0R), hedefe   |
//|   giderse tp. Ort R ve Win% işlem sayısına BE'leri de katar.     |
//|                                                                  |
//|  Filtre paneli (tablonun altı): LS ve UL için Min / Max.         |
//|   Boş alan = filtre yok. Değer girilince / +/- ile değişince     |
//|   butonlar yeşile döner, tablo ve bölgeler güncellenir.          |
//|   Soldaki LS / UL butonuna tıklamak o satırı temizler.           |
//+------------------------------------------------------------------+
#property copyright "DemandZone"
#property version   "4.00"
#property indicator_chart_window
#property indicator_plots 0

input int    InpMaxBars     = 1000;               // Geriye taranacak maksimum mum (bölge arama)
input int    InpLookback    = 1000;               // LS/UL sayımı için geriye bakış (mum)
input color  InpZoneColor   = clrLightCyan;       // Bölge rengi
input bool   InpFill        = true;               // Bölgeyi doldur
input int    InpExtendBars  = 10;                 // Aktif bölge için sağa uzatma (mum)
input bool   InpShowTouched = true;               // Teması olmuş bölgeleri de göster
input bool   InpShowLabels  = true;               // Yazıları göster
input bool   InpShowResults = true;               // tp/sl sonuçlarını yazıya ekle
input color  InpTextColor   = C'130,130,130';     // Yazı rengi
input int    InpFontSize    = 8;                  // Yazı boyutu
input int    InpLevels      = 3;                  // R seviye sayısı (1-10)
input bool   InpShowTable   = true;               // Sol üst özet tablosunu göster
input int    InpTableX      = 5;                  // Tablo X konumu (piksel)
input int    InpTableY      = 20;                 // Tablo Y konumu (piksel)
input color  InpTableBg     = clrWhite;           // Tablo arka plan rengi
input bool   InpFilterHides = true;               // Filtreye uymayan bölgeleri grafikten de gizle
input bool   InpUseBE       = true;               // tp1'e gelince stopu girişe çek (2R ve üstü seviyeler için BE)
input int    InpAtrPeriod   = 14;                 // ATR periyodu (bölge genişliği ATR cinsinden)

#define MAX_LEVELS 10

string g_prefix = "DZ_";
int    g_tp[MAX_LEVELS + 1];
int    g_sl[MAX_LEVELS + 1];
int    g_be[MAX_LEVELS + 1];

// Filtreler: 0 = LS min, 1 = LS max, 2 = UL min, 3 = UL max,
//            4 = ATR(bölge genişliği) min, 5 = ATR max
#define NFILT  6
#define NPARAM 3
double g_fv[NFILT];
bool   g_fon[NFILT];

color  C_DARK  = C'30,30,30';
color  C_GREEN = C'0,140,0';
color  C_RED   = C'200,0,0';
color  C_BTN   = C'221,221,221';
color  C_BTN_ON= C'110,190,110';
color  C_BE    = C'160,110,0';

//+------------------------------------------------------------------+
int OnInit()
  {
   IndicatorSetString(INDICATOR_SHORTNAME, "DemandZone");
   ArrayInitialize(g_fv, 0);
   ArrayInitialize(g_fon, false);
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   ObjectsDeleteAll(0, g_prefix);
  }
//+------------------------------------------------------------------+
//| Filtre kontrolü                                                  |
//+------------------------------------------------------------------+
bool PassFilter(const int ls, const int ul, const double wAtr)
  {
   if(g_fon[0] && ls   < g_fv[0]) return(false);
   if(g_fon[1] && ls   > g_fv[1]) return(false);
   if(g_fon[2] && ul   < g_fv[2]) return(false);
   if(g_fon[3] && ul   > g_fv[3]) return(false);
   if(g_fon[4] && wAtr < g_fv[4] - 1e-9) return(false);
   if(g_fon[5] && wAtr > g_fv[5] + 1e-9) return(false);
   return(true);
  }
//+------------------------------------------------------------------+
//| ATR: idx mumunda biten, 'period' mumluk TR ortalaması (MT5 ATR)  |
//| Sadece idx ve öncesi kullanılır, gelecek verisi yok.             |
//+------------------------------------------------------------------+
double CalcATR(const double &high[], const double &low[], const double &close[],
               const int idx, const int period)
  {
   if(period < 1 || idx < period)
      return(0.0);
   double sum = 0.0;
   for(int k = idx - period + 1; k <= idx; k++)
     {
      double tr = high[k] - low[k];
      tr = MathMax(tr, MathAbs(high[k] - close[k - 1]));
      tr = MathMax(tr, MathAbs(low[k]  - close[k - 1]));
      sum += tr;
     }
   return(sum / period);
  }
//+------------------------------------------------------------------+
//| Filtre adımı ve metin biçimi                                     |
//+------------------------------------------------------------------+
double FilterStep(const int f)
  {
   return(f >= 4 ? 0.1 : 1.0);
  }
//+------------------------------------------------------------------+
string FilterText(const int f)
  {
   if(f < 4)
      return(IntegerToString((int)MathRound(g_fv[f])));
   string s = DoubleToString(g_fv[f], 2);
   while(StringLen(s) > 0 && StringGetCharacter(s, StringLen(s) - 1) == '0')
      s = StringSubstr(s, 0, StringLen(s) - 1);
   if(StringLen(s) > 0 && StringGetCharacter(s, StringLen(s) - 1) == '.')
      s = StringSubstr(s, 0, StringLen(s) - 1);
   return(s);
  }
//+------------------------------------------------------------------+
//| Tablo hücresi (OBJ_LABEL)                                        |
//+------------------------------------------------------------------+
void SetCell(const string name, const int x, const int y, const string text, const color clr, const bool bold = false)
  {
   if(ObjectFind(0, name) < 0)
     {
      ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER,     CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_ANCHOR,     ANCHOR_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE,   9);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
      ObjectSetInteger(0, name, OBJPROP_BACK,       false);
     }
   ObjectSetString(0, name, OBJPROP_FONT, bold ? "Consolas Bold" : "Consolas");
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_COLOR,     clr);
   ObjectSetString(0, name, OBJPROP_TEXT,       text);
  }
//+------------------------------------------------------------------+
color SignColor(const double v)
  {
   if(v > 0) return(C_GREEN);
   if(v < 0) return(C_RED);
   return(C_DARK);
  }
//+------------------------------------------------------------------+
//| Buton (OBJ_BUTTON)                                               |
//+------------------------------------------------------------------+
void MakeButton(const string name, const int x, const int y, const int w, const int h, const string text)
  {
   if(ObjectFind(0, name) < 0)
     {
      ObjectCreate(0, name, OBJ_BUTTON, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER,       CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE,     9);
      ObjectSetString(0, name, OBJPROP_FONT,          "Consolas");
      ObjectSetInteger(0, name, OBJPROP_COLOR,        C_DARK);
      ObjectSetInteger(0, name, OBJPROP_BGCOLOR,      C_BTN);
      ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, C'170,170,170');
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE,   false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,       true);
      ObjectSetInteger(0, name, OBJPROP_BACK,         false);
      ObjectSetInteger(0, name, OBJPROP_ZORDER,       1);
      ObjectSetString(0, name, OBJPROP_TEXT,          text);
     }
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE,     w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE,     h);
  }
//+------------------------------------------------------------------+
//| Değer giriş alanı (OBJ_EDIT)                                     |
//+------------------------------------------------------------------+
void MakeEdit(const string name, const int x, const int y, const int w, const int h)
  {
   if(ObjectFind(0, name) < 0)
     {
      ObjectCreate(0, name, OBJ_EDIT, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER,       CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE,     9);
      ObjectSetString(0, name, OBJPROP_FONT,          "Consolas");
      ObjectSetInteger(0, name, OBJPROP_COLOR,        C_DARK);
      ObjectSetInteger(0, name, OBJPROP_BGCOLOR,      clrWhite);
      ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, C'170,170,170');
      ObjectSetInteger(0, name, OBJPROP_ALIGN,        ALIGN_CENTER);
      ObjectSetInteger(0, name, OBJPROP_READONLY,     false);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE,   false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN,       true);
      ObjectSetInteger(0, name, OBJPROP_BACK,         false);
      ObjectSetInteger(0, name, OBJPROP_ZORDER,       1);
      ObjectSetString(0, name, OBJPROP_TEXT,          "");
     }
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE,     w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE,     h);
  }
//+------------------------------------------------------------------+
//| Filtre buton renkleri: değer varsa yeşil                         |
//+------------------------------------------------------------------+
void UpdateFilterColors()
  {
   for(int f = 0; f < NFILT; f++)
     {
      string b = g_prefix + "F" + IntegerToString(f);
      color  c = g_fon[f] ? C_BTN_ON : C_BTN;
      if(ObjectFind(0, b + "_M") >= 0) ObjectSetInteger(0, b + "_M", OBJPROP_BGCOLOR, c);
      if(ObjectFind(0, b + "_P") >= 0) ObjectSetInteger(0, b + "_P", OBJPROP_BGCOLOR, c);
     }
   for(int p = 0; p < NPARAM; p++)
     {
      string l = g_prefix + "FL" + IntegerToString(p);
      color  c = (g_fon[2 * p] || g_fon[2 * p + 1]) ? C_BTN_ON : C_BTN;
      if(ObjectFind(0, l) >= 0) ObjectSetInteger(0, l, OBJPROP_BGCOLOR, c);
     }
  }
//+------------------------------------------------------------------+
//| Edit metnini filtre değerine göre yaz                            |
//+------------------------------------------------------------------+
void SyncEdit(const int f)
  {
   string e = g_prefix + "F" + IntegerToString(f) + "_E";
   if(ObjectFind(0, e) >= 0)
      ObjectSetString(0, e, OBJPROP_TEXT, g_fon[f] ? FilterText(f) : "");
  }
//+------------------------------------------------------------------+
//| Edit metnini oku, filtreyi güncelle                              |
//+------------------------------------------------------------------+
void ParseEdit(const int f)
  {
   string e = g_prefix + "F" + IntegerToString(f) + "_E";
   string s = ObjectGetString(0, e, OBJPROP_TEXT);
   StringTrimLeft(s);
   StringTrimRight(s);
   StringReplace(s, ",", ".");
   bool ok   = (StringLen(s) > 0 && s != ".");
   int  dots = 0;
   for(int k = 0; k < StringLen(s) && ok; k++)
     {
      ushort ch = StringGetCharacter(s, k);
      if(ch == '.')
        {
         dots++;
         if(f < 4 || dots > 1)    // LS/UL tam sayı, ATR ondalıklı olabilir
            ok = false;
        }
      else if(ch < '0' || ch > '9')
         ok = false;
     }
   if(ok)
     {
      g_fon[f] = true;
      g_fv[f]  = StringToDouble(s);
     }
   else
      g_fon[f] = false;
   SyncEdit(f);
  }
//+------------------------------------------------------------------+
//| Sol üst özet tablosu + filtre paneli                             |
//+------------------------------------------------------------------+
void DrawTable(const int levels)
  {
   string bg = g_prefix + "TBL_BG";
   int    rowH   = 18;
   int    width  = 470;
   int    tblH   = 10 + rowH * (levels + 1);
   int    fltH   = 16 + 26 * NPARAM + 6;     // filtre paneli yüksekliği
   int    height = tblH + 6 + fltH;

   if(ObjectFind(0, bg) < 0)
     {
      ObjectCreate(0, bg, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, bg, OBJPROP_CORNER,      CORNER_LEFT_UPPER);
      ObjectSetInteger(0, bg, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(0, bg, OBJPROP_COLOR,       C'190,190,190');
      ObjectSetInteger(0, bg, OBJPROP_SELECTABLE,  false);
      ObjectSetInteger(0, bg, OBJPROP_HIDDEN,      true);
      ObjectSetInteger(0, bg, OBJPROP_BACK,        false);
     }
   ObjectSetInteger(0, bg, OBJPROP_BGCOLOR,   InpTableBg);
   ObjectSetInteger(0, bg, OBJPROP_XDISTANCE, InpTableX);
   ObjectSetInteger(0, bg, OBJPROP_YDISTANCE, InpTableY);
   ObjectSetInteger(0, bg, OBJPROP_XSIZE,     width);
   ObjectSetInteger(0, bg, OBJPROP_YSIZE,     height);

   int cx[8] = {8, 68, 122, 176, 230, 300, 362, 424};
   int y = InpTableY + 5;

   string head[8] = {"Seviye", "TP", "SL", "BE", "Net R", "Ort R", "Win%", "PF"};
   color  hcol[8] = {C_DARK, C_GREEN, C_RED, C_BE, C_DARK, C_DARK, C_DARK, C_DARK};
   for(int c = 0; c < 8; c++)
      SetCell(g_prefix + "TBL_H" + IntegerToString(c), InpTableX + cx[c], y, head[c], hcol[c], true);

   for(int n = 1; n <= levels; n++)
     {
      y += rowH;
      int    tp     = g_tp[n];
      int    sl     = g_sl[n];
      int    be     = g_be[n];
      int    trades = tp + sl + be;
      double net    = (double)tp * n - sl;
      double avg    = (trades > 0) ? net / trades : 0.0;
      double win    = (trades > 0) ? 100.0 * tp / trades : 0.0;
      double pf     = (sl > 0) ? (double)tp * n / sl : 0.0;

      string sPf = (sl > 0) ? DoubleToString(pf, 2) : (tp > 0 ? "inf" : "-");
      color  cPf = (sl > 0) ? (pf > 1.0 ? C_GREEN : (pf < 1.0 ? C_RED : C_DARK))
                            : (tp > 0 ? C_GREEN : C_DARK);

      string r = g_prefix + "TBL_R" + IntegerToString(n) + "_";
      SetCell(r + "0", InpTableX + cx[0], y, IntegerToString(n),             C_DARK);
      SetCell(r + "1", InpTableX + cx[1], y, IntegerToString(tp),            C_GREEN);
      SetCell(r + "2", InpTableX + cx[2], y, IntegerToString(sl),            C_RED);
      SetCell(r + "3", InpTableX + cx[3], y, IntegerToString(be),            C_BE);
      SetCell(r + "4", InpTableX + cx[4], y, DoubleToString(net, 0),         SignColor(net));
      SetCell(r + "5", InpTableX + cx[5], y, DoubleToString(avg, 2),         SignColor(avg));
      SetCell(r + "6", InpTableX + cx[6], y, DoubleToString(win, 1) + "%",   C_DARK);
      SetCell(r + "7", InpTableX + cx[7], y, sPf,                            cPf);
     }

   //--- Filtre paneli
   int fy = InpTableY + tblH + 6;
   SetCell(g_prefix + "FH_MIN", InpTableX + 126, fy, "Min", C_DARK, true);
   SetCell(g_prefix + "FH_MAX", InpTableX + 238, fy, "Max", C_DARK, true);

   string pname[NPARAM] = {"LS", "UL", "ATR"};
   for(int p = 0; p < NPARAM; p++)
     {
      int ry = fy + 16 + 26 * p;
      MakeButton(g_prefix + "FL" + IntegerToString(p), InpTableX + 8, ry, 70, 22, pname[p]);

      int fmin = 2 * p;       // min filtre indeksi
      int fmax = 2 * p + 1;   // max filtre indeksi
      string bm = g_prefix + "F" + IntegerToString(fmin);
      string bx = g_prefix + "F" + IntegerToString(fmax);

      MakeButton(bm + "_M", InpTableX + 84,  ry, 20, 22, "-");
      MakeEdit  (bm + "_E", InpTableX + 106, ry, 60, 22);
      MakeButton(bm + "_P", InpTableX + 168, ry, 20, 22, "+");

      MakeButton(bx + "_M", InpTableX + 196, ry, 20, 22, "-");
      MakeEdit  (bx + "_E", InpTableX + 218, ry, 60, 22);
      MakeButton(bx + "_P", InpTableX + 280, ry, 20, 22, "+");
     }
   UpdateFilterColors();
  }
//+------------------------------------------------------------------+
//| Ana işlem: bölgeleri bul, çiz, say                               |
//+------------------------------------------------------------------+
void Process(const int rates_total,
             const datetime &time[],
             const double &high[],
             const double &low[],
             const double &close[])
  {
   if(rates_total < 5)
      return;

   int levels = MathMax(1, MathMin(MAX_LEVELS, InpLevels));

   // Tablo sayaçlarını sıfırla (her hesaplamada baştan sayılır)
   ArrayInitialize(g_tp, 0);
   ArrayInitialize(g_sl, 0);
   ArrayInitialize(g_be, 0);

   // i = mum 2 (sinyal mumu). Sadece kapanmış mumlar: i <= rates_total-2
   int last_i  = rates_total - 2;
   int first_i = MathMax(2, rates_total - InpMaxBars);

   for(int i = first_i; i <= last_i; i++)
     {
      int c1 = i - 1;
      int c0 = i - 2;

      // Şart 1: mum2 kapanışı, mum1'in en yükseğinden (iğne dahil) yukarıda
      if(!(close[i] > high[c1]))
         continue;
      // Şart 2: mum1 low < mum0 low
      if(!(low[c1] < low[c0]))
         continue;

      double top    = close[i];   // üst sınır: mum 2 kapanışı
      double bottom = low[c1];    // alt sınır: mum 1 low

      string name  = g_prefix + TimeToString(time[c1], TIME_DATE|TIME_MINUTES);
      string tname = name + "_txt";

      //--- LS: mum0 low ile mum1 low arasında kalan low sayısı
      //--- UL: geriye doğru, mum 1'in low'undan daha aşağıdaki muma kaçıncı mumda ulaşıldı
      //        (mum 1'e olan uzaklık; mum 0 = 1, mum -1 = 2 ...; ulaşılamazsa 0)
      int ls = 0;
      int ul = 0;
      int stop_k = MathMax(0, c0 - InpLookback);
      for(int k = c0 - 1; k >= stop_k; k--)
        {
         if(low[k] < low[c1])
           {
            ul = c1 - k;          // mum 1'in low'undan daha aşağıdaki muma ulaşıldı
            break;
           }
         if(low[k] <= low[c0])
            ls++;                 // low[c1] <= low[k] <= low[c0]
        }

      //--- Bölge genişliği (ATR cinsinden): (üst - alt) / ATR, ATR sinyal mumunda (mum 2) biter
      double atr  = CalcATR(high, low, close, i, InpAtrPeriod);
      double wAtr = (atr > 0.0) ? (top - bottom) / atr : 0.0;

      //--- Filtre
      bool pass = PassFilter(ls, ul, wAtr);
      if(!pass && InpFilterHides)
        {
         if(ObjectFind(0, name)  >= 0) ObjectDelete(0, name);
         if(ObjectFind(0, tname) >= 0) ObjectDelete(0, tname);
         continue;
        }

      //--- İşlem sonucu: giriş = üst sınır, stop = alt sınır, 1R = üst - alt
      //    stop önce veya aynı mumda gelirse sl; filtreye uyan bölgeler tabloya sayılır
      //    BE açıkken (n >= 2): fiyat 1R'ye ulaşınca stop girişe (bölge üstü) çekilir.
      //    Sonrasında girişe dönüş = be, hedefe ulaşma = tp. Aynı mumda ikisi de
      //    olduysa kötü senaryo sayılır (be / sl önce).
      string res  = "";
      double risk = top - bottom;
      double tp1p = top + risk;
      for(int n = 1; n <= levels; n++)
        {
         double tp    = top + n * risk;
         bool   beOn  = (InpUseBE && n >= 2);
         bool   moved = false;                   // stop girişe çekildi mi
         string r     = "?" + IntegerToString(n);   // henüz sonuçlanmadı
         for(int j = i + 1; j < rates_total; j++)
           {
            if(!moved)
              {
               if(low[j] <= bottom)              // stop (aynı mumda tp de olsa sl)
                 { r = "sl" + IntegerToString(n); if(pass) g_sl[n]++; break; }
               if(high[j] >= tp)
                 { r = "tp" + IntegerToString(n); if(pass) g_tp[n]++; break; }
               if(beOn && high[j] >= tp1p)
                 moved = true;                   // 1R görüldü, stop girişe
              }
            else
              {
               if(low[j] <= top)                 // girişe dönüş: break-even
                 { r = "be" + IntegerToString(n); if(pass) g_be[n]++; break; }
               if(high[j] >= tp)
                 { r = "tp" + IntegerToString(n); if(pass) g_tp[n]++; break; }
              }
           }
         res += " | " + r;
        }

      //--- Bölge bitişi: kopuş + ilk temas
      bool     departed = false;
      bool     touched  = false;
      datetime end_time = 0;

      for(int j = i + 1; j < rates_total; j++)
        {
         if(!departed)
           {
            if(close[j] > top)
               departed = true;   // bölgeden kopuş
            continue;
           }
         if(low[j] <= top)        // kopuştan sonra ilk temas
           {
            touched  = true;
            end_time = time[j];
            break;
           }
        }

      if(touched && !InpShowTouched)
        {
         if(ObjectFind(0, name)  >= 0) ObjectDelete(0, name);
         if(ObjectFind(0, tname) >= 0) ObjectDelete(0, tname);
         continue;
        }

      if(!touched)
         end_time = time[rates_total - 1] + (datetime)(PeriodSeconds() * InpExtendBars);

      //--- Dikdörtgen
      if(ObjectFind(0, name) < 0)
        {
         ObjectCreate(0, name, OBJ_RECTANGLE, 0, time[c1], top, end_time, bottom);
         ObjectSetInteger(0, name, OBJPROP_COLOR,      InpZoneColor);
         ObjectSetInteger(0, name, OBJPROP_FILL,       InpFill);
         ObjectSetInteger(0, name, OBJPROP_BACK,       true);
         ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
         ObjectSetInteger(0, name, OBJPROP_HIDDEN,     true);
        }
      else
        {
         ObjectSetInteger(0, name, OBJPROP_TIME, 1, end_time);
        }

      //--- Yazı
      if(InpShowLabels)
        {
         string txt = "LS" + IntegerToString(ls) + " | UL" + IntegerToString(ul)
                      + " | BG" + DoubleToString(wAtr, 2);
         if(InpShowResults)
            txt += res;
         if(ObjectFind(0, tname) < 0)
           {
            ObjectCreate(0, tname, OBJ_TEXT, 0, end_time, bottom);
            ObjectSetInteger(0, tname, OBJPROP_COLOR,      InpTextColor);
            ObjectSetInteger(0, tname, OBJPROP_FONTSIZE,   InpFontSize);
            ObjectSetInteger(0, tname, OBJPROP_ANCHOR,     ANCHOR_RIGHT_LOWER);
            ObjectSetInteger(0, tname, OBJPROP_SELECTABLE, false);
            ObjectSetInteger(0, tname, OBJPROP_HIDDEN,     true);
           }
         // Sağ alt köşe: bölgenin bitiş zamanı + alt sınır
         ObjectSetInteger(0, tname, OBJPROP_TIME, 0, end_time);
         ObjectSetDouble(0, tname, OBJPROP_PRICE, 0, bottom);
         ObjectSetString(0, tname, OBJPROP_TEXT, txt);
        }
      else if(ObjectFind(0, tname) >= 0)
         ObjectDelete(0, tname);
     }

   if(InpShowTable)
      DrawTable(levels);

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
   if(rates_total < 5)
      return(0);

   Process(rates_total, time, high, low, close);
   return(rates_total);
  }
//+------------------------------------------------------------------+
//| Filtre değişince tick beklemeden grafik verisiyle yeniden hesapla|
//+------------------------------------------------------------------+
void RecomputeNow()
  {
   int n = MathMin(Bars(_Symbol, _Period), InpMaxBars + InpLookback + 10);
   if(n < 5)
      return;

   datetime t[];
   double   h[], l[], c[];
   if(CopyTime (_Symbol, _Period, 0, n, t) != n) return;
   if(CopyHigh (_Symbol, _Period, 0, n, h) != n) return;
   if(CopyLow  (_Symbol, _Period, 0, n, l) != n) return;
   if(CopyClose(_Symbol, _Period, 0, n, c) != n) return;

   Process(n, t, h, l, c);
  }
//+------------------------------------------------------------------+
void OnChartEvent(const int id,
                  const long &lparam,
                  const double &dparam,
                  const string &sparam)
  {
   if(id != CHARTEVENT_OBJECT_ENDEDIT && id != CHARTEVENT_OBJECT_CLICK)
      return;
   if(StringFind(sparam, g_prefix + "F") != 0)
      return;

   bool changed = false;

   for(int f = 0; f < NFILT; f++)
     {
      string b = g_prefix + "F" + IntegerToString(f);

      if(id == CHARTEVENT_OBJECT_ENDEDIT && sparam == b + "_E")
        {
         ParseEdit(f);
         changed = true;
        }
      else if(id == CHARTEVENT_OBJECT_CLICK && sparam == b + "_M")
        {
         double st = FilterStep(f);
         if(g_fon[f])
           {
            if(g_fv[f] - st >= -1e-9) g_fv[f] = NormalizeDouble(g_fv[f] - st, 2);
            else                      g_fon[f] = false;   // 0'dan aşağı: filtreyi kaldır
           }
         SyncEdit(f);
         changed = true;
        }
      else if(id == CHARTEVENT_OBJECT_CLICK && sparam == b + "_P")
        {
         double st = FilterStep(f);
         if(!g_fon[f]) { g_fon[f] = true; g_fv[f] = st; }
         else            g_fv[f] = NormalizeDouble(g_fv[f] + st, 2);
         SyncEdit(f);
         changed = true;
        }
     }

   if(id == CHARTEVENT_OBJECT_CLICK)
     {
      for(int p = 0; p < NPARAM; p++)
        {
         if(sparam == g_prefix + "FL" + IntegerToString(p))
           {
            g_fon[2 * p]     = false;
            g_fon[2 * p + 1] = false;
            SyncEdit(2 * p);
            SyncEdit(2 * p + 1);
            changed = true;
           }
        }
      // basılı kalmasın
      if(ObjectFind(0, sparam) >= 0 && ObjectGetInteger(0, sparam, OBJPROP_TYPE) == OBJ_BUTTON)
         ObjectSetInteger(0, sparam, OBJPROP_STATE, false);
     }

   if(changed)
     {
      UpdateFilterColors();
      RecomputeNow();
      ChartRedraw();
     }
  }
//+------------------------------------------------------------------+
