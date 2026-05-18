//+------------------------------------------------------------------+
//|                                           S&D_Sniper_EA_v5.1.mq5 |
//|                                   MULTI-POSITION SCALING VERSION |
//|                                        ENHANCED DASHBOARD v5.1   |
//|                                   AUTO SCALPER FOR GOLD (M3/M5)  |
//|                                   ADVANCED ENTRY CONFIRMATION    |
//|                                   STALE PLAN DETECTION           |
//|                                                                  |
//| v5.1 BUG FIXES:                                                  |
//|   - FIXED: ZeroMemory wiping captured position IDs               |
//|   - FIXED: g_closeRecorded never reset for next trade            |
//|   - FIXED: InpStopsLevelBuffer applied twice in SL fallback      |
//|   - FIXED: Spread passed in price units to dashboard (now pts)   |
//|   - FIXED: tradeBoxes[] now trimmed to last 100                  |
//|   - FIXED: Close transaction guarded against stale state         |
//|   - FIXED: SendPushAlert now respects InpEnableAlerts/Email      |
//|   - FIXED: LONG branch refactored to mirror SHORT (no nested)    |
//+------------------------------------------------------------------+
#property copyright "S&D Sniper EA"
#property version   "5.10"
#property strict

#include <Trade\Trade.mqh>
CTrade trade;

//+------------------------------------------------------------------+
//| ENUMS                                                            |
//+------------------------------------------------------------------+
enum ENUM_SESSION_MODE
{
   SESSION_DISABLED = 0,
   SESSION_LONDON   = 1,
   SESSION_NY       = 2,
   SESSION_BOTH     = 3
};

//+------------------------------------------------------------------+
//| INPUTS - ALL GROUPS                                              |
//+------------------------------------------------------------------+
input group "=== DISPLAY ==="
input bool   InpShowDashboard      = true;
input bool   InpShowHHHL           = true;
input bool   InpShowBOS            = true;
input bool   InpShowCHoCH          = true;
input bool   InpShowPA             = true;
input bool   InpShowTradeBoxes     = true;
input bool   InpShowOBs            = true;
input bool   InpShowFVG            = true;
input bool   InpShowLiquidity      = true;
input bool   InpShowZones          = true;
input bool   InpShowMS             = true;
input bool   InpShowEMA            = true;
input bool   InpShowSR             = true;
input bool   InpShowFib            = true;
input bool   InpShowPnLCurve       = true;

input group "=== EMA DISPLAY ==="
input bool   InpShowEMAFast        = true;
input bool   InpShowEMASlow        = true;
input bool   InpShowEMATrend       = true;
input bool   InpShowFibLines       = true;

input group "=== RISK MANAGEMENT ==="
input double InpRiskPct            = 1.3;
input double InpMaxRiskPct         = 2.5;
input double InpMaxDailyLossPct    = 3.0;
input int    InpConsLossLimit      = 5;
input int    InpScaleUpAfterWins   = 3;
input bool   InpResetConsLossDaily = true;

input group "=== KILL SWITCH ==="
input double InpMaxOverallDDPct    = 15.0;
input bool   InpCloseAllOnKill     = true;

input group "=== TRADE SETTINGS ==="
input double InpRRMultTP1          = 1.0;
input double InpRRMultTP2          = 2.0;
input double InpRRMultTP3          = 3.5;
input int    InpMaxSpread          = 90;
input ulong  InpMagicNumber        = 202401;
input int    InpMaxSlippage        = 30;

input group "=== BROKER STOP LEVEL ==="
input double InpStopsLevelBuffer   = 1.2;

input group "=== INDICATORS ==="
input int    InpEMAFast            = 20;
input int    InpEMASlow            = 50;
input int    InpEMATrend           = 200;
input int    InpATRPeriod          = 7;
input int    InpRSIPeriod          = 14;
input double InpRSIOBLevel         = 70.0;
input double InpRSIOSLevel         = 30.0;
input int    InpADXPeriod          = 14;
input int    InpVolSMAPeriod       = 20;

input group "=== MARKET STRUCTURE ==="
input int    InpMSLookback         = 50;
input int    InpZoneLookback       = 150;
input int    InpLookback           = 200;
input int    InpOBLookback         = 30;
input int    InpFVGLookback        = 20;
input double InpFVGMinGapMult      = 1.5;
input int    InpMaxZones           = 10;
input int    InpMaxOBs             = 6;
input int    InpMaxFVGs            = 3;

input group "=== HTF ==="
input ENUM_TIMEFRAMES InpHTF       = PERIOD_H1;

input group "=== SL SETTINGS ==="
input double InpSLBufferATR        = 0.2;
input double InpSLMinATR           = 1.0;
input double InpSLMaxATR           = 1.3;

input group "=== BREAKEVEN ==="
input double InpBEBufferATR        = 0.02;

input group "=== SNIPER CONFLUENCE WEIGHTS ==="
input int    InpTier1Weight        = 3;
input int    InpTier2Weight        = 2;
input int    InpTier3Weight        = 1;
input int    InpMinSniperScore     = 12;
input int    InpMinTier1           = 2;

input group "=== ZONE SETTINGS ==="
input double InpBaseBodyRatio      = 0.4;
input double InpSRProximityATR     = 1.5;
input double InpADXThreshold       = 18.0;

input group "=== SUPPORT & RESISTANCE ==="
input bool   InpUseSRLogic         = true;
input int    InpSRLookbackBars     = 50;
input double InpSRZoneBufferATR    = 0.5;
input bool   InpAllowCounterTrend  = false;
input double InpCounterTrendLotMul = 0.5;

input group "=== LIQUIDITY ==="
input int    InpLiqLookback        = 50;
input double InpLiqToleranceATR    = 0.2;
input int    InpLiqMaxAge          = 100;

input group "=== FIBONACCI ==="
input bool   InpUseFibLogic        = true;
input double InpFib382             = 0.382;
input double InpFib500             = 0.500;
input double InpFib618             = 0.618;
input int    InpFibLookbackBars    = 30;
input double InpFibBufferATR       = 0.3;

input group "=== SESSION FILTER ==="
input bool   InpUseSessionFilter   = false;
input int    InpSession1Start      = 700;
input int    InpSession1End        = 1200;
input int    InpSession2Start      = 1300;
input int    InpSession2End        = 1700;
input bool   InpBlockFridayClose   = true;

input group "=== HTF CONFLICT ==="
input bool   InpTradeOnConflict    = true;
input double InpConflictLotMul     = 0.5;
input bool   InpConflictSROnly     = true;
input int    InpConflictMinScore   = 14;

input group "=== ENTRY TIMING ==="
input bool   InpEntryOnBarClose    = true;
input double InpEntryZoneBufATR    = 0.35;
input double InpEntryLineBufATR    = 0.25;
input bool   InpImmediateEntryOnStrongSignal = true;
input int    InpImmediateMinScore  = 18;
input bool   InpEntryOnCurrentTick = false;

input group "=== ADVANCED ENTRY CONFIRMATION ==="
input bool   InpSmartRejectionDetection = true;
input double InpPinBarWickRatio = 2.0;
input int    InpRetraceConfirmBars = 2;
input bool   InpAllowRetraceEntry = true;
input double InpRetraceMaxPercent = 0.5;

input group "=== ENTRY CONFIRMATION ==="
input bool   InpRequireCloseConfirm  = true;
input int    InpPlanExpireBars       = 10;
input bool   InpRequireRejectionWick = true;
input double InpMinReactionBodyPct     = 0.35;
input double InpReactionClosePosThresh = 0.60;
input double InpReactionBreakBufferATR = 0.05;
input bool   InpSkipAmbiguousDualSignals = true;
input double InpPlanAdverseATR         = 1.5;

input group "=== PRICE REACTION CONFLUENCE ==="
input bool   InpRequirePriceReaction  = true;
input double InpReactionWickMinATR    = 0.2;
input int    InpReactionLookback      = 5;

input group "=== STALE PLAN MANAGEMENT ==="
input bool   InpAutoCancelStalePlans = true;
input double InpStalePlanATRMult = 1.5;
input int    InpStalePlanNoTouchBars = 2;

input group "=== ANTI-FLICKER ==="
input int    InpLightRedrawSec     = 3;
input int    InpDashRefreshSec     = 2;

input group "=== ALERTS ==="
input bool   InpEnableAlerts       = false;
input bool   InpSendPush           = false;
input bool   InpEnableEmail        = false;
input bool   InpEnableLogging      = false;

input group "=== DEBUG ==="
input bool   InpDebugLogs          = false;

input group "=== SCALPER MODE (Auto for Gold M3/M5) ==="
input bool   InpForceScalperMode    = false;
input int    InpScalperReactionBars  = 1;
input double InpScalperBreakBufferATR = 0.03;
input bool   InpScalperRequireWick   = false;
input double InpScalperMinBodyPct    = 0.20;

#define STATE_FILE_VERSION  12
#define MAX_TRADE_BOXES     100

//+------------------------------------------------------------------+
//| FIXED Z-ORDER CONSTANTS                                          |
//+------------------------------------------------------------------+
#define ZONE_ZORDER         -10
#define DASH_BG_ZORDER       5
#define DASH_INNER_ZORDER    6
#define DASH_HDR_ZORDER      7
#define DASH_TEXT_ZORDER    13
#define PLAN_LINE_ZORDER     5
#define TRADE_BOX_ZORDER     6
#define EMA_LINE_ZORDER      1
#define SR_LINE_ZORDER       2

//+------------------------------------------------------------------+
//| DASHBOARD CONSTANTS                                              |
//+------------------------------------------------------------------+
#define DASH_X          10
#define DASH_Y          20
#define DASH_LINE_H     22
#define DASH_FONT_SZ     7
#define DASH_FONT       "Consolas"
#define DASH_WIDTH      780
#define DASH_MAX_LINES  160

//+------------------------------------------------------------------+
//| STRUCTS                                                          |
//+------------------------------------------------------------------+
struct Zone
{
   double   top, bottom;
   datetime startTime, endTime;
   bool     active, fresh, mitigated, isBullish;
   double   quality;
   int      touches, id;
   bool     isMitigation, wasEntryZone;
   color    zoneColor;
   string   label;
   datetime time;
   bool     tested;
   int      baseIndex;
};

struct OrderBlock
{
   double   top, bottom;
   datetime time;
   bool     isBullish, mitigated;
   double   quality;
};

struct FVGZone
{
   double   top, bottom;
   datetime time;
   bool     isBullish, filled;
};

struct LiquidityLevel
{
   double   price, size;
   datetime time;
   bool     isHigh, swept;
};

struct MarketStructure
{
   double   lastHH, lastLL, lastLH, lastHL;
   datetime lastHHTime, lastLLTime, lastLHTime, lastHLTime;
   bool     bullStructure, bosDetected, chochDetected;
   double   confHL, confLH;
   datetime confHLTime, confLHTime;
};

struct TradeBox
{
   double   entry, sl, tp1, tp2, tp3, lots;
   datetime entryTime, exitTime;
   bool     isLong;
   string   result;
   int      score;
};

struct SwingPoint
{
   double   price;
   datetime time;
   bool     isHigh;
};

struct SniperResult
{
   int      totalScore, tier1Count, tier2Count, tier3Count;
   bool     t1_HTF, t1_Zone, t1_OB, t1_MS;
   bool     t2_SR, t2_FVG, t2_CHoCH;
   bool     t3_EMA, t3_ADX, t3_RSI;
   double   obTop, obBottom, fvgTop, fvgBottom, srLevel;
   bool     hasBullOB, hasBearOB, hasBullFVG, hasBearFVG;
   bool     nearSupport, nearResistance;
   string   qualityLabel;
   int      zoneIdUsed;
   bool     hasBullishCHoCH;
   bool     hasBearishCHoCH;
};

struct FibState
{
   double   fibHigh, fibLow, fib382, fib500, fib618;
   double   swingHigh, swingLow, activeFibPrice;
   datetime fibHighTime, fibLowTime, swingHighTime, swingLowTime;
   bool     isBullRetracement, isBearRetracement;
   bool     atFib382, atFib500, atFib618;
   bool     buySignal, sellSignal, bullish;
   string   fibLabel;
};

struct SRState
{
   double   supportLevel, resistanceLevel, secLevels[10];
   datetime supportTime, resistanceTime;
   bool     atSupport, atResistance, bounceUp, bounceDown;
   int      supportTouches, resistanceTouches;
};

struct PAPattern
{
   datetime time;
   double   price;
   string   name;
   bool     isBullish;
};

struct PerformanceStats
{
   int      totalTrades, winTrades, lossTrades, beTrades;
   int      todayTrades, todayWins;
   int      maxConsecWins, maxConsecLosses;
   int      currentConsecWins, currentConsecLosses;
   double   totalPnL, totalWinPnL, totalLossPnL;
   double   avgWin, avgLoss, profitFactor, expectancy, winRate;
   double   maxDD, currentDD, todayPnL, peakEquity;
};

struct PendingPlan
{
   bool     active, isLong, isConflict, reactionConfirmed;
   double   entryLine, sl, tp1, tp2, tp3, lot;
   double   reactionWickHigh, reactionWickLow;
   int      score, barsWaited, maxBarsWait;
   datetime planTime, planBar, reactionTime;
   double   slDistATR;
   datetime planBarTime;
   datetime lastConfirmBarTime;
   datetime reactionBarTime;
   double   reactionHigh;
   double   reactionLow;
   double   invalidLevel;
};

//+------------------------------------------------------------------+
//| v5.1: Multi-Position Trade State                                 |
//+------------------------------------------------------------------+
struct MultiPositionTrade
{
   bool     active;
   datetime entryTime;
   bool     isLong;

   ulong    pos1Ticket;
   ulong    pos2Ticket;
   ulong    pos3Ticket;
   ulong    pos1Id;
   ulong    pos2Id;
   ulong    pos3Id;

   double   entryPrice;
   double   slPrice;
   double   tp1Price;
   double   tp2Price;
   double   tp3Price;
   double   lotPerPosition;

   bool     tp1Hit;
   bool     tp2Hit;
   bool     tp3Hit;
   bool     pos1Closed;
   bool     pos2Closed;
   bool     pos3Closed;
   bool     beMoved;
   bool     trailMoved;

   int      score;
   bool     isConflictTrade;

   double   realizedPnL;
   bool     finalized;
   double   initialRiskMoney;
   datetime openStartTime;
};

//+------------------------------------------------------------------+
//| GLOBALS                                                          |
//+------------------------------------------------------------------+
string          prefix           = "";
string          g_activeBoxPfx   = "";
MarketStructure ms;

Zone            demandZones[];
Zone            supplyZones[];
OrderBlock      orderBlocks[];
FVGZone         fvgZones[];
LiquidityLevel  liquidityLevels[];
double          srLevels[];
PAPattern       paPatterns[];

datetime        lastZoneUpdateTime   = 0;
int             activeEntryDemandId  = -1;
int             activeEntrySupplyId  = -1;
double          activeEntryZoneTop   = 0;
double          activeEntryZoneBot   = 0;

bool            g_inDemandApproach  = false;
bool            g_inSupplyApproach  = false;
int             g_approachDemandIdx = -1;
int             g_approachSupplyIdx = -1;

TradeBox        tradeBoxes[];
SwingPoint      swingPoints[];

MultiPositionTrade g_mpTrade;

// Legacy compatibility fields
bool     tradePlanned    = false;
bool     entryHit        = false;
bool     isLong          = false;
double   entryPrice      = 0;
double   slPrice         = 0;
double   tp1Price        = 0;
double   tp2Price        = 0;
double   tp3Price        = 0;
datetime entryTime       = 0;
bool     tp1Hit          = false;
bool     tp2Hit          = false;
bool     tp3Hit          = false;
bool     breakevenMoved  = false;
ulong    openTicket      = 0;
double   g_initialLots   = 0;
int      g_tradePhase    = 0;
bool     g_isConflictTrade = false;
bool     g_closeRecorded = false;

int      consLosses      = 0;
int      consWins        = 0;
int      totalTrades     = 0;
int      winTrades       = 0;
bool     tradingPaused   = false;
double   dailyStartEquity= 0;
double   peakEquity      = 0;
double   maxDrawdown     = 0;
double   pnlHistory[];

datetime g_lastResetDate    = 0;
datetime g_lastTradeBarTime = 0;
double   g_initialDeposit   = 0;
int      zoneIdCounter      = 0;
double   g_lastATR          = 0;

double   g_cachedEquity     = 0;
double   g_cachedBalance    = 0;

datetime g_indCacheBar      = 0;
double   g_cATR=0, g_cRSI=0, g_cADX=0, g_cDIP=0, g_cDIM=0;
double   g_cEMAf=0, g_cEMAs=0, g_cEMAt=0;
double   g_cHTFf=0, g_cHTFs=0;

int      hEMAFast        = INVALID_HANDLE;
int      hEMASlow        = INVALID_HANDLE;
int      hEMATrend       = INVALID_HANDLE;
int      hATR            = INVALID_HANDLE;
int      hRSI            = INVALID_HANDLE;
int      hADX            = INVALID_HANDLE;
int      hHTFEMAFast     = INVALID_HANDLE;
int      hHTFEMASlow     = INVALID_HANDLE;

datetime lastBarTime       = 0;
datetime lastRedrawTime    = 0;
datetime lastSignalBarTime = 0;
datetime lastHeavyDrawBar  = 0;

SniperResult lastSniperLong;
SniperResult lastSniperShort;

FibState  g_fibState;
SRState   g_srState;

bool      g_htfConflict        = false;
bool      g_conflictLongAllow  = false;
bool      g_conflictShortAllow = false;

PerformanceStats g_perf;
PendingPlan      g_plan;

datetime g_lastManageBar = 0;
datetime g_lastPhase0Bar = 0;
datetime g_lastPhase1Bar = 0;
datetime g_lastPhase2Bar = 0;

int g_lastDashPanelH = 0;
int g_lastDashLines    = 0;
bool g_dashInitialized  = false;
datetime g_lastDashDraw     = 0;

int g_closeRetryCount = 0;

double   g_dailyStartEquity    = 0;
double   g_peakEquity          = 0;
int      g_consWins            = 0;
int      g_consLosses          = 0;
bool     g_tradingPaused       = false;

bool            g_isScalperActive   = false;
string          g_autoScalperSymbols[] = {"XAUUSD", "GOLD", "XAUEUR", "XAUGBP"};

datetime g_lastToastTime = 0;
string   g_toastMessage = "";
color    g_toastColor = clrWhite;

//+------------------------------------------------------------------+
//| FORWARD DECLARATIONS                                             |
//+------------------------------------------------------------------+
void   SaveStateToFile();
void   LoadStateFromFile();
void   RecordTradeClose(double closedPnL, string result);
void   UpdatePerfStats();
bool   ValidateInputs();
void   CheckDailyReset();
void   ResetDailyStats();
bool   IsHedgingAccount();
ulong  ResolveNewestBasketPositionTicket(datetime fromTime, ulong skip1=0, ulong skip2=0);
void   ResetLegacyTradeState();
void   ResetMultiPositionTrade();
bool   SplitLots3(double totalLot, double &l1, double &l2, double &l3);
double GetClosedPositionRealizedPnL(ulong positionId);
bool   IsScalperActive();
double GetScalperBreakBuffer(double atr);
bool   CheckScalperEntry(const MqlRates &rates[], double atr, bool planIsLong, double entryLine);
int    GetBasketLegIndexByPositionId(const ulong posId);
void   MarkBasketLegClosed(const int legIndex);
double GetDealNetProfit(const ulong dealTicket);
void   TryFinalizeBasketClose();
void   HandleCloseDealTransaction(const ulong dealTicket);
bool   CloseTicketWithLog(CTrade &tradeObj, const ulong ticket, const string legName);
void   ShowToast(string message, color col = clrYellow);
bool   ShouldEnterOnRetracement(const MqlRates &rates[], double atr, bool isLong, double entryLine);
bool   IsPlanStale(double atr);
bool   DidPriceMissTrade(double atr);
void   TrimTradeBoxes();

// Dashboard Helper Functions
string FmtPnL(double val, int digits);
string BC(bool v);
string FW(string s, int width);
string FWR(string s, int width);
string ScoreBar(int score, int maxScore);
string WinRateBar(double wr);
string GetQualityLabel(int score, int maxScore);
string FitDash(string s, int maxChars);

// v5.1 Multi-Position Trade Functions
bool   OpenMultiPositionTrade(bool goLong, double totalLot, double entry, double sl,
                              double tp1, double tp2, double tp3, int score, bool isConflict);
void   ManageMultiPositionTrade(double atr);
bool   HasOpenMultiPosition();
double CalculateMultiPositionPnL();
void   CloseAllMultiPositions();
void   SyncLegacyFromMultiPosition();

// Drawing functions
void   RemoveActiveTradeBox();
void   DrawTradeBoxes();
int    CountActiveZones(bool isDemand);
bool   IsZoneOverlapping(double newTop, double newBottom, double atr, bool isDemand);
void   DrawZoneRect(string name, datetime t1, datetime t2, double pH, double pL, color fillC, ENUM_LINE_STYLE bStyle, color bCol);
void   DrawZoneLabel(string name, datetime t, double price, string text, color col);
void   DrawTrendLine(string name, datetime t1, double p1, datetime t2, double p2, color col, int width, ENUM_LINE_STYLE style, bool ray);
void   DrawTextObj(string name, datetime t, double price, string text, color col, int fontSize);
void   CleanupStaleByPrefix(string pfx, string &keepSet[]);
void   CleanupAllObjects();
void   DrawDashboard(double atr, double rsi, double adxValue, double diPlus, double diMinus,
                     double emaFast, double emaSlow, bool emaBullStack, bool emaBearStack,
                     bool emaLongBias, bool emaShortBias, bool mtfBullish, bool mtfBearish,
                     bool htfConflict, double volSMA, double currentVol, double spreadPoints);
void   DrawEMALines(double emaFast, double emaSlow, double emaTrend);
void   DrawZones();
void   DrawOrderBlocks();
void   DrawFVG();
void   DrawMarketStructure();
void   DrawSRLevels();
void   DrawFibLevels();
void   DrawLiquidity();
void   DrawPAShapes();
void   DrawPnLCurve();
void   DrawTradeSetupLines(bool goLong, double entry, double sl, double tp1, double tp2, double tp3, datetime startTime);
void   DrawActiveTradeBox(bool goLong, double entry, double sl, double tp1, double tp2, double tp3, datetime startTime, int score, double lots);
void   UpdateActiveTradeBox();
void   UpdateTradeLines(datetime curTime);
void   DrawPlanLines();

// Plan functions
void   ClearPlan();
void   CancelPlan(string reason);
void   ResetTradePlan(PendingPlan &plan);
bool   CreateTradePlan(bool goLong, double lot, double refPx, double sl, double tp1, double tp2, double tp3, int score, bool isConflict, double slDistATR, double invalidationLevel);
void   CheckPlanConfirmation(const MqlRates &rates[], double atr);

// Utility functions
int    GetStopsLevelPoints();
int    GetFreezeLevelPoints();
double GetStopsLevelPrice();
double GetFreezeLevelPrice();
bool   IsValidInitialSL(bool isLongDir, double sl, double refPrice);
bool   IsValidInitialTP(bool isLongDir, double tp, double refPrice);
bool   IsValidStopModification(bool isLongDir, double newSL);
bool   AdjustSLToBrokerMinimum(bool isLongDir, double referencePrice, double &sl);
void   LogBrokerStopLevels();
bool   SafePositionModify(ulong ticket, bool isLongDir, double newSL, double newTP);
double NormalizeLot(double lot);
bool   PriceInZone(double price, double top, double bottom, double buf);
double CalcVolumeSMA(const MqlRates &rates[], int period);
bool   IsTradingSession();
ulong  GetOurPositionTicket();
bool   HasOpenPosition();
bool   RefreshOpenPositionState();
bool   SelectAndRefreshOurPosition();
bool   HasConfirmedOpenPosition();
void   SendPushAlert(string msg);
void   LogTrade(string direction, double entry, double sl, double tp1, double lots, string notes);
bool   ValidateBrokerSettings();
ENUM_ORDER_TYPE_FILLING GetBrokerFillingMode();
bool   RiskWithinBounds(double lot, double dist, double equity);
double GetBestZoneQuality(bool isDemand);
int    FindDemandZoneIdxById(int id);
int    FindSupplyZoneIdxById(int id);
double GetSpreadPoints();

// Market structure functions
void   UpdateSwingPoints(const MqlRates &rates[], double atr);
void   UpdateMarketStructure(const MqlRates &rates[], double atr);
double ScoreZone(const MqlRates &rates[], int i, bool isDemand, double atr, double volSMA);
void   SortZonesByQuality(Zone &zones[]);
bool   IsDemandInsideSupply(double dzTop, double dzBottom);
bool   IsSupplyInsideDemand(double szTop, double szBottom);
void   RebuildZones(const MqlRates &rates[], double atr);
void   UpdateZoneActiveStatus(const MqlRates &rates[], double atr);
void   CheckZoneMitigation(const MqlRates &rates[], double atr);
int    GetNearestDemandZone(double price, double atr_unused);
int    GetNearestSupplyZone(double price, double atr_unused);
void   AnalyseOrderBlocks(const MqlRates &rates[], double atr);
bool   ScanOrderBlocks(const MqlRates &rates[], double atr, bool goLong, double &obTop, double &obBottom);
void   AnalyseFVG(const MqlRates &rates[]);
bool   ScanFVG(const MqlRates &rates[], double atr, bool bullish, double &fvgTop, double &fvgBottom);
void   AnalyseLiquidity(const MqlRates &rates[], double atr);
void   AnalysePAPatterns(const MqlRates &rates[]);
void   UpdateSRLevels(const MqlRates &rates[], double atr);
void   UpdateSRState(const MqlRates &rates[], double atr);
void   UpdateFibState(const MqlRates &rates[], double atr);
void   UpdateHTFConflictState(bool emaLongBias, bool emaShortBias, bool emaBullStack, bool emaBearStack, bool mtfBullish, bool mtfBearish);
bool   ValidateTradeContext(bool goLong, double entryPx, double atr);
bool   PlaceTrade(bool goLong, double plannedEntry, double plannedSL, double plannedTP1, double plannedTP2, double plannedTP3, int score, bool isConflictTrade);
SniperResult CalcSniperScore(const MqlRates &rates[], double atr, double rsi, double adxValue, double diPlus, double diMinus, double emaFast, double emaSlow, bool emaBullStack, bool emaBearStack, bool emaLongBias, bool emaShortBias, bool emaPriceAbove, bool mtfBullish, bool mtfBearish, bool htfConflict, bool goLong);
double CalcLotSize(double slDistPrice, bool isConflictMode);
double CalcLongSL(const MqlRates &rates[], double atr, const SniperResult &sr, double entryRef);
double CalcShortSL(const MqlRates &rates[], double atr, const SniperResult &sr, double entryRef);
void   EvaluateEntrySignals(const MqlRates &rates[], double atr, double rsi, double adxVal, double diPlus, double diMinus, double emaFast, double emaSlow, double emaTrend, double htfFast, double htfSlow);
void   ManageTrade(const MqlRates &rates[], double atr);
bool   RefreshIndicatorCache(double &atr, double &rsi, double &adxVal, double &diPlus, double &diMinus, double &emaFast, double &emaSlow, double &emaTrend, double &htfFast, double &htfSlow);
void   DoFullRedraw(const MqlRates &rates[], double atr, double rsi, double adxVal, double diPlus, double diMinus, double emaFast, double emaSlow, double emaTrend, double htfFast, double htfSlow);
ulong  ResolveLivePositionTicket(int retries = 10, int sleepMs = 100);
int    GetLotDigits();
void   LogInfo(string tag, string msg);
void   LogWarn(string tag, string msg);
void   LogErr(string tag, string msg);
void   DebugLog(string tag, string msg);
bool   IsSpreadOK();
bool   HasStrongDeparture(const MqlRates &rates[], int i, bool demandSide, double atr);

//+------------------------------------------------------------------+
//| DASHBOARD HELPER FUNCTIONS                                       |
//+------------------------------------------------------------------+

string FmtPnL(double val, int digits = 2)
{
   return (val >= 0 ? "+" : "") + DoubleToString(val, digits);
}

string BC(bool v)
{
   return v ? "OK" : "X";
}

string FW(string s, int width)
{
   int len = StringLen(s);
   if(len >= width) return StringSubstr(s, 0, width);
   string pad = "";
   for(int i = 0; i < width - len; i++) pad += " ";
   return s + pad;
}

string FWR(string s, int width)
{
   int len = StringLen(s);
   if(len >= width) return StringSubstr(s, 0, width);
   string pad = "";
   for(int i = 0; i < width - len; i++) pad += " ";
   return pad + s;
}

string ScoreBar(int score, int maxScore)
{
   if(maxScore <= 0) return "[----------]";
   int filled = (int)MathRound((double)score / maxScore * 10.0);
   filled = MathMin(10, MathMax(0, filled));
   string bar = "[";
   for(int i = 0; i < 10; i++)
      bar += (i < filled) ? "#" : ".";
   bar += "] " + FWR(IntegerToString(score), 2) + "/" + IntegerToString(maxScore);
   return bar;
}

string WinRateBar(double wr)
{
   int filled = (int)MathRound(wr / 100.0 * 10.0);
   filled = MathMin(10, MathMax(0, filled));
   string bar = "[";
   for(int i = 0; i < 10; i++)
      bar += (i < filled) ? "#" : ".";
   bar += "] " + DoubleToString(wr, 1) + "%";
   return bar;
}

string GetQualityLabel(int score, int maxScore)
{
   if(maxScore <= 0) return "n/a";
   double pct = (double)score / maxScore * 100.0;
   if(pct >= 85) return "ELITE";
   if(pct >= 70) return "STRONG";
   if(pct >= 55) return "GOOD";
   if(pct >= 40) return "FAIR";
   if(pct >= 25) return "WEAK";
   return "POOR";
}

string FitDash(string s, int maxChars)
{
   if(StringLen(s) <= maxChars) return s;
   return StringSubstr(s, 0, maxChars - 3) + "...";
}

void ShowToast(string message, color col = clrYellow)
{
   g_toastMessage = message;
   g_toastColor = col;
   g_lastToastTime = TimeCurrent();
   Print(message);
}

//+------------------------------------------------------------------+
//| FIX v5.1: Spread expressed in POINTS for correct comparisons     |
//+------------------------------------------------------------------+
double GetSpreadPoints()
{
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(ask <= 0.0 || bid <= 0.0 || _Point <= 0.0) return 0.0;
   return (ask - bid) / _Point;
}

//+------------------------------------------------------------------+
//| FIX v5.1: Trim TradeBox history to bound memory                  |
//+------------------------------------------------------------------+
void TrimTradeBoxes()
{
   int sz = ArraySize(tradeBoxes);
   if(sz <= MAX_TRADE_BOXES) return;

   int extra = sz - MAX_TRADE_BOXES;
   for(int i = 0; i < MAX_TRADE_BOXES; i++)
      tradeBoxes[i] = tradeBoxes[i + extra];
   ArrayResize(tradeBoxes, MAX_TRADE_BOXES);
}

//+------------------------------------------------------------------+
//| Check and perform daily reset if needed                          |
//+------------------------------------------------------------------+
void CheckDailyReset()
{
   MqlDateTime today, last;
   TimeToStruct(TimeCurrent(), today);
   TimeToStruct(g_lastResetDate, last);

   if(today.day != last.day || today.mon != last.mon || today.year != last.year)
   {
      ResetDailyStats();
      g_lastResetDate = TimeCurrent();
      Print("Daily reset performed");
   }
}

//+------------------------------------------------------------------+
//| Reset daily statistics                                           |
//+------------------------------------------------------------------+
void ResetDailyStats()
{
   dailyStartEquity = AccountInfoDouble(ACCOUNT_EQUITY);
   g_dailyStartEquity = dailyStartEquity;
   peakEquity = dailyStartEquity;
   g_peakEquity = peakEquity;
   tradingPaused = false;
   g_tradingPaused = false;
   g_perf.todayPnL = 0;
   g_perf.todayTrades = 0;
   g_perf.todayWins = 0;
   if(InpResetConsLossDaily)
   {
      consLosses = 0;
      g_consLosses = 0;
   }
   g_consWins = consWins;
   Print("Daily reset | Equity: ", dailyStartEquity);
}

//+------------------------------------------------------------------+
//| Update Performance Statistics                                    |
//+------------------------------------------------------------------+
void UpdatePerfStats()
{
   g_perf.totalTrades = totalTrades;
   g_perf.winTrades = winTrades;
   g_perf.lossTrades = totalTrades - winTrades - g_perf.beTrades;
   if(g_perf.lossTrades < 0) g_perf.lossTrades = 0;

   double totalWin = 0, totalLoss = 0;
   int wCnt = 0, lCnt = 0;
   int pSz = ArraySize(pnlHistory);
   g_perf.totalPnL = 0;

   for(int i = 0; i < pSz; i++)
   {
      g_perf.totalPnL += pnlHistory[i];
      if(pnlHistory[i] > 0) { totalWin += pnlHistory[i]; wCnt++; }
      if(pnlHistory[i] < 0) { totalLoss += pnlHistory[i]; lCnt++; }
   }

   g_perf.avgWin = (wCnt > 0) ? totalWin / wCnt : 0;
   g_perf.avgLoss = (lCnt > 0) ? totalLoss / lCnt : 0;
   g_perf.profitFactor = (lCnt > 0 && MathAbs(totalLoss) > 0) ? (wCnt > 0 ? totalWin / MathAbs(totalLoss) : 0) : (wCnt > 0 ? 999 : 0);
   g_perf.winRate = (totalTrades > 0) ? (double)winTrades / totalTrades * 100.0 : 0.0;

   double wr = g_perf.winRate / 100.0;
   g_perf.expectancy = (g_perf.avgWin * wr) + (g_perf.avgLoss * (1.0 - wr));

   double eq = AccountInfoDouble(ACCOUNT_EQUITY);
   if(eq > g_perf.peakEquity) g_perf.peakEquity = eq;
   g_perf.currentDD = (g_perf.peakEquity > 0) ? (g_perf.peakEquity - eq) / g_perf.peakEquity * 100.0 : 0.0;
   if(g_perf.currentDD > g_perf.maxDD) g_perf.maxDD = g_perf.currentDD;

   g_perf.currentConsecWins = consWins;
   g_perf.currentConsecLosses = consLosses;
   if(consWins > g_perf.maxConsecWins) g_perf.maxConsecWins = consWins;
   if(consLosses > g_perf.maxConsecLosses) g_perf.maxConsecLosses = consLosses;
}

//+------------------------------------------------------------------+
//| HELPER FUNCTIONS                                                 |
//+------------------------------------------------------------------+
bool IsHedgingAccount()
{
   long margin_mode = AccountInfoInteger(ACCOUNT_MARGIN_MODE);
   return (margin_mode == ACCOUNT_MARGIN_MODE_RETAIL_HEDGING);
}

ulong ResolveNewestBasketPositionTicket(datetime fromTime, ulong skip1=0, ulong skip2=0)
{
   ulong bestTicket = 0;
   datetime bestTime = 0;

   int total = PositionsTotal();
   for(int i = 0; i < total; i++)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || ticket == skip1 || ticket == skip2) continue;
      if(!PositionSelectByTicket(ticket)) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      if(PositionGetInteger(POSITION_MAGIC) != (long)InpMagicNumber) continue;

      datetime t = (datetime)PositionGetInteger(POSITION_TIME);
      if(t >= fromTime && t >= bestTime)
      {
         bestTime = t;
         bestTicket = ticket;
      }
   }

   return bestTicket;
}

void ResetLegacyTradeState()
{
   tradePlanned = false;
   entryHit = false;
   isLong = false;
   entryPrice = 0;
   slPrice = 0;
   tp1Price = 0;
   tp2Price = 0;
   tp3Price = 0;
   entryTime = 0;
   tp1Hit = false;
   tp2Hit = false;
   tp3Hit = false;
   breakevenMoved = false;
   openTicket = 0;
   g_initialLots = 0;
   g_tradePhase = 0;
   g_isConflictTrade = false;
}

void ResetMultiPositionTrade()
{
   ZeroMemory(g_mpTrade);
   g_mpTrade.active = false;
   g_mpTrade.finalized = false;
   g_mpTrade.realizedPnL = 0.0;
   g_mpTrade.initialRiskMoney = 0.0;
   g_mpTrade.openStartTime = 0;
   g_mpTrade.pos1Id = 0;
   g_mpTrade.pos2Id = 0;
   g_mpTrade.pos3Id = 0;
}

bool SplitLots3(double totalLot, double &l1, double &l2, double &l3)
{
   l1 = NormalizeLot(totalLot / 3.0);
   l2 = NormalizeLot(totalLot / 3.0);
   l3 = NormalizeLot(totalLot - l1 - l2);

   double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   if(l1 < minLot || l2 < minLot || l3 < minLot)
      return false;

   return true;
}

double GetClosedPositionRealizedPnL(ulong positionId)
{
   if(positionId == 0) return 0.0;

   double pnl = 0.0;
   datetime fromTime = TimeCurrent() - 86400 * 30;
   datetime toTime = TimeCurrent() + 60;

   if(!HistorySelect(fromTime, toTime))
      return 0.0;

   int deals = HistoryDealsTotal();
   for(int i = 0; i < deals; i++)
   {
      ulong dealTicket = HistoryDealGetTicket(i);
      if(dealTicket == 0) continue;

      ulong posId = (ulong)HistoryDealGetInteger(dealTicket, DEAL_POSITION_ID);
      if(posId != positionId) continue;

      int entryType = (int)HistoryDealGetInteger(dealTicket, DEAL_ENTRY);
      if(entryType == DEAL_ENTRY_OUT || entryType == DEAL_ENTRY_OUT_BY)
      {
         double profit = HistoryDealGetDouble(dealTicket, DEAL_PROFIT);
         double swap = HistoryDealGetDouble(dealTicket, DEAL_SWAP);
         double commission = HistoryDealGetDouble(dealTicket, DEAL_COMMISSION);
         pnl += profit + swap + commission;
      }
   }

   return pnl;
}

//+------------------------------------------------------------------+
//| BASKET CLOSE ACCOUNTING HELPERS                                  |
//+------------------------------------------------------------------+
int GetBasketLegIndexByPositionId(const ulong posId)
{
   if(posId == 0) return 0;
   if(posId == g_mpTrade.pos1Id) return 1;
   if(posId == g_mpTrade.pos2Id) return 2;
   if(posId == g_mpTrade.pos3Id) return 3;
   return 0;
}

void MarkBasketLegClosed(const int legIndex)
{
   if(legIndex == 1) g_mpTrade.pos1Closed = true;
   if(legIndex == 2) g_mpTrade.pos2Closed = true;
   if(legIndex == 3) g_mpTrade.pos3Closed = true;
}

double GetDealNetProfit(const ulong dealTicket)
{
   if(!HistoryDealSelect(dealTicket))
      return 0.0;

   double profit = HistoryDealGetDouble(dealTicket, DEAL_PROFIT);
   double commission = HistoryDealGetDouble(dealTicket, DEAL_COMMISSION);
   double swap = HistoryDealGetDouble(dealTicket, DEAL_SWAP);

   return profit + commission + swap;
}

void TryFinalizeBasketClose()
{
   if(!g_mpTrade.active || g_mpTrade.finalized)
      return;

   if(!(g_mpTrade.pos1Closed && g_mpTrade.pos2Closed && g_mpTrade.pos3Closed))
      return;

   g_mpTrade.finalized = true;

   double pnl = g_mpTrade.realizedPnL;
   string result = pnl > 0 ? "WIN" : (pnl < 0 ? "LOSS" : "BE");
   RecordTradeClose(pnl, result);

   g_mpTrade.active = false;
   SaveStateToFile();
   ResetMultiPositionTrade();
}

void HandleCloseDealTransaction(const ulong dealTicket)
{
   // FIX v5.1: Guard against stale events when no basket is active
   if(!g_mpTrade.active) return;

   if(!HistoryDealSelect(dealTicket))
      return;

   if(HistoryDealGetString(dealTicket, DEAL_SYMBOL) != _Symbol)
      return;

   if((long)HistoryDealGetInteger(dealTicket, DEAL_MAGIC) != (long)InpMagicNumber)
      return;

   long entry = HistoryDealGetInteger(dealTicket, DEAL_ENTRY);
   if(entry != DEAL_ENTRY_OUT && entry != DEAL_ENTRY_OUT_BY)
      return;

   ulong posId = (ulong)HistoryDealGetInteger(dealTicket, DEAL_POSITION_ID);
   int legIndex = GetBasketLegIndexByPositionId(posId);
   if(legIndex == 0)
      return;

   double net = GetDealNetProfit(dealTicket);
   g_mpTrade.realizedPnL += net;
   MarkBasketLegClosed(legIndex);

   PrintFormat("Close deal processed: leg=%d deal=%I64u posId=%I64u net=%.2f total=%.2f",
               legIndex, dealTicket, posId, net, g_mpTrade.realizedPnL);

   TryFinalizeBasketClose();
}

//+------------------------------------------------------------------+
//| STALE PLAN DETECTION                                             |
//+------------------------------------------------------------------+
bool DidPriceMissTrade(double atr)
{
   if(!g_plan.active) return false;

   double currentAsk = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double currentBid = SymbolInfoDouble(_Symbol, SYMBOL_BID);

   bool tp1Reached = g_plan.isLong ?
                     (currentBid >= g_plan.tp1 - _Point * 5) :
                     (currentAsk <= g_plan.tp1 + _Point * 5);

   bool tp2Reached = g_plan.isLong ?
                     (currentBid >= g_plan.tp2 - _Point * 5) :
                     (currentAsk <= g_plan.tp2 + _Point * 5);

   bool tp3Reached = g_plan.isLong ?
                     (currentBid >= g_plan.tp3 - _Point * 5) :
                     (currentAsk <= g_plan.tp3 + _Point * 5);

   if(tp1Reached || tp2Reached || tp3Reached)
   {
      string reachedLevel = tp3Reached ? "TP3" : (tp2Reached ? "TP2" : "TP1");
      if(InpDebugLogs)
         Print("Missed trade: Price already reached ", reachedLevel,
               " without entry. Entry=", g_plan.entryLine,
               " Current=", (g_plan.isLong ? currentBid : currentAsk));
      return true;
   }

   return false;
}

bool IsPlanStale(double atr)
{
   if(!g_plan.active) return false;
   if(!InpAutoCancelStalePlans) return false;

   if(DidPriceMissTrade(atr))
      return true;

   double currentAsk = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double currentBid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double currentPrice = g_plan.isLong ? currentBid : currentAsk;

   double distanceFromEntry = MathAbs(currentPrice - g_plan.entryLine);
   double slDistance = MathAbs(g_plan.sl - g_plan.entryLine);

   double tpDistance = g_plan.isLong ?
                       (g_plan.tp1 - g_plan.entryLine) :
                       (g_plan.entryLine - g_plan.tp1);

   if(tpDistance > 0 && distanceFromEntry >= tpDistance * 0.8)
   {
      if(InpDebugLogs)
         Print("Plan stale: Price already near TP1. Entry=", g_plan.entryLine,
               " Current=", currentPrice, " TP1=", g_plan.tp1);
      return true;
   }

   double maxAdverseMove = slDistance * InpStalePlanATRMult;
   bool adverseMove = g_plan.isLong ?
                      (currentPrice < g_plan.entryLine - maxAdverseMove) :
                      (currentPrice > g_plan.entryLine + maxAdverseMove);

   if(adverseMove)
   {
      if(InpDebugLogs)
         Print("Plan stale: Adverse move. Entry=", g_plan.entryLine,
               " Current=", currentPrice, " SL=", g_plan.sl);
      return true;
   }

   if(g_plan.barsWaited >= g_plan.maxBarsWait)
   {
      if(InpDebugLogs)
         Print("Plan stale: Expired after ", g_plan.barsWaited, " bars");
      return true;
   }

   if(g_plan.invalidLevel > 0)
   {
      bool invalidBroken = g_plan.isLong ?
                           (currentPrice < g_plan.invalidLevel) :
                           (currentPrice > g_plan.invalidLevel);
      if(invalidBroken)
      {
         if(InpDebugLogs)
            Print("Plan stale: Invalid level broken. Level=", g_plan.invalidLevel,
                  " Current=", currentPrice);
         return true;
      }
   }

   static datetime lastStaleCheckBar = 0;
   datetime currentBar = iTime(_Symbol, PERIOD_CURRENT, 0);
   if(currentBar != lastStaleCheckBar)
   {
      lastStaleCheckBar = currentBar;

      MqlRates rates[];
      ArraySetAsSeries(rates, true);
      if(CopyRates(_Symbol, PERIOD_CURRENT, 0, InpStalePlanNoTouchBars + 2, rates) >= InpStalePlanNoTouchBars + 1)
      {
         double touchBuf = atr * InpEntryLineBufATR;
         bool touchedRecently = false;

         for(int i = 0; i < InpStalePlanNoTouchBars; i++)
         {
            if(g_plan.isLong)
            {
               if(rates[i].low <= g_plan.entryLine + touchBuf)
                  touchedRecently = true;
            }
            else
            {
               if(rates[i].high >= g_plan.entryLine - touchBuf)
                  touchedRecently = true;
            }
         }

         if(!touchedRecently && g_plan.barsWaited > 1)
         {
            if(InpDebugLogs)
               Print("Plan stale: No price touch in last ", InpStalePlanNoTouchBars, " bars");
            return true;
         }
      }
   }

   return false;
}

//+------------------------------------------------------------------+
//| Auto-detect if scalper mode should be active                     |
//+------------------------------------------------------------------+
bool IsScalperActive()
{
   if(InpForceScalperMode)
      return true;

   string symbolUpper = _Symbol;
   StringToUpper(symbolUpper);

   int sz = ArraySize(g_autoScalperSymbols);
   for(int i = 0; i < sz; i++)
   {
      string checkSymbol = g_autoScalperSymbols[i];
      StringToUpper(checkSymbol);
      if(StringFind(symbolUpper, checkSymbol) >= 0)
      {
         ENUM_TIMEFRAMES currentTF = Period();
         int tfSeconds = PeriodSeconds(currentTF);

         if(tfSeconds <= 300)
         {
            return true;
         }
         break;
      }
   }

   return false;
}

//+------------------------------------------------------------------+
//| Get break buffer based on market conditions                      |
//+------------------------------------------------------------------+
double GetScalperBreakBuffer(double atr)
{
   if(!g_isScalperActive)
      return atr * InpReactionBreakBufferATR;

   double baseBuffer = atr * InpScalperBreakBufferATR;

   double spreadPts = GetSpreadPoints();

   if(spreadPts > InpMaxSpread * 0.8)
      baseBuffer *= 1.3;
   else if(spreadPts < InpMaxSpread * 0.3)
      baseBuffer *= 0.8;

   return MathMax(baseBuffer, _Point * 10);
}

//+------------------------------------------------------------------+
//| SCALPER: Check for immediate entry without waiting for close     |
//+------------------------------------------------------------------+
bool CheckScalperEntry(const MqlRates &rates[], double atr, bool planIsLong, double entryLine)
{
   if(!g_isScalperActive) return false;

   double currentAsk = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double currentBid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double breakBuf = atr * InpScalperBreakBufferATR;
   double entryBuf = atr * InpEntryLineBufATR * 0.3;

   if(planIsLong)
   {
      bool priceAbove = (currentAsk > entryLine + breakBuf);
      bool candleBullish = (rates[0].close > rates[0].open);
      bool bodyStrong = MathAbs(rates[0].close - rates[0].open) > atr * 0.15;
      bool wickRejection = (rates[0].low <= entryLine + entryBuf && rates[0].close > entryLine);

      return (priceAbove && (candleBullish || bodyStrong)) || wickRejection;
   }
   else
   {
      bool priceBelow = (currentBid < entryLine - breakBuf);
      bool candleBearish = (rates[0].close < rates[0].open);
      bool bodyStrong = MathAbs(rates[0].close - rates[0].open) > atr * 0.15;
      bool wickRejection = (rates[0].high >= entryLine - entryBuf && rates[0].close < entryLine);

      return (priceBelow && (candleBearish || bodyStrong)) || wickRejection;
   }
}

//+------------------------------------------------------------------+
//| Check if we should enter on retracement                          |
//+------------------------------------------------------------------+
bool ShouldEnterOnRetracement(const MqlRates &rates[], double atr, bool isLong, double entryLine)
{
   if(!InpAllowRetraceEntry) return false;

   int sz = ArraySize(rates);
   if(sz < InpRetraceConfirmBars + 2) return false;

   bool hadInitialBreak = false;
   double breakPrice = 0;
   int breakBar = -1;

   for(int i = 1; i <= InpRetraceConfirmBars + 1; i++)
   {
      if(i >= sz) break;

      if(isLong)
      {
         if(rates[i].close > entryLine && rates[i].close > rates[i].open)
         {
            hadInitialBreak = true;
            breakPrice = rates[i].close;
            breakBar = i;
            break;
         }
      }
      else
      {
         if(rates[i].close < entryLine && rates[i].close < rates[i].open)
         {
            hadInitialBreak = true;
            breakPrice = rates[i].close;
            breakBar = i;
            break;
         }
      }
   }

   if(!hadInitialBreak) return false;

   double currentPrice = isLong ?
                         SymbolInfoDouble(_Symbol, SYMBOL_ASK) :
                         SymbolInfoDouble(_Symbol, SYMBOL_BID);

   double retraceAmount = isLong ? (entryLine - currentPrice) : (currentPrice - entryLine);
   double initialMove = isLong ? (breakPrice - entryLine) : (entryLine - breakPrice);

   if(initialMove <= 0) return false;

   double retracePercent = retraceAmount / initialMove;

   bool retraceOk = (retracePercent <= InpRetraceMaxPercent && retracePercent >= 0);
   bool comingBack = isLong ? (currentPrice < entryLine) : (currentPrice > entryLine);

   if(retraceOk && comingBack)
   {
      Print("Retracement entry: retrace=", DoubleToString(retracePercent * 100, 1),
            "% of initial move (", DoubleToString(initialMove, _Digits), ")");
      return true;
   }

   return false;
}

//+------------------------------------------------------------------+
//| IsZoneOverlapping                                                |
//+------------------------------------------------------------------+
bool IsZoneOverlapping(double newTop, double newBottom, double atr, bool isDemand)
{
   if(atr <= 0) return false;

   double overlapThreshold = atr * 0.15;

   if(isDemand)
   {
      int sz = ArraySize(demandZones);
      for(int i = 0; i < sz; i++)
      {
         if(!demandZones[i].active || demandZones[i].mitigated) continue;
         bool overlap = (newTop >= demandZones[i].bottom - overlapThreshold &&
                         newBottom <= demandZones[i].top + overlapThreshold);
         if(overlap) return true;
      }
   }
   else
   {
      int sz = ArraySize(supplyZones);
      for(int i = 0; i < sz; i++)
      {
         if(!supplyZones[i].active || supplyZones[i].mitigated) continue;
         bool overlap = (newTop >= supplyZones[i].bottom - overlapThreshold &&
                         newBottom <= supplyZones[i].top + overlapThreshold);
         if(overlap) return true;
      }
   }
   return false;
}

//+------------------------------------------------------------------+
//| Count Active Zones                                               |
//+------------------------------------------------------------------+
int CountActiveZones(bool isDemand)
{
   int count = 0;
   if(isDemand)
   {
      int sz = ArraySize(demandZones);
      for(int i = 0; i < sz; i++)
         if(demandZones[i].active && !demandZones[i].mitigated) count++;
   }
   else
   {
      int sz = ArraySize(supplyZones);
      for(int i = 0; i < sz; i++)
         if(supplyZones[i].active && !supplyZones[i].mitigated) count++;
   }
   return count;
}

//+------------------------------------------------------------------+
//| Get Best Zone Quality                                            |
//+------------------------------------------------------------------+
double GetBestZoneQuality(bool isDemand)
{
   double best = 0;
   if(isDemand)
   {
      int sz = ArraySize(demandZones);
      for(int i = 0; i < sz; i++)
         if(demandZones[i].active && !demandZones[i].mitigated && demandZones[i].quality > best)
            best = demandZones[i].quality;
   }
   else
   {
      int sz = ArraySize(supplyZones);
      for(int i = 0; i < sz; i++)
         if(supplyZones[i].active && !supplyZones[i].mitigated && supplyZones[i].quality > best)
            best = supplyZones[i].quality;
   }
   return best;
}


//+------------------------------------------------------------------+
//| Open Multi-Position Trade                                        |
//| FIX v5.1: ZeroMemory MOVED before population so captured         |
//|          position IDs are not wiped after capture.               |
//+------------------------------------------------------------------+
bool OpenMultiPositionTrade(bool goLong, double totalLot, double entry, double sl,
                            double tp1, double tp2, double tp3, int score, bool isConflict)
{
   if(g_mpTrade.active)
   {
      Print("Multi-position trade already active");
      return false;
   }

   double lot1 = 0, lot2 = 0, lot3 = 0;
   if(!SplitLots3(totalLot, lot1, lot2, lot3))
   {
      Print("Failed to split total lot across 3 positions. TotalLot=", totalLot);
      return false;
   }

   double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   if(lot1 < minLot || lot2 < minLot || lot3 < minLot)
   {
      Print("One or more split lots below minimum");
      return false;
   }

   CTrade tradeExec;
   tradeExec.SetExpertMagicNumber(InpMagicNumber);
   tradeExec.SetDeviationInPoints(InpMaxSlippage);
   tradeExec.SetTypeFilling(GetBrokerFillingMode());

   ulong pos1 = 0, pos2 = 0, pos3 = 0;
   ulong posId1 = 0, posId2 = 0, posId3 = 0;
   bool success = true;

   double normEntry = NormalizeDouble(entry, _Digits);
   double normSL = NormalizeDouble(sl, _Digits);
   double normTP1 = NormalizeDouble(tp1, _Digits);
   double normTP2 = NormalizeDouble(tp2, _Digits);
   double normTP3 = NormalizeDouble(tp3, _Digits);

   datetime openStart = TimeCurrent() - 5;

   // --- Position 1
   if(goLong)
      success = tradeExec.Buy(lot1, _Symbol, 0, normSL, normTP1, "SDS_TP1");
   else
      success = tradeExec.Sell(lot1, _Symbol, 0, normSL, normTP1, "SDS_TP1");

   if(success)
   {
      pos1 = ResolveNewestBasketPositionTicket(openStart);
      if(PositionSelectByTicket(pos1))
         posId1 = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
   }
   else
   {
      Print("Failed to open Position 1 | Retcode: ", tradeExec.ResultRetcode());
      return false;
   }

   Sleep(100);

   // --- Position 2
   if(goLong)
      success = tradeExec.Buy(lot2, _Symbol, 0, normSL, normTP2, "SDS_TP2");
   else
      success = tradeExec.Sell(lot2, _Symbol, 0, normSL, normTP2, "SDS_TP2");

   if(success)
   {
      pos2 = ResolveNewestBasketPositionTicket(openStart, pos1);
      if(PositionSelectByTicket(pos2))
         posId2 = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
   }
   else
   {
      tradeExec.PositionClose(pos1, InpMaxSlippage);
      Print("Failed to open Position 2 - closed Position 1");
      return false;
   }

   Sleep(100);

   // --- Position 3
   if(goLong)
      success = tradeExec.Buy(lot3, _Symbol, 0, normSL, normTP3, "SDS_TP3");
   else
      success = tradeExec.Sell(lot3, _Symbol, 0, normSL, normTP3, "SDS_TP3");

   if(success)
   {
      pos3 = ResolveNewestBasketPositionTicket(openStart, pos1, pos2);
      if(PositionSelectByTicket(pos3))
         posId3 = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
   }
   else
   {
      tradeExec.PositionClose(pos1, InpMaxSlippage);
      tradeExec.PositionClose(pos2, InpMaxSlippage);
      Print("Failed to open Position 3 - closed all positions");
      return false;
   }

   if(pos1 == 0 || pos2 == 0 || pos3 == 0)
   {
      Print("Failed to resolve one or more live position tickets after order execution");
      // Best-effort cleanup of whatever did open
      if(pos1 != 0) tradeExec.PositionClose(pos1, InpMaxSlippage);
      if(pos2 != 0) tradeExec.PositionClose(pos2, InpMaxSlippage);
      if(pos3 != 0) tradeExec.PositionClose(pos3, InpMaxSlippage);
      return false;
   }

   // FIX v5.1: ZeroMemory FIRST, then populate. Old code did this in
   // reverse and wiped the captured position IDs.
   ZeroMemory(g_mpTrade);

   g_mpTrade.active = true;
   g_mpTrade.finalized = false;
   g_mpTrade.realizedPnL = 0.0;
   g_mpTrade.initialRiskMoney = 0.0;
   g_mpTrade.openStartTime = TimeCurrent();
   g_mpTrade.entryTime = TimeCurrent();
   g_mpTrade.isLong = goLong;
   g_mpTrade.pos1Ticket = pos1;
   g_mpTrade.pos2Ticket = pos2;
   g_mpTrade.pos3Ticket = pos3;
   g_mpTrade.pos1Id = posId1;
   g_mpTrade.pos2Id = posId2;
   g_mpTrade.pos3Id = posId3;
   g_mpTrade.entryPrice = normEntry;
   g_mpTrade.slPrice = normSL;
   g_mpTrade.tp1Price = normTP1;
   g_mpTrade.tp2Price = normTP2;
   g_mpTrade.tp3Price = normTP3;
   g_mpTrade.lotPerPosition = (lot1 + lot2 + lot3) / 3.0;
   g_mpTrade.score = score;
   g_mpTrade.isConflictTrade = isConflict;

   double slDist = MathAbs(normEntry - normSL);
   double tickVal = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tickVal > 0 && tickSize > 0)
      g_mpTrade.initialRiskMoney = totalLot * (slDist / tickSize) * tickVal;

   // FIX v5.1: Reset close-recorded flag so next finalize is recorded
   g_closeRecorded = false;
   g_closeRetryCount = 0;

   SyncLegacyFromMultiPosition();

   Print("=== MULTI-POSITION TRADE OPENED ===");
   Print("  Direction: ", goLong ? "LONG" : "SHORT");
   Print("  Lot per pos avg: ", g_mpTrade.lotPerPosition, " (Total: ", totalLot, ")");
   Print("  Entry: ", normEntry, " | SL: ", normSL);
   Print("  TP1: ", normTP1, " | TP2: ", normTP2, " | TP3: ", normTP3);
   Print("  Tickets: ", pos1, ", ", pos2, ", ", pos3);
   Print("  Position IDs: ", posId1, ", ", posId2, ", ", posId3);
   Print("==================================");

   return true;
}

//+------------------------------------------------------------------+
//| Manage Multi-Position Trade                                      |
//+------------------------------------------------------------------+
void ManageMultiPositionTrade(double atr)
{
   if(!g_mpTrade.active) return;

   if(g_mpTrade.pos1Closed && g_mpTrade.pos2Closed && g_mpTrade.pos3Closed)
   {
      SyncLegacyFromMultiPosition();
      return;
   }

   if(!g_mpTrade.pos1Closed && g_mpTrade.pos1Ticket > 0 && !PositionSelectByTicket(g_mpTrade.pos1Ticket))
   {
      g_mpTrade.pos1Closed = true;
      Print("Position 1 closed unexpectedly | Ticket: ", g_mpTrade.pos1Ticket);
   }
   if(!g_mpTrade.pos2Closed && g_mpTrade.pos2Ticket > 0 && !PositionSelectByTicket(g_mpTrade.pos2Ticket))
   {
      g_mpTrade.pos2Closed = true;
      Print("Position 2 closed unexpectedly | Ticket: ", g_mpTrade.pos2Ticket);
   }
   if(!g_mpTrade.pos3Closed && g_mpTrade.pos3Ticket > 0 && !PositionSelectByTicket(g_mpTrade.pos3Ticket))
   {
      g_mpTrade.pos3Closed = true;
      Print("Position 3 closed unexpectedly | Ticket: ", g_mpTrade.pos3Ticket);
   }

   if(!g_mpTrade.tp1Hit)
   {
      bool pos1StillOpen = (!g_mpTrade.pos1Closed && g_mpTrade.pos1Ticket > 0 && PositionSelectByTicket(g_mpTrade.pos1Ticket));
      if(!pos1StillOpen)
      {
         g_mpTrade.pos1Closed = true;
         g_mpTrade.tp1Hit = true;
         Print("TP1 CONFIRMED: Position 1 no longer open");

         if(!g_mpTrade.pos2Closed && !g_mpTrade.beMoved && g_mpTrade.pos2Ticket > 0 && PositionSelectByTicket(g_mpTrade.pos2Ticket))
         {
            double beOffset = atr * InpBEBufferATR;
            double bePrice = g_mpTrade.isLong ? (g_mpTrade.entryPrice + beOffset) : (g_mpTrade.entryPrice - beOffset);
            bePrice = NormalizeDouble(bePrice, _Digits);

            CTrade modTrade;
            modTrade.SetExpertMagicNumber(InpMagicNumber);
            modTrade.SetDeviationInPoints(InpMaxSlippage);
            modTrade.SetTypeFilling(GetBrokerFillingMode());

            if(modTrade.PositionModify(g_mpTrade.pos2Ticket, bePrice, g_mpTrade.tp2Price))
            {
               g_mpTrade.beMoved = true;
               Print("TP1 CONFIRMED: Position 2 moved to breakeven");
            }
         }

         SyncLegacyFromMultiPosition();
      }
   }

   if(g_mpTrade.tp1Hit && !g_mpTrade.tp2Hit)
   {
      bool pos2StillOpen = (!g_mpTrade.pos2Closed && g_mpTrade.pos2Ticket > 0 && PositionSelectByTicket(g_mpTrade.pos2Ticket));
      if(!pos2StillOpen)
      {
         g_mpTrade.pos2Closed = true;
         g_mpTrade.tp2Hit = true;
         Print("TP2 CONFIRMED: Position 2 no longer open");

         if(!g_mpTrade.pos3Closed && !g_mpTrade.trailMoved && g_mpTrade.pos3Ticket > 0 && PositionSelectByTicket(g_mpTrade.pos3Ticket))
         {
            double trailSL = NormalizeDouble(g_mpTrade.tp1Price, _Digits);

            CTrade modTrade;
            modTrade.SetExpertMagicNumber(InpMagicNumber);
            modTrade.SetDeviationInPoints(InpMaxSlippage);
            modTrade.SetTypeFilling(GetBrokerFillingMode());

            if(modTrade.PositionModify(g_mpTrade.pos3Ticket, trailSL, g_mpTrade.tp3Price))
            {
               g_mpTrade.trailMoved = true;
               Print("TP2 CONFIRMED: Position 3 SL trailed to TP1 level");
            }
         }

         SyncLegacyFromMultiPosition();
      }
   }

   if(g_mpTrade.tp1Hit && g_mpTrade.tp2Hit && !g_mpTrade.tp3Hit)
   {
      bool pos3StillOpen = (!g_mpTrade.pos3Closed && g_mpTrade.pos3Ticket > 0 && PositionSelectByTicket(g_mpTrade.pos3Ticket));
      if(!pos3StillOpen)
      {
         g_mpTrade.pos3Closed = true;
         g_mpTrade.tp3Hit = true;
         Print("TP3 CONFIRMED: Position 3 no longer open - basket complete");
         SyncLegacyFromMultiPosition();
      }
   }

   UpdateActiveTradeBox();
}

//+------------------------------------------------------------------+
//| Has Open Multi-Position                                          |
//+------------------------------------------------------------------+
bool HasOpenMultiPosition()
{
   if(!g_mpTrade.active) return false;

   if(!g_mpTrade.pos1Closed && g_mpTrade.pos1Ticket > 0 && PositionSelectByTicket(g_mpTrade.pos1Ticket))
      return true;
   if(!g_mpTrade.pos2Closed && g_mpTrade.pos2Ticket > 0 && PositionSelectByTicket(g_mpTrade.pos2Ticket))
      return true;
   if(!g_mpTrade.pos3Closed && g_mpTrade.pos3Ticket > 0 && PositionSelectByTicket(g_mpTrade.pos3Ticket))
      return true;

   return false;
}

//+------------------------------------------------------------------+
//| Calculate Multi-Position PnL                                     |
//+------------------------------------------------------------------+
double CalculateMultiPositionPnL()
{
   double totalPnL = 0.0;

   if(g_mpTrade.pos1Ticket > 0)
   {
      if(PositionSelectByTicket(g_mpTrade.pos1Ticket))
         totalPnL += PositionGetDouble(POSITION_PROFIT);
      else if(g_mpTrade.pos1Closed)
         totalPnL += GetClosedPositionRealizedPnL(g_mpTrade.pos1Id != 0 ? g_mpTrade.pos1Id : g_mpTrade.pos1Ticket);
   }

   if(g_mpTrade.pos2Ticket > 0)
   {
      if(PositionSelectByTicket(g_mpTrade.pos2Ticket))
         totalPnL += PositionGetDouble(POSITION_PROFIT);
      else if(g_mpTrade.pos2Closed)
         totalPnL += GetClosedPositionRealizedPnL(g_mpTrade.pos2Id != 0 ? g_mpTrade.pos2Id : g_mpTrade.pos2Ticket);
   }

   if(g_mpTrade.pos3Ticket > 0)
   {
      if(PositionSelectByTicket(g_mpTrade.pos3Ticket))
         totalPnL += PositionGetDouble(POSITION_PROFIT);
      else if(g_mpTrade.pos3Closed)
         totalPnL += GetClosedPositionRealizedPnL(g_mpTrade.pos3Id != 0 ? g_mpTrade.pos3Id : g_mpTrade.pos3Ticket);
   }

   return totalPnL;
}

//+------------------------------------------------------------------+
//| Close All Multi-Positions                                        |
//+------------------------------------------------------------------+
bool CloseTicketWithLog(CTrade &tradeObj, const ulong ticket, const string legName)
{
   if(ticket == 0)
      return true;

   if(!PositionSelectByTicket(ticket))
      return true;

   bool sent = tradeObj.PositionClose(ticket);

   if(!sent)
   {
      PrintFormat("Close failed: %s ticket=%I64u retcode=%d",
                  legName, ticket, tradeObj.ResultRetcode());
      return false;
   }

   PrintFormat("Close submitted: %s ticket=%I64u", legName, ticket);
   return true;
}

void CloseAllMultiPositions()
{
   if(!g_mpTrade.active) return;

   CTrade closeTrade;
   closeTrade.SetExpertMagicNumber(InpMagicNumber);
   closeTrade.SetDeviationInPoints(InpMaxSlippage);
   closeTrade.SetTypeFilling(GetBrokerFillingMode());

   CloseTicketWithLog(closeTrade, g_mpTrade.pos1Ticket, "pos1");
   CloseTicketWithLog(closeTrade, g_mpTrade.pos2Ticket, "pos2");
   CloseTicketWithLog(closeTrade, g_mpTrade.pos3Ticket, "pos3");

   Print("CloseAllMultiPositions: Close requests submitted for all positions");
}

//+------------------------------------------------------------------+
//| Sync Legacy From Multi-Position                                  |
//+------------------------------------------------------------------+
void SyncLegacyFromMultiPosition()
{
   if(!g_mpTrade.active)
   {
      ResetLegacyTradeState();
      return;
   }

   entryHit = true;
   isLong = g_mpTrade.isLong;
   entryPrice = g_mpTrade.entryPrice;
   slPrice = g_mpTrade.slPrice;
   tp1Price = g_mpTrade.tp1Price;
   tp2Price = g_mpTrade.tp2Price;
   tp3Price = g_mpTrade.tp3Price;
   entryTime = g_mpTrade.entryTime;
   tp1Hit = g_mpTrade.tp1Hit;
   tp2Hit = g_mpTrade.tp2Hit;
   tp3Hit = g_mpTrade.tp3Hit;
   breakevenMoved = g_mpTrade.beMoved;
   g_initialLots = g_mpTrade.lotPerPosition * 3;
   g_isConflictTrade = g_mpTrade.isConflictTrade;

   if(g_mpTrade.tp3Hit)
      g_tradePhase = 3;
   else if(g_mpTrade.tp2Hit)
      g_tradePhase = 2;
   else if(g_mpTrade.tp1Hit)
      g_tradePhase = 1;
   else
      g_tradePhase = 0;
}


//+------------------------------------------------------------------+
//| DRAWING FUNCTIONS                                                |
//+------------------------------------------------------------------+

void DrawZoneRect(string name, datetime t1, datetime t2, double pH, double pL, color fillC, ENUM_LINE_STYLE bStyle, color bCol)
{
   if(pH <= pL || t1 == 0 || t2 == 0) return;
   if(ObjectFind(0, name) < 0)
   {
      if(!ObjectCreate(0, name, OBJ_RECTANGLE, 0, t1, pH, t2, pL)) return;
      ObjectSetInteger(0, name, OBJPROP_WIDTH, 1);
      ObjectSetInteger(0, name, OBJPROP_FILL, true);
      ObjectSetInteger(0, name, OBJPROP_BACK, true);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   }
   ObjectSetInteger(0, name, OBJPROP_TIME, 0, (long)t1);
   ObjectSetDouble(0, name, OBJPROP_PRICE, 0, pH);
   ObjectSetInteger(0, name, OBJPROP_TIME, 1, (long)t2);
   ObjectSetDouble(0, name, OBJPROP_PRICE, 1, pL);
   ObjectSetInteger(0, name, OBJPROP_COLOR, bCol);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, fillC);
   ObjectSetInteger(0, name, OBJPROP_STYLE, bStyle);
   ObjectSetInteger(0, name, OBJPROP_ZORDER, ZONE_ZORDER);
}

void DrawZoneLabel(string name, datetime t, double price, string text, color col)
{
   if(t == 0 || price <= 0 || text == "") return;
   datetime tOff = t + (datetime)(PeriodSeconds(PERIOD_CURRENT)*2);
   if(ObjectFind(0, name) < 0)
   {
      if(!ObjectCreate(0, name, OBJ_TEXT, 0, tOff, price)) return;
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE, 7);
      ObjectSetInteger(0, name, OBJPROP_BACK, false);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   }
   ObjectSetInteger(0, name, OBJPROP_TIME, 0, (long)tOff);
   ObjectSetDouble(0, name, OBJPROP_PRICE, 0, price);
   ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetInteger(0, name, OBJPROP_COLOR, col);
   ObjectSetInteger(0, name, OBJPROP_ZORDER, ZONE_ZORDER + 1);
}

void DrawTrendLine(string name, datetime t1, double p1, datetime t2, double p2, color col, int width, ENUM_LINE_STYLE style, bool ray)
{
   if(ObjectFind(0, name) < 0)
   {
      if(!ObjectCreate(0, name, OBJ_TREND, 0, t1, p1, t2, p2)) return;
      ObjectSetInteger(0, name, OBJPROP_BACK, true);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   }
   ObjectSetInteger(0, name, OBJPROP_TIME, 0, (long)t1);
   ObjectSetDouble(0, name, OBJPROP_PRICE, 0, p1);
   ObjectSetInteger(0, name, OBJPROP_TIME, 1, (long)t2);
   ObjectSetDouble(0, name, OBJPROP_PRICE, 1, p2);
   ObjectSetInteger(0, name, OBJPROP_COLOR, col);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, width);
   ObjectSetInteger(0, name, OBJPROP_STYLE, style);
   ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT, ray);
}

void DrawTextObj(string name, datetime t, double price, string text, color col, int fontSize)
{
   if(ObjectFind(0, name) < 0)
   {
      if(!ObjectCreate(0, name, OBJ_TEXT, 0, t, price)) return;
      ObjectSetInteger(0, name, OBJPROP_BACK, true);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   }
   ObjectSetInteger(0, name, OBJPROP_TIME, 0, (long)t);
   ObjectSetDouble(0, name, OBJPROP_PRICE, 0, price);
   ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetInteger(0, name, OBJPROP_COLOR, col);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, fontSize);
}

void CleanupStaleByPrefix(string pfx, string &keepSet[])
{
   int total = ObjectsTotal(0);
   int ksz = ArraySize(keepSet);
   for(int i = total - 1; i >= 0; i--)
   {
      string nm = ObjectName(0, i);
      if(StringFind(nm, pfx) != 0) continue;
      bool keep = false;
      for(int k = 0; k < ksz; k++) if(keepSet[k] == nm) { keep = true; break; }
      if(!keep) ObjectDelete(0, nm);
   }
}

void CleanupAllObjects()
{
   string pfx[] = { prefix+"DZ_", prefix+"DZLBL_", prefix+"SZ_", prefix+"SZLBL_", prefix+"OBR_", prefix+"OBL_",
                    prefix+"FVGR_", prefix+"FVGL_", prefix+"MS_", prefix+"SR_", prefix+"FIB_", prefix+"LIQ_",
                    prefix+"PATXT_", prefix+"PAARR_", prefix+"TB_", prefix+"PNL_", prefix+"EMA_", prefix+"ENTRY",
                    prefix+"SL", prefix+"TP1", prefix+"TP2", prefix+"TP3", prefix+"LBL_",
                    prefix+"PLAN_", g_activeBoxPfx };
   int pfxSz = ArraySize(pfx);
   for(int p = 0; p < pfxSz; p++) ObjectsDeleteAll(0, pfx[p]);
   for(int i = 0; i < DASH_MAX_LINES; i++) ObjectDelete(0, prefix+"DASH_L"+IntegerToString(i));
   ObjectDelete(0, prefix+"DASH_BG");
   ObjectDelete(0, prefix+"DASH_BGINNER");
   ObjectDelete(0, prefix+"DASH_HDRBAR");
   g_lastDashLines = 0;
   g_dashInitialized = false;
   ChartRedraw(0);
}

//+------------------------------------------------------------------+
//| TRADE BOX DRAWING FUNCTIONS                                      |
//+------------------------------------------------------------------+

void DrawTradeSetupLines(bool goLong, double entry, double sl, double tp1, double tp2, double tp3, datetime startTime)
{
   if(startTime == 0) return;
   string names[5] = { prefix+"ENTRY", prefix+"SL", prefix+"TP1", prefix+"TP2", prefix+"TP3" };
   double prices[5] = { entry, sl, tp1, tp2, tp3 };
   color cols[5] = { clrWhite, clrRed, clrLime, clrAqua, clrMagenta };
   int wids[5] = { 2, 2, 1, 1, 1 };
   datetime endTime = startTime + (datetime)(PeriodSeconds(PERIOD_CURRENT) * 50);
   for(int i = 0; i < 5; i++)
   {
      if(prices[i] <= 0) { ObjectDelete(0, names[i]); continue; }
      DrawTrendLine(names[i], startTime, prices[i], endTime, prices[i], cols[i], wids[i], STYLE_DASH, false);
      ObjectSetInteger(0, names[i], OBJPROP_ZORDER, TRADE_BOX_ZORDER);
   }
   string lnames[5] = { prefix+"LBL_ENTRY", prefix+"LBL_SL", prefix+"LBL_TP1", prefix+"LBL_TP2", prefix+"LBL_TP3" };
   string ltexts[5] = { "ENTRY", "SL", "TP1(1:" + DoubleToString(InpRRMultTP1, 1) + ")", "TP2(1:" + DoubleToString(InpRRMultTP2, 1) + ")", "TP3(1:" + DoubleToString(InpRRMultTP3, 1) + ")" };
   for(int i = 0; i < 5; i++)
   {
      if(prices[i] <= 0) { ObjectDelete(0, lnames[i]); continue; }
      DrawTextObj(lnames[i], startTime, prices[i], ltexts[i], cols[i], 8);
      ObjectSetInteger(0, lnames[i], OBJPROP_ZORDER, DASH_TEXT_ZORDER);
   }
}

void DrawActiveTradeBox(bool goLong, double entry, double sl, double tp1, double tp2, double tp3, datetime startTime, int score, double lots)
{
   if(!InpShowTradeBoxes) return;
   if(startTime == 0 || entry <= 0 || sl <= 0 || tp1 <= 0) return;
   RemoveActiveTradeBox();
   datetime endTime = TimeCurrent() + (datetime)(PeriodSeconds(PERIOD_CURRENT) * 3);
   double bH = goLong ? tp3 : sl;
   double bL = goLong ? sl : tp3;
   if(bH <= bL) return;
   color bgC = goLong ? C'0,30,0' : C'30,0,0';
   color bdC = goLong ? clrLimeGreen : clrTomato;
   DrawZoneRect(g_activeBoxPfx + "BG", startTime, endTime, bH, bL, bgC, STYLE_SOLID, bdC);
   DrawTrendLine(g_activeBoxPfx + "ENT", startTime, entry, endTime, entry, clrWhite, 2, STYLE_SOLID, false);
   double slBT = goLong ? entry : sl, slBB = goLong ? sl : entry;
   if(slBT > slBB) DrawZoneRect(g_activeBoxPfx + "SL", startTime, endTime, slBT, slBB, C'60,0,0', STYLE_SOLID, clrRed);
   double t1BT = goLong ? tp2 : tp1, t1BB = goLong ? tp1 : tp2;
   if(t1BT > t1BB) DrawZoneRect(g_activeBoxPfx + "TP1", startTime, endTime, t1BT, t1BB, C'0,45,0', STYLE_SOLID, clrLime);
   double t2BT = goLong ? tp3 : tp2, t2BB = goLong ? tp2 : tp3;
   if(t2BT > t2BB) DrawZoneRect(g_activeBoxPfx + "TP2", startTime, endTime, t2BT, t2BB, C'0,60,0', STYLE_SOLID, clrAqua);
   DrawTextObj(g_activeBoxPfx + "ARR", startTime, entry, goLong ? "^ LONG" : "v SHORT", goLong ? clrLimeGreen : clrTomato, 10);
   DrawTextObj(g_activeBoxPfx + "INFO", startTime, tp1, "Score:" + IntegerToString(score) + " Lot:" + DoubleToString(lots, 2) + (goLong ? " L" : " S") + " MP", clrWhite, 8);
   DrawTextObj(g_activeBoxPfx + "TP1HIT", startTime, tp1, g_mpTrade.tp1Hit ? "[V] TP1" : "[ ] TP1", g_mpTrade.tp1Hit ? clrLime : clrGray, 8);
   DrawTextObj(g_activeBoxPfx + "TP2HIT", startTime, tp2, g_mpTrade.tp2Hit ? "[V] TP2" : "[ ] TP2", g_mpTrade.tp2Hit ? clrAqua : clrGray, 8);
}

void UpdateActiveTradeBox()
{
   if(!InpShowTradeBoxes || !entryHit) return;
   datetime newEnd = TimeCurrent() + (datetime)(PeriodSeconds(PERIOD_CURRENT) * 3);
   string ext[] = { g_activeBoxPfx+"BG", g_activeBoxPfx+"SL", g_activeBoxPfx+"TP1", g_activeBoxPfx+"TP2", g_activeBoxPfx+"ENT" };
   int extSz = ArraySize(ext);
   for(int i = 0; i < extSz; i++) if(ObjectFind(0, ext[i]) >= 0) ObjectSetInteger(0, ext[i], OBJPROP_TIME, 1, (long)newEnd);
   if(ObjectFind(0, g_activeBoxPfx + "TP1HIT") >= 0)
   {
      ObjectSetString(0, g_activeBoxPfx + "TP1HIT", OBJPROP_TEXT, g_mpTrade.tp1Hit ? "[V] TP1" : "[ ] TP1");
      ObjectSetInteger(0, g_activeBoxPfx + "TP1HIT", OBJPROP_COLOR, g_mpTrade.tp1Hit ? clrLime : clrGray);
   }
   if(ObjectFind(0, g_activeBoxPfx + "TP2HIT") >= 0)
   {
      ObjectSetString(0, g_activeBoxPfx + "TP2HIT", OBJPROP_TEXT, g_mpTrade.tp2Hit ? "[V] TP2" : "[ ] TP2");
      ObjectSetInteger(0, g_activeBoxPfx + "TP2HIT", OBJPROP_COLOR, g_mpTrade.tp2Hit ? clrAqua : clrGray);
   }
   if(g_mpTrade.active && (g_mpTrade.pos1Ticket > 0 || g_mpTrade.pos2Ticket > 0 || g_mpTrade.pos3Ticket > 0))
   {
      string pn = g_activeBoxPfx + "PNL";
      if(ObjectFind(0, pn) < 0)
      {
         ObjectCreate(0, pn, OBJ_TEXT, 0, entryTime, entryPrice);
         ObjectSetInteger(0, pn, OBJPROP_FONTSIZE, 9);
         ObjectSetInteger(0, pn, OBJPROP_SELECTABLE, false);
      }
      double totalPnL = CalculateMultiPositionPnL();
      string pnlStr = (totalPnL >= 0 ? "+" : "") + DoubleToString(totalPnL, 2);
      string posStatus = "";
      if(!g_mpTrade.pos1Closed) posStatus += "1";
      if(!g_mpTrade.pos2Closed) posStatus += "2";
      if(!g_mpTrade.pos3Closed) posStatus += "3";
      if(posStatus == "") posStatus = "ALL CLOSED";
      ObjectSetString(0, pn, OBJPROP_TEXT, "PnL:" + pnlStr + "  Open:" + posStatus + "  Phase:" + IntegerToString(g_tradePhase));
      ObjectSetInteger(0, pn, OBJPROP_COLOR, totalPnL >= 0 ? clrLimeGreen : clrRed);
      ObjectSetInteger(0, pn, OBJPROP_TIME, 0, (long)TimeCurrent());
      ObjectSetDouble(0, pn, OBJPROP_PRICE, 0, entryPrice);
   }
}

void DrawTradeBoxes()
{
   if(!InpShowTradeBoxes) return;
   string keep[], keepL[];
   ArrayResize(keep, 0); ArrayResize(keepL, 0);
   int sz = ArraySize(tradeBoxes);
   for(int i = 0; i < sz; i++)
   {
      if(tradeBoxes[i].entryTime == 0 || tradeBoxes[i].exitTime == 0) continue;
      bool win = (StringFind(tradeBoxes[i].result, "WIN") >= 0);
      color fc = win ? C'0,55,0' : C'55,0,0';
      color bc = win ? clrLimeGreen : clrRed;
      double hi = tradeBoxes[i].isLong ? MathMax(tradeBoxes[i].tp1, tradeBoxes[i].entry) : MathMax(tradeBoxes[i].sl, tradeBoxes[i].entry);
      double lo = tradeBoxes[i].isLong ? MathMin(tradeBoxes[i].sl, tradeBoxes[i].entry) : MathMin(tradeBoxes[i].tp1, tradeBoxes[i].entry);
      if(hi <= lo) continue;
      string nm = prefix + "TB_" + IntegerToString(i);
      string lnm = prefix + "TB_LBL_" + IntegerToString(i);
      DrawZoneRect(nm, tradeBoxes[i].entryTime, tradeBoxes[i].exitTime, hi, lo, fc, STYLE_SOLID, bc);
      int n = ArraySize(keep); ArrayResize(keep, n+1); keep[n] = nm;
      DrawTextObj(lnm, tradeBoxes[i].entryTime, hi, tradeBoxes[i].result + (tradeBoxes[i].isLong ? " L" : " S") + " S:" + IntegerToString(tradeBoxes[i].score), bc, 8);
      n = ArraySize(keepL); ArrayResize(keepL, n+1); keepL[n] = lnm;
   }
   CleanupStaleByPrefix(prefix + "TB_", keep);
   CleanupStaleByPrefix(prefix + "TB_LBL_", keepL);
}

void RemoveActiveTradeBox() { ObjectsDeleteAll(0, g_activeBoxPfx); }

void UpdateTradeLines(datetime curTime)
{
   if(!entryHit) return;
   string ls[] = { prefix+"ENTRY", prefix+"SL", prefix+"TP1", prefix+"TP2", prefix+"TP3" };
   int lsSz = ArraySize(ls);
   for(int i = 0; i < lsSz; i++) if(ObjectFind(0, ls[i]) >= 0) ObjectSetInteger(0, ls[i], OBJPROP_TIME, 1, (long)curTime);
}

//+------------------------------------------------------------------+
//| PLAN FUNCTIONS                                                   |
//+------------------------------------------------------------------+

void ResetTradePlan(PendingPlan &plan)
{
   plan.active = false; plan.isLong = false; plan.isConflict = false; plan.reactionConfirmed = false;
   plan.entryLine = 0.0; plan.sl = 0.0; plan.tp1 = 0.0; plan.tp2 = 0.0; plan.tp3 = 0.0; plan.lot = 0.0;
   plan.score = 0; plan.barsWaited = 0; plan.maxBarsWait = 0; plan.slDistATR = 0.0;
   plan.planTime = 0; plan.planBar = 0; plan.reactionTime = 0;
   plan.reactionWickHigh = 0.0; plan.reactionWickLow = 0.0;
   plan.planBarTime = 0; plan.lastConfirmBarTime = 0; plan.reactionBarTime = 0;
   plan.reactionHigh = 0.0; plan.reactionLow = 0.0; plan.invalidLevel = 0.0;
}

void ClearPlan()
{
   ResetTradePlan(g_plan);
   ObjectsDeleteAll(0, prefix + "PLAN_");
   SaveStateToFile();
}

void CancelPlan(string reason)
{
   Print("Plan cancelled: ", reason);
   ClearPlan();
}

bool CreateTradePlan(bool goLong, double lot, double refPx, double sl, double tp1, double tp2, double tp3, int score, bool isConflict, double slDistATR, double invalidationLevel)
{
   if(goLong && sl >= refPx) { Print("CreateTradePlan: LONG sl>=refPx, abort"); return false; }
   if(!goLong && sl <= refPx) { Print("CreateTradePlan: SHORT sl<=refPx, abort"); return false; }
   if(lot <= 0) { Print("CreateTradePlan: lot<=0, abort"); return false; }
   ResetTradePlan(g_plan);
   g_plan.active = true; g_plan.isLong = goLong; g_plan.entryLine = refPx; g_plan.sl = sl;
   g_plan.tp1 = tp1; g_plan.tp2 = tp2; g_plan.tp3 = tp3; g_plan.lot = lot; g_plan.score = score;
   g_plan.isConflict = isConflict; g_plan.planTime = TimeCurrent(); g_plan.planBarTime = iTime(_Symbol, PERIOD_CURRENT, 0);
   g_plan.planBar = g_plan.planBarTime; g_plan.maxBarsWait = InpPlanExpireBars; g_plan.barsWaited = 0;
   g_plan.slDistATR = slDistATR; g_plan.invalidLevel = invalidationLevel;
   Print("Trade plan created | ", (goLong ? "LONG" : "SHORT"), " entry=", DoubleToString(refPx, _Digits), " sl=", DoubleToString(sl, _Digits), " invalid=", DoubleToString(invalidationLevel, _Digits), " score=", score, " slDistATR=", DoubleToString(slDistATR, 4), " reactReq=", InpRequirePriceReaction ? "YES" : "NO");
   DrawPlanLines();
   return true;
}

void DrawPlanLines()
{
   if(!g_plan.active) return;
   datetime t0 = iTime(_Symbol, PERIOD_CURRENT, 0);
   datetime tEnd = t0 + (datetime)(PeriodSeconds(PERIOD_CURRENT) * 10);
   color entryCol = g_plan.reactionConfirmed ? clrSpringGreen : clrYellow;
   DrawTrendLine(prefix+"PLAN_ENTRY", t0, g_plan.entryLine, tEnd, g_plan.entryLine, entryCol, 1, STYLE_DASH, false);
   DrawTrendLine(prefix+"PLAN_SL", t0, g_plan.sl, tEnd, g_plan.sl, clrRed, 1, STYLE_DOT, false);
   DrawTrendLine(prefix+"PLAN_TP1", t0, g_plan.tp1, tEnd, g_plan.tp1, clrLime, 1, STYLE_DOT, false);
   ObjectSetInteger(0, prefix+"PLAN_ENTRY", OBJPROP_ZORDER, PLAN_LINE_ZORDER);
   ObjectSetInteger(0, prefix+"PLAN_SL", OBJPROP_ZORDER, PLAN_LINE_ZORDER);
   ObjectSetInteger(0, prefix+"PLAN_TP1", OBJPROP_ZORDER, PLAN_LINE_ZORDER);
   string lbl = prefix + "PLAN_REACT_LBL";
   string lblTxt = g_plan.reactionConfirmed ? (g_plan.isLong ? "OK BUY REACTION" : "OK SELL REACTION") : (g_plan.isLong ? "WAITING BUY REACT" : "WAITING SELL REACT");
   color lblCol = g_plan.reactionConfirmed ? clrSpringGreen : clrGold;
   DrawTextObj(lbl, t0, g_plan.entryLine, FitDash(lblTxt, 30), lblCol, 9);
   ObjectSetInteger(0, lbl, OBJPROP_ZORDER, DASH_TEXT_ZORDER);
   if(g_plan.invalidLevel > 0.0)
   {
      string invLbl = prefix + "PLAN_INV";
      DrawTrendLine(invLbl, t0, g_plan.invalidLevel, tEnd, g_plan.invalidLevel, clrOrangeRed, 1, STYLE_DOT, false);
      ObjectSetInteger(0, invLbl, OBJPROP_ZORDER, PLAN_LINE_ZORDER);
   }
}

//+------------------------------------------------------------------+
//| ENHANCED DASHBOARD - v5.1 FULL VERSION                           |
//| FIX v5.1: spreadPoints param now expressed in POINTS             |
//+------------------------------------------------------------------+
void DrawDashboard(double atr, double rsi, double adxValue,
                   double diPlus, double diMinus,
                   double emaFast, double emaSlow,
                   bool emaBullStack, bool emaBearStack,
                   bool emaLongBias, bool emaShortBias,
                   bool mtfBullish, bool mtfBearish,
                   bool htfConflict,
                   double volSMA, double currentVol, double spreadPoints)
{
   if(!InpShowDashboard) return;
   UpdatePerfStats();

   datetime now = TimeCurrent();
   if(now - g_lastDashDraw < InpDashRefreshSec && g_dashInitialized) return;
   g_lastDashDraw = now;

   double equity   = AccountInfoDouble(ACCOUNT_EQUITY);
   double balance  = AccountInfoDouble(ACCOUNT_BALANCE);
   double floatPnL = equity - balance;
   double dailyPnL = equity - g_dailyStartEquity;
   double ddPct    = (g_peakEquity > 0) ? (g_peakEquity - equity) / g_peakEquity * 100.0 : 0.0;
   double overallPct = (g_initialDeposit > 0) ? (equity - g_initialDeposit) / g_initialDeposit * 100.0 : 0.0;

   string lines[DASH_MAX_LINES];
   color  lcolors[DASH_MAX_LINES];
   int    lcount = 0;

   color hdrC  = C'150,200,255';
   color valC  = C'220,230,255';
   color subC  = C'100,160,220';
   color sepC  = C'60,80,120';
   color warnC = C'255,200,80';
   color goodC = C'100,240,140';
   color badC  = C'255,100,100';
   color neuC  = C'180,200,230';
   color titC  = C'255,230,50';

   string sep54 = "======================================================";
   string sep40 = "----------------------------------------";

   lines[lcount] = "  S&D SNIPER EA v5.1  |  " + _Symbol + "  |  " + EnumToString(Period()) + "  |  MULTI-POS";
   lcolors[lcount] = titC; lcount++;
   lines[lcount] = sep54; lcolors[lcount] = sepC; lcount++;

   lines[lcount] = "  ACCOUNT"; lcolors[lcount] = hdrC; lcount++;
   lines[lcount] = "  Balance  : " + FWR(DoubleToString(balance, 2), 12) + "   Equity : " + FWR(DoubleToString(equity, 2), 12);
   lcolors[lcount] = valC; lcount++;

   color fpC = (floatPnL >= 0) ? goodC : badC;
   lines[lcount] = "  Float PnL: " + FWR(FmtPnL(floatPnL, 2), 12) + "   Daily  : " + FWR(FmtPnL(dailyPnL, 2), 12);
   lcolors[lcount] = fpC; lcount++;

   color ddC = (ddPct > 5.0) ? badC : (ddPct > 2.0) ? warnC : goodC;
   lines[lcount] = "  DD       : " + FWR(DoubleToString(ddPct, 2) + "%", 8) + "  Overall : " + FWR(FmtPnL(overallPct, 2) + "%", 8);
   lcolors[lcount] = ddC; lcount++;
   lines[lcount] = sep40; lcolors[lcount] = sepC; lcount++;

   lines[lcount] = "  MARKET"; lcolors[lcount] = hdrC; lcount++;
   lines[lcount] = "  ATR(" + IntegerToString(InpATRPeriod) + ")  : " + FWR(DoubleToString(atr, _Digits), 10) + "  Spread : " + FWR(DoubleToString(spreadPoints, 1) + "p", 8);
   lcolors[lcount] = (spreadPoints > InpMaxSpread * 0.7) ? warnC : valC; lcount++;

   lines[lcount] = "  RSI(" + IntegerToString(InpRSIPeriod) + ")  : " + FWR(DoubleToString(rsi, 1), 6) + "  ADX : " + FWR(DoubleToString(adxValue, 1), 6) + "  DI+:" + FWR(DoubleToString(diPlus, 1), 5) + " DI-:" + FWR(DoubleToString(diMinus, 1), 5);
   lcolors[lcount] = (adxValue > InpADXThreshold) ? goodC : neuC; lcount++;

   string volStr = (volSMA > 0) ? "  Vol     : " + FWR(DoubleToString(currentVol, 0), 7) + "  SMA: " + FWR(DoubleToString(volSMA, 0), 7) + "  Ratio: " + FWR(DoubleToString(volSMA > 0 ? currentVol/volSMA : 0, 2), 5) : "  Vol     : n/a";
   lines[lcount] = volStr;
   lcolors[lcount] = (currentVol > volSMA * 1.2) ? goodC : neuC; lcount++;
   lines[lcount] = sep40; lcolors[lcount] = sepC; lcount++;

   lines[lcount] = "  EMA STACK"; lcolors[lcount] = hdrC; lcount++;
   lines[lcount] = "  Fast(" + IntegerToString(InpEMAFast) + "): " + FWR(DoubleToString(emaFast, _Digits), 12) + "  Slow(" + IntegerToString(InpEMASlow) + "): " + FWR(DoubleToString(emaSlow, _Digits), 12);
   lcolors[lcount] = valC; lcount++;

   color stkC = emaBullStack ? goodC : emaBearStack ? badC : neuC;
   string stkStr = emaBullStack ? "BULL STACK" : emaBearStack ? "BEAR STACK" : "MIXED";
   lines[lcount] = "  Stack  : " + FW(stkStr, 12) + "  LongBias:" + BC(emaLongBias) + "  ShortBias:" + BC(emaShortBias);
   lcolors[lcount] = stkC; lcount++;
   lines[lcount] = sep40; lcolors[lcount] = sepC; lcount++;

   lines[lcount] = "  HTF BIAS  [" + EnumToString(InpHTF) + "]"; lcolors[lcount] = hdrC; lcount++;
   color htfC = mtfBullish ? goodC : mtfBearish ? badC : neuC;
   string htfStr = mtfBullish ? "BULLISH" : mtfBearish ? "BEARISH" : "NEUTRAL";
   lines[lcount] = "  HTF Bias : " + FW(htfStr, 10) + "  Conflict: " + BC(htfConflict);
   lcolors[lcount] = htfConflict ? warnC : htfC; lcount++;
   lines[lcount] = sep40; lcolors[lcount] = sepC; lcount++;

   lines[lcount] = "  ZONES"; lcolors[lcount] = hdrC; lcount++;
   int dActive = CountActiveZones(true);
   int sActive = CountActiveZones(false);
   lines[lcount] = "  Demand Active: " + FWR(IntegerToString(dActive), 3) + "  Supply Active: " + FWR(IntegerToString(sActive), 3);
   lcolors[lcount] = valC; lcount++;
   lines[lcount] = "  Best D-Quality: " + FWR(DoubleToString(GetBestZoneQuality(true), 1), 6) + "  Best S-Quality: " + FWR(DoubleToString(GetBestZoneQuality(false), 1), 6);
   lcolors[lcount] = valC; lcount++;
   lines[lcount] = sep40; lcolors[lcount] = sepC; lcount++;

   lines[lcount] = "  MARKET STRUCTURE"; lcolors[lcount] = hdrC; lcount++;
   color msC = ms.bullStructure ? goodC : badC;
   lines[lcount] = "  Structure: " + FW(ms.bullStructure ? "BULLISH" : "BEARISH", 10) + "  BOS: " + BC(ms.bosDetected) + "  CHoCH: " + BC(ms.chochDetected);
   lcolors[lcount] = msC; lcount++;
   lines[lcount] = sep40; lcolors[lcount] = sepC; lcount++;

   lines[lcount] = "  SUPPORT & RESISTANCE"; lcolors[lcount] = hdrC; lcount++;
   lines[lcount] = "  Supp: " + FWR(DoubleToString(g_srState.supportLevel, _Digits), 10) + "  Res: " + FWR(DoubleToString(g_srState.resistanceLevel, _Digits), 10);
   lcolors[lcount] = neuC; lcount++;
   lines[lcount] = sep40; lcolors[lcount] = sepC; lcount++;

   lines[lcount] = "  SNIPER CONFLUENCE"; lcolors[lcount] = hdrC; lcount++;
   int maxScore = InpTier1Weight * 4 + InpTier2Weight * 3 + InpTier3Weight * 3;
   string longLabel  = GetQualityLabel(lastSniperLong.totalScore, maxScore);
   string shortLabel = GetQualityLabel(lastSniperShort.totalScore, maxScore);
   lines[lcount] = "  LONG  Score : " + ScoreBar(lastSniperLong.totalScore, maxScore) + " " + longLabel;
   lcolors[lcount] = (lastSniperLong.totalScore >= InpMinSniperScore) ? goodC : neuC; lcount++;
   lines[lcount] = "  SHORT Score : " + ScoreBar(lastSniperShort.totalScore, maxScore) + " " + shortLabel;
   lcolors[lcount] = (lastSniperShort.totalScore >= InpMinSniperScore) ? badC : neuC; lcount++;
   lines[lcount] = "  LONG  T1:" + IntegerToString(lastSniperLong.tier1Count) + " T2:" + IntegerToString(lastSniperLong.tier2Count) + " T3:" + IntegerToString(lastSniperLong.tier3Count) + "  HTF:" + BC(lastSniperLong.t1_HTF) + " Zone:" + BC(lastSniperLong.t1_Zone) + " OB:" + BC(lastSniperLong.t1_OB) + " MS:" + BC(lastSniperLong.t1_MS);
   lcolors[lcount] = neuC; lcount++;
   lines[lcount] = "  SHORT T1:" + IntegerToString(lastSniperShort.tier1Count) + " T2:" + IntegerToString(lastSniperShort.tier2Count) + " T3:" + IntegerToString(lastSniperShort.tier3Count) + "  HTF:" + BC(lastSniperShort.t1_HTF) + " Zone:" + BC(lastSniperShort.t1_Zone) + " OB:" + BC(lastSniperShort.t1_OB) + " MS:" + BC(lastSniperShort.t1_MS);
   lcolors[lcount] = neuC; lcount++;
   lines[lcount] = sep40; lcolors[lcount] = sepC; lcount++;

   lines[lcount] = "  OPEN POSITION"; lcolors[lcount] = hdrC; lcount++;
   if(g_mpTrade.active)
   {
      color posC = goodC;
      lines[lcount] = "  Mode     : MULTI-POSITION (3 positions)";
      lcolors[lcount] = posC; lcount++;
      lines[lcount] = "  Tickets  : " + IntegerToString((int)g_mpTrade.pos1Ticket) + ", " +
                        IntegerToString((int)g_mpTrade.pos2Ticket) + ", " +
                        IntegerToString((int)g_mpTrade.pos3Ticket);
      lcolors[lcount] = neuC; lcount++;
      lines[lcount] = "  Phase    : " + IntegerToString(g_tradePhase) + "  TP1:" + BC(g_mpTrade.tp1Hit) +
         " TP2:" + BC(g_mpTrade.tp2Hit) + " TP3:" + BC(g_mpTrade.tp3Hit) +
         "  BE:" + BC(g_mpTrade.beMoved);
      lcolors[lcount] = neuC; lcount++;
      lines[lcount] = "  Lot/Pos  : " + DoubleToString(g_mpTrade.lotPerPosition, 2) +
         "  Total    : " + DoubleToString(g_mpTrade.lotPerPosition * 3, 2);
      lcolors[lcount] = neuC; lcount++;
   }
   else
   {
      lines[lcount] = "  No open position";
      lcolors[lcount] = neuC; lcount++;
   }
   lines[lcount] = sep40; lcolors[lcount] = sepC; lcount++;

   lines[lcount] = "  PENDING PLAN"; lcolors[lcount] = hdrC; lcount++;
   if(g_plan.active)
   {
      string planDir = g_plan.isLong ? "LONG" : "SHORT";
      color  planC   = g_plan.isLong ? goodC : badC;

      bool isStale = IsPlanStale(g_lastATR);
      if(isStale)
         planC = clrRed;

      lines[lcount] = "  Plan: " + FW(planDir, 7) + "  Score:" + FWR(IntegerToString(g_plan.score), 3) + "  Entry:" + FWR(DoubleToString(g_plan.entryLine, _Digits), 12);
      lcolors[lcount] = planC; lcount++;
      lines[lcount] = "  SL  : " + FWR(DoubleToString(g_plan.sl, _Digits), 12) + "  Lot : " + FWR(DoubleToString(g_plan.lot, 2), 6);
      lcolors[lcount] = isStale ? clrRed : neuC; lcount++;
      lines[lcount] = "  TP1 : " + FWR(DoubleToString(g_plan.tp1, _Digits), 12) + "  TP2 : " + FWR(DoubleToString(g_plan.tp2, _Digits), 12);
      lcolors[lcount] = neuC; lcount++;
      lines[lcount] = "  TP3 : " + FWR(DoubleToString(g_plan.tp3, _Digits), 12);
      lcolors[lcount] = neuC; lcount++;
      lines[lcount] = "  Bars Waited: " + IntegerToString(g_plan.barsWaited) + " / " + IntegerToString(g_plan.maxBarsWait) + "  Confirmed: " + BC(g_plan.reactionConfirmed);
      lcolors[lcount] = neuC; lcount++;

      if(isStale)
      {
         lines[lcount] = "  *** PLAN STALE - WILL BE CANCELLED ***";
         lcolors[lcount] = clrRed;
         lcount++;
      }
   }
   else
   {
      lines[lcount] = "  No pending plan";
      lcolors[lcount] = neuC; lcount++;
   }
   lines[lcount] = sep40; lcolors[lcount] = sepC; lcount++;

   lines[lcount] = "  PERFORMANCE"; lcolors[lcount] = hdrC; lcount++;
   lines[lcount] = "  Trades: " + FWR(IntegerToString(g_perf.totalTrades), 5) + "  W: " + FWR(IntegerToString(g_perf.winTrades), 4) + "  L: " + FWR(IntegerToString(g_perf.lossTrades), 4) + "  BE: "+ FWR(IntegerToString(g_perf.beTrades), 3);
   lcolors[lcount] = valC; lcount++;
   lines[lcount] = "  WinRate: " + WinRateBar(g_perf.winRate);
   lcolors[lcount] = (g_perf.winRate >= 55) ? goodC : (g_perf.winRate >= 40) ? warnC : badC; lcount++;
   lines[lcount] = "  PF: " + FWR(DoubleToString(g_perf.profitFactor, 2), 6) + "  Expect: " + FWR(FmtPnL(g_perf.expectancy, 2), 8) + "  TotalPnL: " + FWR(FmtPnL(g_perf.totalPnL, 2), 10);
   lcolors[lcount] = (g_perf.totalPnL >= 0) ? goodC : badC; lcount++;
   lines[lcount] = "  AvgW: " + FWR(DoubleToString(g_perf.avgWin, 2), 8) + "  AvgL: " + FWR(DoubleToString(g_perf.avgLoss, 2), 8) + "  MaxDD: " + FWR(DoubleToString(g_perf.maxDD, 2) + "%", 7);
   lcolors[lcount] = (g_perf.maxDD > 10) ? badC : neuC; lcount++;
   lines[lcount] = "  Consec W: " + FWR(IntegerToString(consWins), 3) + "  Consec L: " + FWR(IntegerToString(consLosses), 3) + "  Today: W" + IntegerToString(g_perf.todayWins) + "/T" + IntegerToString(g_perf.todayTrades);
   lcolors[lcount] = neuC; lcount++;
   lines[lcount] = sep40; lcolors[lcount] = sepC; lcount++;

   lines[lcount] = "  STATUS"; lcolors[lcount] = hdrC; lcount++;
   bool inSession = IsTradingSession();
   lines[lcount] = "  Session  : " + FW(inSession ? "ACTIVE" : "CLOSED", 8) + "  Paused: " + BC(tradingPaused) + "  Conflict: " + BC(g_htfConflict);
   lcolors[lcount] = inSession ? goodC : warnC; lcount++;

   double dailyLossUsed = (g_dailyStartEquity > 0) ? (g_dailyStartEquity - equity) / g_dailyStartEquity * 100.0 : 0.0;
   if(dailyLossUsed < 0) dailyLossUsed = 0;
   lines[lcount] = "  DailyLoss: " + FWR(DoubleToString(dailyLossUsed, 2) + "%", 7) + " / " + FWR(DoubleToString(InpMaxDailyLossPct, 1) + "%", 6) + "  KillDD: " + FWR(DoubleToString(InpMaxOverallDDPct, 1) + "%", 6);
   lcolors[lcount] = (dailyLossUsed > InpMaxDailyLossPct * 0.75) ? warnC : neuC; lcount++;
   lines[lcount] = "  ConsLoss: " + FWR(IntegerToString(consLosses), 3) + " / " + FWR(IntegerToString(InpConsLossLimit), 3) + "  Risk%: " + FWR(DoubleToString(InpRiskPct, 2) + "%", 6);
   lcolors[lcount] = (consLosses >= InpConsLossLimit-1) ? warnC : neuC; lcount++;

   string spreadStatus = (spreadPoints > InpMaxSpread) ? "SPREAD HIGH!" : "OK";
   lines[lcount] = "  Spread   : " + FWR(DoubleToString(spreadPoints, 1), 6) + " / " + FWR(IntegerToString(InpMaxSpread), 4) + "  Status: " + FW(spreadStatus, 14);
   lcolors[lcount] = (spreadPoints > InpMaxSpread) ? badC : goodC; lcount++;
   lines[lcount] = sep40; lcolors[lcount] = sepC; lcount++;

   string scalperStatus = g_isScalperActive ? "ACTIVE" : "OFF";
   string goldModeStatus = (g_isScalperActive && !InpForceScalperMode) ? "YES" : "NO";
   lines[lcount] = "  Scalper  : " + FW(scalperStatus, 10) + "  Gold Mode: " + FW(goldModeStatus, 3);
   lcolors[lcount] = g_isScalperActive ? goodC : neuC; lcount++;
   lines[lcount] = sep40; lcolors[lcount] = sepC; lcount++;

   if(TimeCurrent() - g_lastToastTime < 3 && g_toastMessage != "")
   {
      lines[lcount] = "  > " + g_toastMessage;
      lcolors[lcount] = g_toastColor;
      lcount++;
   }

   lines[lcount] = "  Updated: " + TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS) + "  Magic: " + IntegerToString((int)InpMagicNumber);
   lcolors[lcount] = subC; lcount++;

   int lineH   = DASH_LINE_H;
   int panelH  = lcount * lineH + 10;
   int panelW  = DASH_WIDTH;

   string bgName = prefix + "DASH_BG";
   if(ObjectFind(0, bgName) < 0)
   {
      ObjectCreate(0, bgName, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, bgName, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(0, bgName, OBJPROP_CORNER,      CORNER_LEFT_UPPER);
      ObjectSetInteger(0, bgName, OBJPROP_BACK,        false);
      ObjectSetInteger(0, bgName, OBJPROP_SELECTABLE,  false);
   }
   ObjectSetInteger(0, bgName, OBJPROP_XDISTANCE, DASH_X - 4);
   ObjectSetInteger(0, bgName, OBJPROP_YDISTANCE, DASH_Y - 4);
   ObjectSetInteger(0, bgName, OBJPROP_XSIZE,     panelW + 8);
   ObjectSetInteger(0, bgName, OBJPROP_YSIZE,     panelH + 8);
   ObjectSetInteger(0, bgName, OBJPROP_BGCOLOR,   C'8,12,24');
   ObjectSetInteger(0, bgName, OBJPROP_COLOR,     C'50,70,110');
   ObjectSetInteger(0, bgName, OBJPROP_ZORDER,    DASH_BG_ZORDER);

   string inName = prefix + "DASH_BGINNER";
   if(ObjectFind(0, inName) < 0)
   {
      ObjectCreate(0, inName, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, inName, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(0, inName, OBJPROP_CORNER,      CORNER_LEFT_UPPER);
      ObjectSetInteger(0, inName, OBJPROP_BACK,        false);
      ObjectSetInteger(0, inName, OBJPROP_SELECTABLE,  false);
   }
   ObjectSetInteger(0, inName, OBJPROP_XDISTANCE, DASH_X);
   ObjectSetInteger(0, inName, OBJPROP_YDISTANCE, DASH_Y);
   ObjectSetInteger(0, inName, OBJPROP_XSIZE,     panelW);
   ObjectSetInteger(0, inName, OBJPROP_YSIZE,     panelH);
   ObjectSetInteger(0, inName, OBJPROP_BGCOLOR,   C'10,15,28');
   ObjectSetInteger(0, inName, OBJPROP_COLOR,     C'30,45,80');
   ObjectSetInteger(0, inName, OBJPROP_ZORDER,    DASH_INNER_ZORDER);

   string hdName = prefix + "DASH_HDRBAR";
   if(ObjectFind(0, hdName) < 0)
   {
      ObjectCreate(0, hdName, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, hdName, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(0, hdName, OBJPROP_CORNER,      CORNER_LEFT_UPPER);
      ObjectSetInteger(0, hdName, OBJPROP_BACK,        false);
      ObjectSetInteger(0, hdName, OBJPROP_SELECTABLE,  false);
   }
   ObjectSetInteger(0, hdName, OBJPROP_XDISTANCE, DASH_X);
   ObjectSetInteger(0, hdName, OBJPROP_YDISTANCE, DASH_Y);
   ObjectSetInteger(0, hdName, OBJPROP_XSIZE,     panelW);
   ObjectSetInteger(0, hdName, OBJPROP_YSIZE,     lineH + 4);
   ObjectSetInteger(0, hdName, OBJPROP_BGCOLOR,   C'15,30,65');
   ObjectSetInteger(0, hdName, OBJPROP_COLOR,     C'40,80,160');
   ObjectSetInteger(0, hdName, OBJPROP_ZORDER,    DASH_HDR_ZORDER);

   bool countChanged = (lcount != g_lastDashLines);
   for(int i = 0; i < lcount; i++)
   {
      string lname = prefix + "DASH_L" + IntegerToString(i);
      if(ObjectFind(0, lname) < 0 || countChanged)
      {
         ObjectDelete(0, lname);
         ObjectCreate(0, lname, OBJ_LABEL, 0, 0, 0);
         ObjectSetString (0, lname, OBJPROP_FONT,       DASH_FONT);
         ObjectSetInteger(0, lname, OBJPROP_FONTSIZE,   DASH_FONT_SZ);
         ObjectSetInteger(0, lname, OBJPROP_CORNER,     CORNER_LEFT_UPPER);
         ObjectSetInteger(0, lname, OBJPROP_BACK,       false);
         ObjectSetInteger(0, lname, OBJPROP_SELECTABLE, false);
      }
      ObjectSetString (0, lname, OBJPROP_TEXT,      FitDash(lines[i], 90));
      ObjectSetInteger(0, lname, OBJPROP_COLOR,     lcolors[i]);
      ObjectSetInteger(0, lname, OBJPROP_XDISTANCE, DASH_X + 4);
      ObjectSetInteger(0, lname, OBJPROP_YDISTANCE, DASH_Y + 5 + i * lineH);
      ObjectSetInteger(0, lname, OBJPROP_ZORDER,    DASH_TEXT_ZORDER);
   }

   if(countChanged && lcount < g_lastDashLines)
   {
      for(int i = lcount; i < g_lastDashLines; i++)
      {
         string lname = prefix + "DASH_L" + IntegerToString(i);
         ObjectDelete(0, lname);
      }
   }

   g_lastDashLines   = lcount;
   g_lastDashPanelH  = panelH;
   g_dashInitialized = true;
}


//+------------------------------------------------------------------+
//| DRAW EMA LINES                                                   |
//+------------------------------------------------------------------+
void DrawEMALines(double emaFast, double emaSlow, double emaTrend)
{
   if(!InpShowEMA) return;

   datetime t0 = iTime(_Symbol, PERIOD_CURRENT, 0);
   if(t0 == 0) return;

   datetime tStart = t0 - (datetime)(PeriodSeconds(PERIOD_CURRENT) * 30);
   datetime tEnd = t0 + (datetime)(PeriodSeconds(PERIOD_CURRENT) * 50);
   datetime tLabel = t0 + (datetime)(PeriodSeconds(PERIOD_CURRENT) * 2);

   if(InpShowEMAFast && emaFast > 0)
   {
      string nameFast = prefix + "EMA_FAST";
      DrawTrendLine(nameFast, tStart, emaFast, tEnd, emaFast, clrDodgerBlue, 1, STYLE_SOLID, true);
      ObjectSetInteger(0, nameFast, OBJPROP_ZORDER, EMA_LINE_ZORDER);

      string lblFast = prefix + "EMA_FAST_LBL";
      DrawTextObj(lblFast, tLabel, emaFast, "EMA" + IntegerToString(InpEMAFast), clrDodgerBlue, 7);
      ObjectSetInteger(0, lblFast, OBJPROP_ZORDER, DASH_TEXT_ZORDER);
   }

   if(InpShowEMASlow && emaSlow > 0)
   {
      string nameSlow = prefix + "EMA_SLOW";
      DrawTrendLine(nameSlow, tStart, emaSlow, tEnd, emaSlow, clrOrangeRed, 1, STYLE_SOLID, true);
      ObjectSetInteger(0, nameSlow, OBJPROP_ZORDER, EMA_LINE_ZORDER);

      string lblSlow = prefix + "EMA_SLOW_LBL";
      DrawTextObj(lblSlow, tLabel, emaSlow, "EMA" + IntegerToString(InpEMASlow), clrOrangeRed, 7);
      ObjectSetInteger(0, lblSlow, OBJPROP_ZORDER, DASH_TEXT_ZORDER);
   }

   if(InpShowEMATrend && emaTrend > 0)
   {
      string nameTrend = prefix + "EMA_TREND";
      DrawTrendLine(nameTrend, tStart, emaTrend, tEnd, emaTrend, clrGold, 1, STYLE_DOT, true);
      ObjectSetInteger(0, nameTrend, OBJPROP_ZORDER, EMA_LINE_ZORDER);

      string lblTrend = prefix + "EMA_TREND_LBL";
      DrawTextObj(lblTrend, tLabel, emaTrend, "EMA" + IntegerToString(InpEMATrend), clrGold, 7);
      ObjectSetInteger(0, lblTrend, OBJPROP_ZORDER, DASH_TEXT_ZORDER);
   }
}

//+------------------------------------------------------------------+
//| DRAW ZONES                                                       |
//+------------------------------------------------------------------+
void DrawZones()
{
   if(!InpShowZones) return;
   datetime t0 = iTime(_Symbol, PERIOD_CURRENT, 0);
   if(t0 == 0) return;
   datetime tEnd = t0 + PeriodSeconds(PERIOD_CURRENT) * 25;
   string keepDZ[], keepDZL[], keepSZ[], keepSZL[];
   ArrayResize(keepDZ, 0); ArrayResize(keepDZL, 0); ArrayResize(keepSZ, 0); ArrayResize(keepSZL, 0);
   int dSz = ArraySize(demandZones);
   int dDrawn = 0;
   for(int i = 0; i < dSz && dDrawn < 5; i++)
   {
      if(!demandZones[i].active || demandZones[i].mitigated) continue;
      if(demandZones[i].top <= demandZones[i].bottom) continue;
      if(demandZones[i].top - demandZones[i].bottom < g_lastATR * 0.3) continue;
      bool isApp = (g_inDemandApproach && g_approachDemandIdx == i);
      color zC = isApp ? C'0,110,30' : (demandZones[i].fresh ? C'0,70,0' : C'0,45,0');
      color bC = isApp ? clrSpringGreen : clrLimeGreen;
      string nm = prefix + "DZ_" + IntegerToString(demandZones[i].id);
      string lbl = prefix + "DZLBL_" + IntegerToString(demandZones[i].id);
      DrawZoneRect(nm, demandZones[i].startTime, tEnd, demandZones[i].top, demandZones[i].bottom, zC, STYLE_SOLID, bC);
      int n = ArraySize(keepDZ); ArrayResize(keepDZ, n+1); keepDZ[n] = nm;
      DrawZoneLabel(lbl, demandZones[i].startTime, demandZones[i].top, "D" + (demandZones[i].fresh ? "*" : "") + " Q:" + IntegerToString((int)demandZones[i].quality), bC);
      n = ArraySize(keepDZL); ArrayResize(keepDZL, n+1); keepDZL[n] = lbl;
      dDrawn++;
   }
   int sSz = ArraySize(supplyZones);
   int sDrawn = 0;
   for(int i = 0; i < sSz && sDrawn < 5; i++)
   {
      if(!supplyZones[i].active || supplyZones[i].mitigated) continue;
      if(supplyZones[i].top <= supplyZones[i].bottom) continue;
      if(supplyZones[i].top - supplyZones[i].bottom < g_lastATR * 0.3) continue;
      bool isApp = (g_inSupplyApproach && g_approachSupplyIdx == i);
      color zC = isApp ? C'110,20,0' : (supplyZones[i].fresh ? C'75,0,0' : C'48,0,0');
      color bC = isApp ? clrOrangeRed : clrTomato;
      string nm = prefix + "SZ_" + IntegerToString(supplyZones[i].id);
      string lbl = prefix + "SZLBL_" + IntegerToString(supplyZones[i].id);
      DrawZoneRect(nm, supplyZones[i].startTime, tEnd, supplyZones[i].top, supplyZones[i].bottom, zC, STYLE_SOLID, bC);
      int n = ArraySize(keepSZ); ArrayResize(keepSZ, n+1); keepSZ[n] = nm;
      DrawZoneLabel(lbl, supplyZones[i].startTime, supplyZones[i].top, "S" + (supplyZones[i].fresh ? "*" : "") + " Q:" + IntegerToString((int)supplyZones[i].quality), bC);
      n = ArraySize(keepSZL); ArrayResize(keepSZL, n+1); keepSZL[n] = lbl;
      sDrawn++;
   }
   CleanupStaleByPrefix(prefix + "DZ_", keepDZ);
   CleanupStaleByPrefix(prefix + "DZLBL_", keepDZL);
   CleanupStaleByPrefix(prefix + "SZ_", keepSZ);
   CleanupStaleByPrefix(prefix + "SZLBL_", keepSZL);
}

//+------------------------------------------------------------------+
//| DRAW ORDER BLOCKS                                                |
//+------------------------------------------------------------------+
void DrawOrderBlocks()
{
   if(!InpShowOBs) return;
   datetime t0 = iTime(_Symbol, PERIOD_CURRENT, 0);
   if(t0 == 0) return;
   datetime tEnd = t0 + PeriodSeconds(PERIOD_CURRENT) * 15;
   string keep[], keepL[];
   ArrayResize(keep, 0); ArrayResize(keepL, 0);
   int sz = ArraySize(orderBlocks);
   int drawn = 0;
   for(int i = 0; i < sz && drawn < 4; i++)
   {
      if(orderBlocks[i].mitigated || orderBlocks[i].top <= orderBlocks[i].bottom) continue;
      int age = iBarShift(_Symbol, PERIOD_CURRENT, orderBlocks[i].time, false);
      if(age > 40) continue;
      color c = orderBlocks[i].isBullish ? C'0,55,75' : C'75,28,0';
      color b = orderBlocks[i].isBullish ? clrDeepSkyBlue : clrDarkOrange;
      string nm = prefix + "OBR_" + IntegerToString(i);
      string lnm = prefix + "OBL_" + IntegerToString(i);
      DrawZoneRect(nm, orderBlocks[i].time, tEnd, orderBlocks[i].top, orderBlocks[i].bottom, c, STYLE_DASH, b);
      int n = ArraySize(keep); ArrayResize(keep, n+1); keep[n] = nm;
      DrawZoneLabel(lnm, orderBlocks[i].time, orderBlocks[i].top, orderBlocks[i].isBullish ? "Bull OB" : "Bear OB", b);
      n = ArraySize(keepL); ArrayResize(keepL, n+1); keepL[n] = lnm;
      drawn++;
   }
   CleanupStaleByPrefix(prefix + "OBR_", keep);
   CleanupStaleByPrefix(prefix + "OBL_", keepL);
}

//+------------------------------------------------------------------+
//| DRAW FVG                                                         |
//+------------------------------------------------------------------+
void DrawFVG()
{
   if(!InpShowFVG) return;
   datetime t0 = iTime(_Symbol, PERIOD_CURRENT, 0);
   if(t0 == 0) return;
   datetime tEnd = t0 + PeriodSeconds(PERIOD_CURRENT) * 15;
   string keep[], keepL[];
   ArrayResize(keep, 0); ArrayResize(keepL, 0);
   int sz = ArraySize(fvgZones);
   int drawn = 0;
   for(int i = 0; i < sz && drawn < 3; i++)
   {
      if(fvgZones[i].filled || fvgZones[i].top <= fvgZones[i].bottom) continue;
      int age = iBarShift(_Symbol, PERIOD_CURRENT, fvgZones[i].time, false);
      if(age > 35) continue;
      color c = fvgZones[i].isBullish ? C'0,35,55' : C'55,18,0';
      color b = fvgZones[i].isBullish ? clrCadetBlue : clrSienna;
      string nm = prefix + "FVGR_" + IntegerToString(i);
      string lnm = prefix + "FVGL_" + IntegerToString(i);
      DrawZoneRect(nm, fvgZones[i].time, tEnd, fvgZones[i].top, fvgZones[i].bottom, c, STYLE_DOT, b);
      int n = ArraySize(keep); ArrayResize(keep, n+1); keep[n] = nm;
      DrawZoneLabel(lnm, fvgZones[i].time, fvgZones[i].top, fvgZones[i].isBullish ? "FVG^" : "FVGv", b);
      n = ArraySize(keepL); ArrayResize(keepL, n+1); keepL[n] = lnm;
      drawn++;
   }
   CleanupStaleByPrefix(prefix + "FVGR_", keep);
   CleanupStaleByPrefix(prefix + "FVGL_", keepL);
}

//+------------------------------------------------------------------+
//| DRAW MARKET STRUCTURE                                            |
//+------------------------------------------------------------------+
void DrawMarketStructure()
{
   if(!InpShowMS) return;
   int swSz = ArraySize(swingPoints);
   string keep[];
   ArrayResize(keep, 0);
   for(int i = 0; i < MathMin(swSz, 20); i++)
   {
      if(swingPoints[i].time == 0 || swingPoints[i].price <= 0) continue;
      string nm = prefix + "MS_SW_" + IntegerToString(i);
      color c = swingPoints[i].isHigh ? clrAqua : clrOrange;
      DrawTextObj(nm, swingPoints[i].time, swingPoints[i].price, swingPoints[i].isHigh ? "H" : "L", c, 9);
      int n = ArraySize(keep); ArrayResize(keep, n+1); keep[n] = nm;
   }
   CleanupStaleByPrefix(prefix + "MS_SW_", keep);
   if(InpShowBOS && ms.bosDetected)
   {
      datetime t = ms.bullStructure ? ms.lastHHTime : ms.lastLLTime;
      double p = ms.bullStructure ? ms.lastHH : ms.lastLL;
      if(t > 0 && p > 0) DrawTextObj(prefix + "MS_BOS", t, p, "BOS", clrYellow, 10);
   }
   else ObjectDelete(0, prefix + "MS_BOS");
   if(InpShowCHoCH && ms.chochDetected)
   {
      datetime t = ms.bullStructure ? ms.confLHTime : ms.confHLTime;
      double p = ms.bullStructure ? ms.confLH : ms.confHL;
      if(t > 0 && p > 0) DrawTextObj(prefix + "MS_CHOCH", t, p, "CHoCH", clrMagenta, 10);
   }
   else ObjectDelete(0, prefix + "MS_CHOCH");
   if(InpShowHHHL)
   {
      if(ms.lastHHTime > 0 && ms.lastLHTime > 0 && ms.lastHH > 0 && ms.lastLH > 0)
         DrawTrendLine(prefix + "MS_SWLINE_H", ms.lastLHTime, ms.lastLH, ms.lastHHTime, ms.lastHH, clrAqua, 1, STYLE_DOT, false);
      else ObjectDelete(0, prefix + "MS_SWLINE_H");
      if(ms.lastLLTime > 0 && ms.lastHLTime > 0 && ms.lastLL > 0 && ms.lastHL > 0)
         DrawTrendLine(prefix + "MS_SWLINE_L", ms.lastHLTime, ms.lastHL, ms.lastLLTime, ms.lastLL, clrOrange, 1, STYLE_DOT, false);
      else ObjectDelete(0, prefix + "MS_SWLINE_L");
   }
}

//+------------------------------------------------------------------+
//| DRAW SR LEVELS                                                   |
//+------------------------------------------------------------------+
void DrawSRLevels()
{
   if(!InpShowSR) return;
   datetime t0 = iTime(_Symbol, PERIOD_CURRENT, 0);
   if(t0 == 0) return;
   datetime tEnd = t0 + PeriodSeconds(PERIOD_CURRENT) * 30;
   datetime tStart = t0 - PeriodSeconds(PERIOD_CURRENT) * 50;
   double curPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(g_srState.supportLevel > 0 && g_srState.supportLevel < curPrice)
   {
      color c = g_srState.atSupport ? clrSpringGreen : clrLimeGreen;
      DrawTrendLine(prefix + "SR_SUPP", tStart, g_srState.supportLevel, tEnd, g_srState.supportLevel, c, g_srState.atSupport ? 2 : 1, STYLE_DASH, false);
      DrawZoneLabel(prefix + "SR_SUPP_LBL", t0, g_srState.supportLevel, "Supp " + DoubleToString(g_srState.supportLevel, _Digits) + (g_srState.atSupport ? " AT" : ""), c);
   }
   else { ObjectDelete(0, prefix + "SR_SUPP"); ObjectDelete(0, prefix + "SR_SUPP_LBL"); }
   if(g_srState.resistanceLevel > 0 && g_srState.resistanceLevel > curPrice)
   {
      color c = g_srState.atResistance ? clrOrangeRed : clrTomato;
      DrawTrendLine(prefix + "SR_RESS", tStart, g_srState.resistanceLevel, tEnd, g_srState.resistanceLevel, c, g_srState.atResistance ? 2 : 1, STYLE_DASH, false);
      DrawZoneLabel(prefix + "SR_RESS_LBL", t0, g_srState.resistanceLevel, "Resist " + DoubleToString(g_srState.resistanceLevel, _Digits) + (g_srState.atResistance ? " AT" : ""), c);
   }
   else { ObjectDelete(0, prefix + "SR_RESS"); ObjectDelete(0, prefix + "SR_RESS_LBL"); }
}

//+------------------------------------------------------------------+
//| DRAW FIB LEVELS                                                  |
//+------------------------------------------------------------------+
void DrawFibLevels()
{
   if(!InpUseFibLogic || !InpShowFibLines) return;
   if(g_fibState.swingHigh <= g_fibState.swingLow) return;
   if(g_fibState.swingHighTime == 0 || g_fibState.swingLowTime == 0) return;
   double range = g_fibState.swingHigh - g_fibState.swingLow;
   if(range < _Point * 10) return;
   datetime t0 = iTime(_Symbol, PERIOD_CURRENT, 0);
   if(t0 == 0) return;
   datetime tEnd = t0 + (datetime)(PeriodSeconds(PERIOD_CURRENT) * 20);
   DrawTrendLine(prefix + "FIB_SWING", g_fibState.swingLowTime, g_fibState.swingLow, g_fibState.swingHighTime, g_fibState.swingHigh, clrGold, 2, STYLE_SOLID, false);
   double fibR[] = { 0.0, 0.236, 0.382, 0.5, 0.618, 0.705, 0.786, 1.0 };
   string fibL[] = { "0%","23.6%","38.2%","50%","61.8%","70.5%","78.6%","100%" };
   color fibC[] = { clrSilver, clrGray, clrYellow, clrOrange, clrGold, clrGold, clrOrange, clrSilver };
   string keep[]; ArrayResize(keep, 1); keep[0] = prefix + "FIB_SWING";
   string keepL[]; ArrayResize(keepL, 0);
   int fibCount = ArraySize(fibR);
   for(int i = 0; i < fibCount; i++)
   {
      double fp = g_fibState.bullish ? (g_fibState.swingHigh - range * fibR[i]) : (g_fibState.swingLow + range * fibR[i]);
      if(fp <= 0) continue;
      bool isAct = (g_fibState.activeFibPrice > 0 && MathAbs(fp - g_fibState.activeFibPrice) < range * 0.01);
      color lc = isAct ? clrWhite : fibC[i];
      int lw = isAct ? 2 : 1;
      ENUM_LINE_STYLE ls = isAct ? STYLE_SOLID : STYLE_DOT;
      string fn = prefix + "FIB_" + IntegerToString(i);
      string lbl = prefix + "FIB_LBL_" + IntegerToString(i);
      DrawTrendLine(fn, g_fibState.swingLowTime, fp, tEnd, fp, lc, lw, ls, false);
      int n = ArraySize(keep); ArrayResize(keep, n+1); keep[n] = fn;
      DrawZoneLabel(lbl, t0, fp, fibL[i] + " " + DoubleToString(fp, _Digits) + (isAct ? " <" : ""), lc);
      n = ArraySize(keepL); ArrayResize(keepL, n+1); keepL[n] = lbl;
   }
   CleanupStaleByPrefix(prefix + "FIB_", keep);
   CleanupStaleByPrefix(prefix + "FIB_LBL_", keepL);
}

//+------------------------------------------------------------------+
//| DRAW LIQUIDITY                                                   |
//+------------------------------------------------------------------+
void DrawLiquidity()
{
   if(!InpShowLiquidity) return;
   datetime t0 = iTime(_Symbol, PERIOD_CURRENT, 0);
   if(t0 == 0) return;
   datetime tEnd = t0 + (datetime)(PeriodSeconds(PERIOD_CURRENT) * 10);
   if(g_lastATR <= 0) return;
   string keep[], keepL[];
   ArrayResize(keep, 0); ArrayResize(keepL, 0);
   int sz = ArraySize(liquidityLevels);
   int drawn = 0;
   for(int i = sz-1; i >= 0 && drawn < 6; i--)
   {
      if(liquidityLevels[i].swept || liquidityLevels[i].price <= 0 || liquidityLevels[i].time == 0) continue;
      int age = iBarShift(_Symbol, PERIOD_CURRENT, liquidityLevels[i].time, false);
      if(age > InpLiqMaxAge) continue;
      if(liquidityLevels[i].size < g_lastATR * 0.15) continue;
      color c = liquidityLevels[i].isHigh ? clrAqua : clrOrange;
      string lbl = liquidityLevels[i].isHigh ? "LIQ HI " + DoubleToString(liquidityLevels[i].price, _Digits) : "LIQ LO " + DoubleToString(liquidityLevels[i].price, _Digits);
      string nm = prefix + "LIQ_" + IntegerToString(i);
      string lblNm = prefix + "LIQ_LBL_" + IntegerToString(i);
      DrawTrendLine(nm, liquidityLevels[i].time, liquidityLevels[i].price, tEnd, liquidityLevels[i].price, c, 1, STYLE_DOT, false);
      int n = ArraySize(keep); ArrayResize(keep, n+1); keep[n] = nm;
      DrawZoneLabel(lblNm, liquidityLevels[i].time, liquidityLevels[i].price, lbl, c);
      n = ArraySize(keepL); ArrayResize(keepL, n+1); keepL[n] = lblNm;
      drawn++;
   }
   CleanupStaleByPrefix(prefix + "LIQ_", keep);
   CleanupStaleByPrefix(prefix + "LIQ_LBL_", keepL);
}

//+------------------------------------------------------------------+
//| DRAW PA PATTERNS                                                 |
//+------------------------------------------------------------------+
void DrawPAShapes()
{
   if(!InpShowPA) return;
   string keep[], keepA[];
   ArrayResize(keep, 0); ArrayResize(keepA, 0);
   int sz = ArraySize(paPatterns);
   int drawn = 0;
   for(int i = sz-1; i >= 0 && drawn < 5; i--)
   {
      if(paPatterns[i].time == 0 || paPatterns[i].price <= 0 || paPatterns[i].name == "") continue;
      int age = iBarShift(_Symbol, PERIOD_CURRENT, paPatterns[i].time, false);
      if(age > 40) continue;
      color c = paPatterns[i].isBullish ? clrLimeGreen : clrTomato;
      string nm = prefix + "PATXT_" + IntegerToString(i);
      string an = prefix + "PAARR_" + IntegerToString(i);
      DrawTextObj(nm, paPatterns[i].time, paPatterns[i].price, paPatterns[i].name, c, 8);
      int n = ArraySize(keep); ArrayResize(keep, n+1); keep[n] = nm;
      if(ObjectFind(0, an) < 0)
      {
         if(ObjectCreate(0, an, OBJ_ARROW, 0, paPatterns[i].time, paPatterns[i].price))
         { ObjectSetInteger(0, an, OBJPROP_BACK, true); ObjectSetInteger(0, an, OBJPROP_SELECTABLE, false); }
      }
      ObjectSetInteger(0, an, OBJPROP_TIME, 0, (long)paPatterns[i].time);
      ObjectSetDouble(0, an, OBJPROP_PRICE, 0, paPatterns[i].price);
      ObjectSetInteger(0, an, OBJPROP_ARROWCODE, paPatterns[i].isBullish ? 233 : 234);
      ObjectSetInteger(0, an, OBJPROP_COLOR, c);
      n = ArraySize(keepA); ArrayResize(keepA, n+1); keepA[n] = an;
      drawn++;
   }
   CleanupStaleByPrefix(prefix + "PATXT_", keep);
   CleanupStaleByPrefix(prefix + "PAARR_", keepA);
}

//+------------------------------------------------------------------+
//| DRAW PNL CURVE                                                   |
//+------------------------------------------------------------------+
void DrawPnLCurve()
{
   if(!InpShowPnLCurve) return;
   int pnlSz = ArraySize(pnlHistory);
   if(pnlSz < 2) { ObjectsDeleteAll(0, prefix + "PNL_"); return; }
   if(g_lastDashPanelH == 0 && InpShowDashboard) return;
   double cumPnL[];
   ArrayResize(cumPnL, pnlSz);
   double runSum = 0, minVal = 0, maxVal = 0;
   for(int i = 0; i < pnlSz; i++)
   {
      runSum += pnlHistory[i];
      cumPnL[i] = runSum;
      if(i == 0 || cumPnL[i] < minVal) minVal = cumPnL[i];
      if(i == 0 || cumPnL[i] > maxVal) maxVal = cumPnL[i];
   }
   if(MathAbs(maxVal - minVal) < 0.01)
   {
      ObjectsDeleteAll(0, prefix + "PNL_");
      return;
   }
   int cW = DASH_WIDTH - 10, cH = 60, xO = DASH_X;
   int yO = DASH_Y + g_lastDashPanelH + 15;
   string cn = prefix + "PNL_BG";
   if(ObjectFind(0, cn) < 0)
   {
      ObjectCreate(0, cn, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, cn, OBJPROP_BGCOLOR, C'10,14,22');
      ObjectSetInteger(0, cn, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(0, cn, OBJPROP_COLOR, C'70,120,200');
      ObjectSetInteger(0, cn, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, cn, OBJPROP_BACK, false);
      ObjectSetInteger(0, cn, OBJPROP_SELECTABLE, false);
   }
   ObjectSetInteger(0, cn, OBJPROP_XDISTANCE, xO);
   ObjectSetInteger(0, cn, OBJPROP_YDISTANCE, yO);
   ObjectSetInteger(0, cn, OBJPROP_XSIZE, cW);
   ObjectSetInteger(0, cn, OBJPROP_YSIZE, cH + 18);
   ObjectSetInteger(0, cn, OBJPROP_ZORDER, DASH_BG_ZORDER - 1);
   string tn = prefix + "PNL_TITLE";
   if(ObjectFind(0, tn) < 0)
   {
      ObjectCreate(0, tn, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, tn, OBJPROP_FONTSIZE, DASH_FONT_SZ);
      ObjectSetString(0, tn, OBJPROP_FONT, DASH_FONT);
      ObjectSetInteger(0, tn, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, tn, OBJPROP_BACK, false);
      ObjectSetInteger(0, tn, OBJPROP_SELECTABLE, false);
   }
   string pnlStr = (runSum >= 0 ? "+" : "") + DoubleToString(runSum, 2);
   ObjectSetString(0, tn, OBJPROP_TEXT, "  EQUITY CURVE   Total PnL: " + pnlStr);
   ObjectSetInteger(0, tn, OBJPROP_COLOR, runSum >= 0 ? C'72,220,120' : C'230,80,90');
   ObjectSetInteger(0, tn, OBJPROP_XDISTANCE, xO + 4);
   ObjectSetInteger(0, tn, OBJPROP_YDISTANCE, yO + 2);
   ObjectSetInteger(0, tn, OBJPROP_ZORDER, DASH_TEXT_ZORDER);
   double rng = maxVal - minVal;
   int plotSz = MathMin(pnlSz, cW / 3);
   int step = MathMax(1, pnlSz / plotSz);
   string keep[]; ArrayResize(keep, 2);
   keep[0] = cn; keep[1] = tn;
   for(int i = step; i < pnlSz; i += step)
   {
      double y1n = (cumPnL[i] - minVal) / rng;
      int px1 = xO + 4 + (int)((double)i / pnlSz * (cW - 8));
      int py1 = yO + 14 + cH - (int)(y1n * (double)cH);
      color sc = (cumPnL[i] >= cumPnL[i-step]) ? C'72,220,120' : C'230,80,90';
      string sn = prefix + "PNL_SEG_" + IntegerToString(i);
      if(ObjectFind(0, sn) < 0)
      {
         ObjectCreate(0, sn, OBJ_LABEL, 0, 0, 0);
         ObjectSetString(0, sn, OBJPROP_TEXT, "*");
         ObjectSetInteger(0, sn, OBJPROP_FONTSIZE, 6);
         ObjectSetInteger(0, sn, OBJPROP_CORNER, CORNER_LEFT_UPPER);
         ObjectSetInteger(0, sn, OBJPROP_BACK, false);
         ObjectSetInteger(0, sn, OBJPROP_SELECTABLE, false);
      }
      ObjectSetInteger(0, sn, OBJPROP_COLOR, sc);
      ObjectSetInteger(0, sn, OBJPROP_XDISTANCE, px1);
      ObjectSetInteger(0, sn, OBJPROP_YDISTANCE, py1);
      ObjectSetInteger(0, sn, OBJPROP_ZORDER, DASH_TEXT_ZORDER);
      int n = ArraySize(keep); ArrayResize(keep, n+1); keep[n] = sn;
   }
   CleanupStaleByPrefix(prefix + "PNL_", keep);
}


//+------------------------------------------------------------------+
//| MARKET STRUCTURE FUNCTIONS                                       |
//+------------------------------------------------------------------+
void UpdateSwingPoints(const MqlRates &rates[], double atr)
{
   int sz = ArraySize(rates);
   if(sz < 7) return;
   ArrayResize(swingPoints, 0);
   int lookback = MathMin(sz - 3, InpMSLookback);
   for(int i = 2; i < lookback; i++)
   {
      bool isSwingHigh = rates[i].high > rates[i-1].high && rates[i].high > rates[i-2].high &&
                         rates[i].high > rates[i+1].high && rates[i].high > rates[i+2].high;
      bool isSwingLow = rates[i].low < rates[i-1].low && rates[i].low < rates[i-2].low &&
                        rates[i].low < rates[i+1].low && rates[i].low < rates[i+2].low;
      if(isSwingHigh)
      {
         int n = ArraySize(swingPoints);
         ArrayResize(swingPoints, n + 1);
         swingPoints[n].price = rates[i].high;
         swingPoints[n].time = rates[i].time;
         swingPoints[n].isHigh = true;
      }
      if(isSwingLow)
      {
         int n = ArraySize(swingPoints);
         ArrayResize(swingPoints, n + 1);
         swingPoints[n].price = rates[i].low;
         swingPoints[n].time = rates[i].time;
         swingPoints[n].isHigh = false;
      }
   }
}

void UpdateMarketStructure(const MqlRates &rates[], double atr)
{
   ZeroMemory(ms);
   int sz = ArraySize(swingPoints);
   if(sz < 4) return;
   SwingPoint highs[10], lows[10];
   int hCount = 0, lCount = 0;
   for(int i = sz - 1; i >= 0; i--)
   {
      if(swingPoints[i].isHigh && hCount < 10) highs[hCount++] = swingPoints[i];
      else if(!swingPoints[i].isHigh && lCount < 10) lows[lCount++] = swingPoints[i];
   }
   if(hCount < 2 || lCount < 2) return;
   SwingPoint latestHigh = highs[0], prevHigh = highs[1];
   SwingPoint latestLow = lows[0], prevLow = lows[1];
   bool higherHigh = latestHigh.price > prevHigh.price;
   bool higherLow = latestLow.price > prevLow.price;
   bool lowerHigh = latestHigh.price < prevHigh.price;
   bool lowerLow = latestLow.price < prevLow.price;
   ms.lastHH = MathMax(latestHigh.price, prevHigh.price);
   ms.lastLH = MathMin(latestHigh.price, prevHigh.price);
   ms.lastHL = MathMax(latestLow.price, prevLow.price);
   ms.lastLL = MathMin(latestLow.price, prevLow.price);
   ms.lastHHTime = (latestHigh.price >= prevHigh.price) ? latestHigh.time : prevHigh.time;
   ms.lastLHTime = (latestHigh.price < prevHigh.price) ? latestHigh.time : prevHigh.time;
   ms.lastHLTime = (latestLow.price >= prevLow.price) ? latestLow.time : prevLow.time;
   ms.lastLLTime = (latestLow.price < prevLow.price) ? latestLow.time : prevLow.time;
   ms.bullStructure = higherHigh && higherLow;
   double cur = (ArraySize(rates) > 1) ? rates[1].close : rates[0].close;
   ms.bosDetected = false;
   ms.chochDetected = false;
   if(higherHigh && higherLow)
   {
      if(cur > latestHigh.price) ms.bosDetected = true;
      else if(cur < latestLow.price) ms.chochDetected = true;
      ms.confHL = latestLow.price;
      ms.confHLTime = latestLow.time;
   }
   else if(lowerHigh && lowerLow)
   {
      if(cur < latestLow.price) ms.bosDetected = true;
      else if(cur > latestHigh.price) ms.chochDetected = true;
      ms.confLH = latestHigh.price;
      ms.confLHTime = latestHigh.time;
   }
}

double ScoreZone(const MqlRates &rates[], int i, bool isDemand, double atr, double volSMA)
{
   if(i < 0 || i >= ArraySize(rates)) return 0.0;
   double body = MathAbs(rates[i].close - rates[i].open);
   double rng = rates[i].high - rates[i].low;
   if(rng <= 0.0) return 0.0;
   double score = (body / rng) * 3.0;
   if(rng > atr) score += 1.0;
   if(volSMA > 0.0 && (double)rates[i].tick_volume > volSMA) score += 1.0;
   return NormalizeDouble(score, 1);
}

void SortZonesByQuality(Zone &zones[])
{
   int sz = ArraySize(zones);
   for(int i = 0; i < sz-1; i++)
      for(int j = 0; j < sz-i-1; j++)
         if(zones[j].quality < zones[j+1].quality)
         { Zone tmp = zones[j]; zones[j] = zones[j+1]; zones[j+1] = tmp; }
}

bool IsDemandInsideSupply(double dzTop, double dzBottom)
{
   int sSz = ArraySize(supplyZones);
   for(int s = 0; s < sSz; s++)
   {
      if(!supplyZones[s].active || supplyZones[s].mitigated) continue;
      double dzMid = (dzTop + dzBottom) / 2.0;
      if(dzMid >= supplyZones[s].bottom && dzMid <= supplyZones[s].top) return true;
   }
   return false;
}

bool IsSupplyInsideDemand(double szTop, double szBottom)
{
   int dSz = ArraySize(demandZones);
   for(int d = 0; d < dSz; d++)
   {
      if(!demandZones[d].active || demandZones[d].mitigated) continue;
      double szMid = (szTop + szBottom) / 2.0;
      if(szMid >= demandZones[d].bottom && szMid <= demandZones[d].top) return true;
   }
   return false;
}

int FindDemandZoneIdxById(int id)
{
   int sz = ArraySize(demandZones);
   for(int i = 0; i < sz; i++) if(demandZones[i].id == id) return i;
   return -1;
}

int FindSupplyZoneIdxById(int id)
{
   int sz = ArraySize(supplyZones);
   for(int i = 0; i < sz; i++) if(supplyZones[i].id == id) return i;
   return -1;
}

void RebuildZones(const MqlRates &rates[], double atr)
{
   ArrayResize(demandZones, 0);
   ArrayResize(supplyZones, 0);
   int sz = MathMin(ArraySize(rates)-1, InpZoneLookback);
   double volSMA = CalcVolumeSMA(rates, InpVolSMAPeriod);
   for(int i = 2; i < sz-2; i++)
   {
      double body = MathAbs(rates[i].close - rates[i].open);
      double rng = rates[i].high - rates[i].low;
      if(rng <= 0) continue;
      if(body / rng < InpBaseBodyRatio) continue;
      bool isBear = (rates[i].close < rates[i].open);
      if(isBear && rates[i+1].close > rates[i+1].open)
      {
         if(ArraySize(supplyZones) >= InpMaxZones) continue;
         if(!HasStrongDeparture(rates, i, false, atr)) continue;
         double szTop = MathMax(rates[i].open, rates[i].close);
         double szBottom = MathMin(rates[i].open, rates[i].close);
         if(IsSupplyInsideDemand(szTop, szBottom)) continue;
         if(IsZoneOverlapping(szTop, szBottom, atr, false)) continue;
         Zone z; ZeroMemory(z);
         z.top = szTop; z.bottom = szBottom; z.startTime = rates[i].time;
         z.active = true; z.fresh = true; z.isBullish = false;
         z.quality = ScoreZone(rates, i, false, atr, volSMA);
         z.id = zoneIdCounter++; z.time = rates[i].time;
         int n = ArraySize(supplyZones); ArrayResize(supplyZones, n+1); supplyZones[n] = z;
      }
      bool isBull = (rates[i].close > rates[i].open);
      if(isBull && rates[i+1].close < rates[i+1].open)
      {
         if(ArraySize(demandZones) >= InpMaxZones) continue;
         if(!HasStrongDeparture(rates, i, true, atr)) continue;
         double dzTop = MathMax(rates[i].open, rates[i].close);
         double dzBottom = MathMin(rates[i].open, rates[i].close);
         if(IsDemandInsideSupply(dzTop, dzBottom)) continue;
         if(IsZoneOverlapping(dzTop, dzBottom, atr, true)) continue;
         Zone z; ZeroMemory(z);
         z.top = dzTop; z.bottom = dzBottom; z.startTime = rates[i].time;
         z.active = true; z.fresh = true; z.isBullish = true;
         z.quality = ScoreZone(rates, i, true, atr, volSMA);
         z.id = zoneIdCounter++; z.time = rates[i].time;
         int n = ArraySize(demandZones); ArrayResize(demandZones, n+1); demandZones[n] = z;
      }
   }
   SortZonesByQuality(demandZones);
   SortZonesByQuality(supplyZones);
}

void UpdateZoneActiveStatus(const MqlRates &rates[], double atr)
{
   double cur = rates[0].close;
   double maxDist = atr * 6.0;
   int dSz = ArraySize(demandZones);
   for(int i = 0; i < dSz; i++)
   {
      if(demandZones[i].mitigated) { demandZones[i].active = false; continue; }
      double dist = 0.0;
      if(cur > demandZones[i].top) dist = cur - demandZones[i].top;
      else if(cur < demandZones[i].bottom) dist = demandZones[i].bottom - cur;
      demandZones[i].active = (dist <= maxDist);
   }
   int sSz = ArraySize(supplyZones);
   for(int i = 0; i < sSz; i++)
   {
      if(supplyZones[i].mitigated) { supplyZones[i].active = false; continue; }
      double dist = 0.0;
      if(cur < supplyZones[i].bottom) dist = supplyZones[i].bottom - cur;
      else if(cur > supplyZones[i].top) dist = cur - supplyZones[i].top;
      supplyZones[i].active = (dist <= maxDist);
   }
}

void CheckZoneMitigation(const MqlRates &rates[], double atr)
{
   double candleLow = rates[0].low;
   double candleHigh = rates[0].high;
   int dSz = ArraySize(demandZones);
   for(int i = 0; i < dSz; i++)
   {
      if(demandZones[i].mitigated) continue;
      if(candleLow < demandZones[i].bottom - atr * 0.1)
      { demandZones[i].mitigated = true; demandZones[i].active = false; demandZones[i].fresh = false; }
   }
   int sSz = ArraySize(supplyZones);
   for(int i = 0; i < sSz; i++)
   {
      if(supplyZones[i].mitigated) continue;
      if(candleHigh > supplyZones[i].top + atr * 0.1)
      { supplyZones[i].mitigated = true; supplyZones[i].active = false; supplyZones[i].fresh = false; }
   }
}

int GetNearestDemandZone(double price, double atr_unused)
{
   int best = -1;
   double bestDist = DBL_MAX;
   int sz = ArraySize(demandZones);
   for(int i = 0; i < sz; i++)
   {
      if(!demandZones[i].active || demandZones[i].mitigated) continue;
      double dist = 0.0;
      if(price > demandZones[i].top) dist = price - demandZones[i].top;
      else if(price < demandZones[i].bottom) dist = demandZones[i].bottom - price;
      if(dist < bestDist) { bestDist = dist; best = i; }
   }
   return best;
}

int GetNearestSupplyZone(double price, double atr_unused)
{
   int best = -1;
   double bestDist = DBL_MAX;
   int sz = ArraySize(supplyZones);
   for(int i = 0; i < sz; i++)
   {
      if(!supplyZones[i].active || supplyZones[i].mitigated) continue;
      double dist = 0.0;
      if(price < supplyZones[i].bottom) dist = supplyZones[i].bottom - price;
      else if(price > supplyZones[i].top) dist = price - supplyZones[i].top;
      if(dist < bestDist) { bestDist = dist; best = i; }
   }
   return best;
}

bool HasStrongDeparture(const MqlRates &rates[], int i, bool demandSide, double atr)
{
   if(i < 1 || i >= ArraySize(rates) - 2 || atr <= 0.0) return false;
   double depBody = MathAbs(rates[i-1].close - rates[i-1].open);
   double depRange = rates[i-1].high - rates[i-1].low;
   if(depRange <= 0.0 || depBody < atr * 0.5) return false;
   if(demandSide)
   {
      bool bullishDeparture = rates[i-1].close > rates[i-1].open;
      bool closesAboveBaseHigh = rates[i-1].close > rates[i].high;
      return bullishDeparture && closesAboveBaseHigh;
   }
   else
   {
      bool bearishDeparture = rates[i-1].close < rates[i-1].open;
      bool closesBelowBaseLow = rates[i-1].close < rates[i].low;
      return bearishDeparture && closesBelowBaseLow;
   }
}

void AnalyseOrderBlocks(const MqlRates &rates[], double atr)
{
   ArrayResize(orderBlocks, 0);
   int sz = MathMin(ArraySize(rates)-1, InpOBLookback);
   for(int i = 1; i < sz-1 && ArraySize(orderBlocks) < InpMaxOBs; i++)
   {
      bool isBull = (rates[i].close > rates[i].open);
      double body = MathAbs(rates[i].close - rates[i].open);
      if(body < atr * 0.3) continue;
      double nextBody = MathAbs(rates[i-1].close - rates[i-1].open);
      if(nextBody < body * 0.5) continue;
      OrderBlock ob; ZeroMemory(ob);
      ob.top = MathMax(rates[i].open, rates[i].close);
      ob.bottom = MathMin(rates[i].open, rates[i].close);
      ob.time = rates[i].time; ob.isBullish = isBull;
      ob.quality = body / (atr > 0 ? atr : 1.0);
      int n = ArraySize(orderBlocks); ArrayResize(orderBlocks, n+1); orderBlocks[n] = ob;
   }
}

bool ScanOrderBlocks(const MqlRates &rates[], double atr, bool goLong, double &obTop, double &obBottom)
{
   obTop = obBottom = 0;
   int sz = MathMin(ArraySize(rates)-1, InpOBLookback);
   for(int i = 1; i < sz; i++)
   {
      bool isBull = (rates[i].close > rates[i].open);
      if(goLong != isBull) continue;
      double body = MathAbs(rates[i].close - rates[i].open);
      if(body < atr * 0.3) continue;
      if(i > 1)
      {
         double nb = MathAbs(rates[i-1].close - rates[i-1].open);
         if(nb > body * 0.5)
         { obTop = MathMax(rates[i].open, rates[i].close); obBottom = MathMin(rates[i].open, rates[i].close); return true; }
      }
   }
   return false;
}

void AnalyseFVG(const MqlRates &rates[])
{
   ArrayResize(fvgZones, 0);
   int sz = MathMin(ArraySize(rates)-2, InpFVGLookback);
   double atr = g_lastATR;
   if(atr <= 0) return;
   for(int i = 1; i < sz && ArraySize(fvgZones) < InpMaxFVGs; i++)
   {
      double bullGap = rates[i-1].low - rates[i+1].high;
      if(bullGap > atr * InpFVGMinGapMult)
      { FVGZone fz; ZeroMemory(fz); fz.top = rates[i-1].low; fz.bottom = rates[i+1].high; fz.time = rates[i].time; fz.isBullish = true; int n = ArraySize(fvgZones); ArrayResize(fvgZones, n+1); fvgZones[n] = fz; continue; }
      double bearGap = rates[i+1].low - rates[i-1].high;
      if(bearGap > atr * InpFVGMinGapMult)
      { FVGZone fz; ZeroMemory(fz); fz.top = rates[i+1].low; fz.bottom = rates[i-1].high; fz.time = rates[i].time; fz.isBullish = false; int n = ArraySize(fvgZones); ArrayResize(fvgZones, n+1); fvgZones[n] = fz; }
   }
}

bool ScanFVG(const MqlRates &rates[], double atr, bool bullish, double &fvgTop, double &fvgBottom)
{
   fvgTop = fvgBottom = 0;
   if(atr <= 0) return false;
   int sz = MathMin(ArraySize(rates)-2, InpFVGLookback);
   for(int i = 1; i < sz; i++)
   {
      if(bullish)
      { double gap = rates[i-1].low - rates[i+1].high; if(gap > atr * InpFVGMinGapMult) { fvgTop = rates[i-1].low; fvgBottom = rates[i+1].high; return true; } }
      else
      { double gap = rates[i+1].low - rates[i-1].high; if(gap > atr * InpFVGMinGapMult) { fvgTop = rates[i+1].low; fvgBottom = rates[i-1].high; return true; } }
   }
   return false;
}

void AnalyseLiquidity(const MqlRates &rates[], double atr)
{
   ArrayResize(liquidityLevels, 0);
   int sz = MathMin(ArraySize(rates)-2, InpLiqLookback);
   double tol = atr * InpLiqToleranceATR;
   for(int i = 2; i < sz; i++)
   {
      if(MathAbs(rates[i].high - rates[i-1].high) < tol && MathAbs(rates[i].high - rates[i-2].high) < tol)
      { LiquidityLevel ll; ZeroMemory(ll); ll.price = rates[i].high; ll.time = rates[i].time; ll.isHigh = true; ll.size = tol; int n = ArraySize(liquidityLevels); ArrayResize(liquidityLevels, n+1); liquidityLevels[n] = ll; }
      if(MathAbs(rates[i].low - rates[i-1].low) < tol && MathAbs(rates[i].low - rates[i-2].low) < tol)
      { LiquidityLevel ll; ZeroMemory(ll); ll.price = rates[i].low; ll.time = rates[i].time; ll.isHigh = false; ll.size = tol; int n = ArraySize(liquidityLevels); ArrayResize(liquidityLevels, n+1); liquidityLevels[n] = ll; }
   }
}

void AnalysePAPatterns(const MqlRates &rates[])
{
   ArrayResize(paPatterns, 0);
   int sz = MathMin(ArraySize(rates)-1, 30);
   for(int i = 1; i < sz; i++)
   {
      double body = MathAbs(rates[i].close - rates[i].open);
      double upper = rates[i].high - MathMax(rates[i].open, rates[i].close);
      double lower = MathMin(rates[i].open, rates[i].close) - rates[i].low;
      double rng = rates[i].high - rates[i].low;
      if(rng <= 0) continue;
      bool isBull = (rates[i].close > rates[i].open);
      if(lower > body*2 && lower > upper*2 && body < rng*0.4)
      { PAPattern pa; ZeroMemory(pa); pa.time = rates[i].time; pa.price = rates[i].low - g_lastATR * 0.2; pa.name = isBull ? "Hammer" : "HangMan"; pa.isBullish = isBull; int n = ArraySize(paPatterns); ArrayResize(paPatterns, n+1); paPatterns[n] = pa; continue; }
      if(upper > body*2 && upper > lower*2 && body < rng*0.4)
      { PAPattern pa; ZeroMemory(pa); pa.time = rates[i].time; pa.price = rates[i].high + g_lastATR * 0.2; pa.name = !isBull ? "ShootStar" : "InvHammer"; pa.isBullish = !isBull; int n = ArraySize(paPatterns); ArrayResize(paPatterns, n+1); paPatterns[n] = pa; continue; }
      if(i+1 < sz)
      {
         bool pb = (rates[i+1].close > rates[i+1].open);
         double prevBody = MathAbs(rates[i+1].close - rates[i+1].open);
         if(isBull && !pb && body > prevBody * 1.1)
         { PAPattern pa; ZeroMemory(pa); pa.time = rates[i].time; pa.price = rates[i].low - g_lastATR * 0.1; pa.name = "BullEng"; pa.isBullish = true; int n = ArraySize(paPatterns); ArrayResize(paPatterns, n+1); paPatterns[n] = pa; }
         else if(!isBull && pb && body > prevBody * 1.1)
         { PAPattern pa; ZeroMemory(pa); pa.time = rates[i].time; pa.price = rates[i].high + g_lastATR * 0.1; pa.name = "BearEng"; pa.isBullish = false; int n = ArraySize(paPatterns); ArrayResize(paPatterns, n+1); paPatterns[n] = pa; }
      }
   }
}

void UpdateSRLevels(const MqlRates &rates[], double atr)
{
   if(!InpUseSRLogic) return;
   int sz = MathMin(ArraySize(rates), InpSRLookbackBars);
   if(sz < 5) return;
   double curPrice = rates[0].close;
   double supCandidates[], resCandidates[];
   ArrayResize(supCandidates, 0); ArrayResize(resCandidates, 0);
   for(int i = 2; i < sz-2; i++)
   {
      if(rates[i].high >= rates[i-1].high && rates[i].high >= rates[i+1].high && rates[i].high >= rates[i-2].high && rates[i].high >= rates[i+2].high)
      { if(rates[i].high > curPrice + atr * 0.1) { int n = ArraySize(resCandidates); ArrayResize(resCandidates, n+1); resCandidates[n] = rates[i].high; } }
      if(rates[i].low <= rates[i-1].low && rates[i].low <= rates[i+1].low && rates[i].low <= rates[i-2].low && rates[i].low <= rates[i+2].low)
      { if(rates[i].low < curPrice - atr * 0.1) { int n = ArraySize(supCandidates); ArrayResize(supCandidates, n+1); supCandidates[n] = rates[i].low; } }
   }
   double supLevel = 0;
   int supSz = ArraySize(supCandidates);
   for(int i = 0; i < supSz; i++) if(supCandidates[i] < curPrice) if(supLevel == 0 || supCandidates[i] > supLevel) supLevel = supCandidates[i];
   double resLevel = 0;
   int resSz = ArraySize(resCandidates);
   for(int i = 0; i < resSz; i++) if(resCandidates[i] > curPrice) if(resLevel == 0 || resCandidates[i] < resLevel) resLevel = resCandidates[i];
   if(supLevel >= curPrice) supLevel = 0;
   if(resLevel <= curPrice) resLevel = 0;
   ArrayResize(srLevels, 2);
   srLevels[0] = supLevel;
   srLevels[1] = resLevel;
}

void UpdateSRState(const MqlRates &rates[], double atr)
{
   if(ArraySize(rates) < 2) return;
   double cur = rates[0].close;
   double buf = atr * InpSRZoneBufferATR;
   g_srState.supportLevel = (ArraySize(srLevels) > 0) ? srLevels[0] : 0;
   g_srState.resistanceLevel = (ArraySize(srLevels) > 1) ? srLevels[1] : 0;
   if(g_srState.supportLevel >= cur) g_srState.supportLevel = 0;
   if(g_srState.resistanceLevel <= cur) g_srState.resistanceLevel = 0;
   g_srState.atSupport = (g_srState.supportLevel > 0 && MathAbs(cur - g_srState.supportLevel) < buf);
   g_srState.atResistance = (g_srState.resistanceLevel > 0 && MathAbs(cur - g_srState.resistanceLevel) < buf);
   if(g_srState.atSupport)
   {
      int sSz = ArraySize(supplyZones);
      for(int i = 0; i < sSz; i++)
      { if(!supplyZones[i].active || supplyZones[i].mitigated) continue; if(cur >= supplyZones[i].bottom && cur <= supplyZones[i].top) { g_srState.atSupport = false; break; } }
   }
   if(g_srState.atResistance)
   {
      int dSz = ArraySize(demandZones);
      for(int i = 0; i < dSz; i++)
      { if(!demandZones[i].active || demandZones[i].mitigated) continue; if(cur >= demandZones[i].bottom && cur <= demandZones[i].top) { g_srState.atResistance = false; break; } }
   }
   g_srState.bounceUp = g_srState.atSupport && (rates[0].close > rates[1].close);
   g_srState.bounceDown = g_srState.atResistance && (rates[0].close < rates[1].close);
   g_srState.supportTouches = 1;
   g_srState.resistanceTouches = 1;
}

void UpdateFibState(const MqlRates &rates[], double atr)
{
   if(!InpUseFibLogic) return;
   int sz = MathMin(ArraySize(rates), InpFibLookbackBars+5);
   if(sz < 5) return;
   double swH = -DBL_MAX, swL = DBL_MAX;
   datetime swHT = 0, swLT = 0;
   int swHI = 0, swLI = 0;
   for(int i = 1; i < sz; i++)
   {
      if(rates[i].high > swH) { swH = rates[i].high; swHT = rates[i].time; swHI = i; }
      if(rates[i].low < swL) { swL = rates[i].low; swLT = rates[i].time; swLI = i; }
   }
   if(swH <= swL || swH == -DBL_MAX || swL == DBL_MAX) return;
   g_fibState.swingHigh = swH; g_fibState.swingLow = swL;
   g_fibState.swingHighTime = swHT; g_fibState.swingLowTime = swLT;
   g_fibState.fibHigh = swH; g_fibState.fibLow = swL;
   double range = swH - swL;
   double cur = rates[0].close;
   double fibBuf = atr * InpFibBufferATR;
   g_fibState.bullish = (swHI > swLI);
   g_fibState.fib382 = g_fibState.bullish ? swH - range*InpFib382 : swL + range*InpFib382;
   g_fibState.fib500 = g_fibState.bullish ? swH - range*InpFib500 : swL + range*InpFib500;
   g_fibState.fib618 = g_fibState.bullish ? swH - range*InpFib618 : swL + range*InpFib618;
   g_fibState.atFib382 = MathAbs(cur - g_fibState.fib382) < fibBuf;
   g_fibState.atFib500 = MathAbs(cur - g_fibState.fib500) < fibBuf;
   g_fibState.atFib618 = MathAbs(cur - g_fibState.fib618) < fibBuf;
   g_fibState.activeFibPrice = 0;
   g_fibState.fibLabel = "";
   if(g_fibState.atFib618) { g_fibState.activeFibPrice = g_fibState.fib618; g_fibState.fibLabel = "61.8%"; }
   else if(g_fibState.atFib500) { g_fibState.activeFibPrice = g_fibState.fib500; g_fibState.fibLabel = "50.0%"; }
   else if(g_fibState.atFib382) { g_fibState.activeFibPrice = g_fibState.fib382; g_fibState.fibLabel = "38.2%"; }
   g_fibState.buySignal = g_fibState.bullish && (g_fibState.atFib382 || g_fibState.atFib500 || g_fibState.atFib618);
   g_fibState.sellSignal = !g_fibState.bullish && (g_fibState.atFib382 || g_fibState.atFib500 || g_fibState.atFib618);
}

void UpdateHTFConflictState(bool emaLongBias, bool emaShortBias, bool emaBullStack, bool emaBearStack, bool mtfBullish, bool mtfBearish)
{
   g_htfConflict = (emaBullStack && mtfBearish) || (emaBearStack && mtfBullish);
   if(g_htfConflict && InpTradeOnConflict)
   { g_conflictLongAllow = g_srState.atSupport; g_conflictShortAllow = g_srState.atResistance; }
   else
   { g_conflictLongAllow = mtfBullish || emaLongBias; g_conflictShortAllow = mtfBearish || emaShortBias; }
}


//+------------------------------------------------------------------+
//| SNIPER SCORE, LOT & SL CALCULATIONS, PLACE TRADE                 |
//+------------------------------------------------------------------+
SniperResult CalcSniperScore(const MqlRates &rates[], double atr, double rsi, double adxValue,
                              double diPlus, double diMinus, double emaFast, double emaSlow,
                              bool emaBullStack, bool emaBearStack, bool emaLongBias, bool emaShortBias,
                              bool emaPriceAbove, bool mtfBullish, bool mtfBearish, bool htfConflict, bool goLong)
{
   SniperResult r; ZeroMemory(r);
   r.zoneIdUsed = -1;
   double cur = rates[0].close;

   r.t1_HTF = goLong ? (mtfBullish && !htfConflict) : (mtfBearish && !htfConflict);
   if(r.t1_HTF) { r.totalScore += InpTier1Weight; r.tier1Count++; }

   int nz = goLong ? GetNearestDemandZone(cur, atr) : GetNearestSupplyZone(cur, atr);
   if(nz >= 0)
   {
      if(goLong)
      {
         double dzTop = demandZones[nz].top, dzBottom = demandZones[nz].bottom;
         if(PriceInZone(cur, dzTop, dzBottom, atr*0.3))
            if(!IsDemandInsideSupply(dzTop, dzBottom)) { r.t1_Zone = true; r.zoneIdUsed = demandZones[nz].id; }
      }
      else
      {
         double szTop = supplyZones[nz].top, szBottom = supplyZones[nz].bottom;
         if(PriceInZone(cur, szTop, szBottom, atr*0.3))
            if(!IsSupplyInsideDemand(szTop, szBottom)) { r.t1_Zone = true; r.zoneIdUsed = supplyZones[nz].id; }
      }
   }
   if(r.t1_Zone) { r.totalScore += InpTier1Weight; r.tier1Count++; }

   double obT = 0, obB = 0;
   r.t1_OB = ScanOrderBlocks(rates, atr, goLong, obT, obB);
   if(r.t1_OB) { r.obTop = obT; r.obBottom = obB; if(goLong) r.hasBullOB = true; else r.hasBearOB = true; r.totalScore += InpTier1Weight; r.tier1Count++; }

   if(goLong) r.t1_MS = (ms.bullStructure && !ms.chochDetected) || (ms.bosDetected && ms.bullStructure);
   else r.t1_MS = (!ms.bullStructure && !ms.chochDetected) || (ms.bosDetected && !ms.bullStructure);
   if(r.t1_MS) { r.totalScore += InpTier1Weight; r.tier1Count++; }

   r.t2_SR = goLong ? g_srState.atSupport : g_srState.atResistance;
   if(r.t2_SR) { r.nearSupport = g_srState.atSupport; r.nearResistance = g_srState.atResistance; r.srLevel = goLong ? g_srState.supportLevel : g_srState.resistanceLevel; r.totalScore += InpTier2Weight; r.tier2Count++; }

   double fT = 0, fB = 0;
   r.t2_FVG = ScanFVG(rates, atr, goLong, fT, fB);
   if(r.t2_FVG) { r.fvgTop = fT; r.fvgBottom = fB; if(goLong) r.hasBullFVG = true; else r.hasBearFVG = true; r.totalScore += InpTier2Weight; r.tier2Count++; }

   r.hasBullishCHoCH = ms.chochDetected && !ms.bullStructure;
   r.hasBearishCHoCH = ms.chochDetected && ms.bullStructure;
   r.t2_CHoCH = goLong ? r.hasBullishCHoCH : r.hasBearishCHoCH;
   if(r.t2_CHoCH) { r.totalScore += InpTier2Weight; r.tier2Count++; }

   r.t3_EMA = goLong ? (emaBullStack || emaLongBias) : (emaBearStack || emaShortBias);
   if(r.t3_EMA) { r.totalScore += InpTier3Weight; r.tier3Count++; }

   r.t3_ADX = (adxValue >= InpADXThreshold) && (goLong ? diPlus > diMinus : diMinus > diPlus);
   if(r.t3_ADX) { r.totalScore += InpTier3Weight; r.tier3Count++; }

   r.t3_RSI = goLong ? (rsi < InpRSIOBLevel && rsi > 40.0) : (rsi > InpRSIOSLevel && rsi < 60.0);
   if(r.t3_RSI) { r.totalScore += InpTier3Weight; r.tier3Count++; }

   int maxScore = InpTier1Weight*4 + InpTier2Weight*3 + InpTier3Weight*3;
   r.qualityLabel = GetQualityLabel(r.totalScore, maxScore);
   return r;
}

double CalcLotSize(double slDistPrice, bool isConflictMode)
{
   if(slDistPrice <= 0) return 0;
   double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   double riskPct = InpRiskPct;
   if(consWins >= InpScaleUpAfterWins) riskPct = MathMin(riskPct * 1.5, InpMaxRiskPct);
   if(isConflictMode) riskPct *= InpConflictLotMul;

   if(g_isScalperActive)
   {
      riskPct *= 0.8;

      MqlDateTime dt;
      TimeToStruct(TimeCurrent(), dt);
      int hour = dt.hour;

      if((hour >= 8 && hour <= 10) || (hour >= 13 && hour <= 15))
      {
         riskPct *= 0.7;
         if(InpDebugLogs) Print("Gold scalper: Reducing risk during high volatility period");
      }
   }

   double riskAmt = equity * riskPct / 100.0;
   if(riskAmt <= 0) return 0;
   double tickVal = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tickVal <= 0 || tickSize <= 0) return 0;
   double lossPerLot = (slDistPrice / tickSize) * tickVal;
   if(lossPerLot <= 0) return 0;
   return NormalizeLot(riskAmt / lossPerLot);
}

double CalcLongSL(const MqlRates &rates[], double atr, const SniperResult &sr, double entryRef)
{
   double sl = 0;
   int idx = (sr.zoneIdUsed >= 0) ? FindDemandZoneIdxById(sr.zoneIdUsed) : -1;
   double minDist = atr * InpSLMinATR;
   double maxDist = atr * InpSLMaxATR;
   if(minDist >= maxDist) { minDist = atr * 1.0; maxDist = atr * 1.3; }

   if(sr.t1_Zone && idx >= 0)
   {
      double zoneSL = demandZones[idx].bottom - atr * InpSLBufferATR;
      double zoneDist = entryRef - zoneSL;
      if(zoneDist <= maxDist) sl = zoneSL;
      else sl = entryRef - maxDist;
   }
   else if(sr.t1_OB && sr.obBottom > 0)
   {
      double obSL = sr.obBottom - atr * InpSLBufferATR;
      double obDist = entryRef - obSL;
      if(obDist <= maxDist) sl = obSL;
      else sl = entryRef - maxDist;
   }
   else sl = entryRef - minDist;

   if(sl < entryRef - maxDist) sl = entryRef - maxDist;
   if(sl > entryRef - minDist) sl = entryRef - minDist;
   if(sl >= entryRef) sl = entryRef - minDist;
   return NormalizeDouble(sl, _Digits);
}

double CalcShortSL(const MqlRates &rates[], double atr, const SniperResult &sr, double entryRef)
{
   double sl = 0;
   int idx = (sr.zoneIdUsed >= 0) ? FindSupplyZoneIdxById(sr.zoneIdUsed) : -1;
   double minDist = atr * InpSLMinATR;
   double maxDist = atr * InpSLMaxATR;
   if(minDist >= maxDist) { minDist = atr * 1.0; maxDist = atr * 1.3; }

   if(sr.t1_Zone && idx >= 0)
   {
      double zoneSL = supplyZones[idx].top + atr * InpSLBufferATR;
      double zoneDist = zoneSL - entryRef;
      if(zoneDist <= maxDist) sl = zoneSL;
      else sl = entryRef + maxDist;
   }
   else if(sr.t1_OB && sr.obTop > 0)
   {
      double obSL = sr.obTop + atr * InpSLBufferATR;
      double obDist = obSL - entryRef;
      if(obDist <= maxDist) sl = obSL;
      else sl = entryRef + maxDist;
   }
   else sl = entryRef + minDist;

   if(sl > entryRef + maxDist) sl = entryRef + maxDist;
   if(sl < entryRef + minDist) sl = entryRef + minDist;
   if(sl <= entryRef) sl = entryRef + minDist;
   return NormalizeDouble(sl, _Digits);
}

bool PlaceTrade(bool goLong, double plannedEntry, double plannedSL, double plannedTP1,
                double plannedTP2, double plannedTP3, int score, bool isConflictTrade)
{
   if(HasOpenMultiPosition()) { Print("PlaceTrade: Multi-position trade already active"); return false; }

   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(ask <= 0.0 || bid <= 0.0) return false;

   double execPrice = goLong ? ask : bid;
   double finalSL = plannedSL;

   if(!AdjustSLToBrokerMinimum(goLong, execPrice, finalSL)) { Print("PlaceTrade: broker minimum-stop adjustment failed"); return false; }
   if(!IsValidInitialSL(goLong, finalSL, execPrice)) { Print("PlaceTrade: SL still invalid after broker adjustment"); return false; }

   double slDist = MathAbs(execPrice - finalSL);
   if(slDist < _Point * 0.5) { Print("PlaceTrade: stop distance near zero (", slDist, ")"); return false; }

   double totalLot = CalcLotSize(slDist, isConflictTrade);
   if(totalLot <= 0.0) { Print("PlaceTrade: lot calc returned zero"); return false; }

   double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   if(!RiskWithinBounds(totalLot, slDist, equity)) { Print("PlaceTrade: risk exceeded after final SL adjustment"); return false; }

   double finalTP1 = goLong ? execPrice + slDist * InpRRMultTP1 : execPrice - slDist * InpRRMultTP1;
   double finalTP2 = goLong ? execPrice + slDist * InpRRMultTP2 : execPrice - slDist * InpRRMultTP2;
   double finalTP3 = goLong ? execPrice + slDist * InpRRMultTP3 : execPrice - slDist * InpRRMultTP3;

   if(!IsValidInitialTP(goLong, finalTP1, execPrice)) { Print("PlaceTrade: TP1 invalid"); return false; }

   finalSL = NormalizeDouble(finalSL, _Digits);
   finalTP1 = NormalizeDouble(finalTP1, _Digits);
   finalTP2 = NormalizeDouble(finalTP2, _Digits);
   finalTP3 = NormalizeDouble(finalTP3, _Digits);

   if(goLong && (finalSL >= ask || finalTP1 <= ask)) { Print("PlaceTrade: LONG price sanity failed"); return false; }
   if(!goLong && (finalSL <= bid || finalTP1 >= bid)) { Print("PlaceTrade: SHORT price sanity failed"); return false; }

   bool success = OpenMultiPositionTrade(goLong, totalLot, execPrice, finalSL, finalTP1, finalTP2, finalTP3, score, isConflictTrade);

   if(success)
   {
      DrawTradeSetupLines(goLong, execPrice, finalSL, finalTP1, finalTP2, finalTP3, TimeCurrent());
      DrawActiveTradeBox(goLong, execPrice, finalSL, finalTP1, finalTP2, finalTP3, TimeCurrent(), score, totalLot);
      LogTrade(goLong ? "BUY" : "SELL", execPrice, finalSL, finalTP1, totalLot, "Score=" + IntegerToString(score) + " MULTI-POS");
      SendPushAlert((goLong ? "LONG " : "SHORT ") + _Symbol + " MULTI-POS entry=" + DoubleToString(execPrice, _Digits) + " sl=" + DoubleToString(finalSL, _Digits));
      SaveStateToFile();
   }
   return success;
}


//+------------------------------------------------------------------+
//| CHECK PLAN CONFIRMATION WITH ADVANCED ENTRY LOGIC                |
//+------------------------------------------------------------------+
void CheckPlanConfirmation(const MqlRates &rates[], double atr)
{
   if(!g_plan.active) return;

   // Check for stale plan immediately
   if(IsPlanStale(atr))
   {
      CancelPlan("Plan stale - price moved away from entry");
      return;
   }

   bool planIsLong = g_plan.isLong;

   datetime curBarTime = iTime(_Symbol, PERIOD_CURRENT, 0);
   if(curBarTime <= g_plan.planBarTime) return;

   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   if(bid <= 0.0 || ask <= 0.0) return;

   if(curBarTime != g_plan.planBar) { g_plan.planBar = curBarTime; g_plan.barsWaited++; }
   if(g_plan.barsWaited >= g_plan.maxBarsWait) { CancelPlan("Expired after " + IntegerToString(g_plan.barsWaited) + " bars"); return; }

   if(g_plan.invalidLevel > 0.0)
   {
      if(planIsLong && bid < g_plan.invalidLevel) { CancelPlan("Long structure broken: bid=" + DoubleToString(bid,_Digits) + " < invalidLevel=" + DoubleToString(g_plan.invalidLevel,_Digits)); return; }
      if(!planIsLong && ask > g_plan.invalidLevel) { CancelPlan("Short structure broken: ask=" + DoubleToString(ask,_Digits) + " > invalidLevel=" + DoubleToString(g_plan.invalidLevel,_Digits)); return; }
   }
   else if(InpPlanAdverseATR > 0.0 && atr > 0.0)
   {
      double livePx = planIsLong ? bid : ask;
      double adverse = planIsLong ? (g_plan.entryLine - livePx) : (livePx - g_plan.entryLine);
      if(adverse > atr * InpPlanAdverseATR) { CancelPlan("ATR drift invalidation"); return; }
   }

   datetime closedBarTime = iTime(_Symbol, PERIOD_CURRENT, 1);
   if(closedBarTime > 0 && closedBarTime != g_plan.lastConfirmBarTime && closedBarTime >= g_plan.planBarTime)
   {
      int sz = ArraySize(rates);
      if(sz >= 3)
      {
         double prevOpen = rates[1].open, prevHigh = rates[1].high, prevLow = rates[1].low, prevClose = rates[1].close;
         double range = prevHigh - prevLow;
         double body = MathAbs(prevClose - prevOpen);
         double touchBuf = MathMax(_Point * 2.0, atr * 0.10);

         bool isScalperFast = g_isScalperActive;

         bool isStrongSignal = (g_plan.score >= InpImmediateMinScore);
         if(isStrongSignal && !isScalperFast)
            isScalperFast = true;

         if(range > _Point && !g_plan.reactionConfirmed)
         {
            double bodyPct = body / range;
            double lowerWick = MathMin(prevOpen, prevClose) - prevLow;
            double upperWick = prevHigh - MathMax(prevOpen, prevClose);
            bool validReac = false;
            string reactionType = "";

            // SMART REJECTION DETECTION
            if(InpSmartRejectionDetection)
            {
               bool longRejection = (lowerWick > body * InpPinBarWickRatio &&
                                     lowerWick > upperWick * 1.5 &&
                                     prevLow <= g_plan.entryLine + touchBuf);

               bool shortRejection = (upperWick > body * InpPinBarWickRatio &&
                                      upperWick > lowerWick * 1.5 &&
                                      prevHigh >= g_plan.entryLine - touchBuf);

               if(planIsLong && longRejection)
               {
                  validReac = true;
                  reactionType = "PIN BAR REJECTION (bullish)";
                  Print("Smart detection: ", reactionType, " wick=", lowerWick, " body=", body);
               }
               else if(!planIsLong && shortRejection)
               {
                  validReac = true;
                  reactionType = "PIN BAR REJECTION (bearish)";
                  Print("Smart detection: ", reactionType, " wick=", upperWick, " body=", body);
               }
            }

            // STANDARD REACTION DETECTION
            if(!validReac)
            {
               if(planIsLong)
               {
                  bool touched = (prevLow <= g_plan.entryLine + touchBuf);
                  bool bullish = (prevClose > prevOpen);
                  double closePos = (range > 0.0) ? (prevClose - prevLow) / range : 0.0;

                  bool wickOk = isScalperFast ? !InpScalperRequireWick : (!InpRequireRejectionWick || (lowerWick >= atr * InpReactionWickMinATR));
                  double minBodyPct = isScalperFast ? InpScalperMinBodyPct : InpMinReactionBodyPct;
                  double closePosThresh = isScalperFast ? (InpReactionClosePosThresh * 0.7) : InpReactionClosePosThresh;

                  validReac = touched && bullish && wickOk && bodyPct >= minBodyPct && closePos >= closePosThresh;
                  if(validReac) reactionType = "standard bullish reaction";
               }
               else
               {
                  bool touched = (prevHigh >= g_plan.entryLine - touchBuf);
                  bool bearish = (prevClose < prevOpen);
                  double closePos = (range > 0.0) ? (prevHigh - prevClose) / range : 0.0;

                  bool wickOk = isScalperFast ? !InpScalperRequireWick : (!InpRequireRejectionWick || (upperWick >= atr * InpReactionWickMinATR));
                  double minBodyPct = isScalperFast ? InpScalperMinBodyPct : InpMinReactionBodyPct;
                  double closePosThresh = isScalperFast ? (InpReactionClosePosThresh * 0.7) : InpReactionClosePosThresh;

                  validReac = touched && bearish && wickOk && bodyPct >= minBodyPct && closePos >= closePosThresh;
                  if(validReac) reactionType = "standard bearish reaction";
               }
            }

            // RETRACE DETECTION
            if(!validReac && InpAllowRetraceEntry && sz >= InpRetraceConfirmBars + 2)
            {
               bool hadValidBreak = false;
               double initialBreakPrice = 0;
               int breakBar = -1;

               for(int b = 2; b <= InpRetraceConfirmBars + 1; b++)
               {
                  if(b >= sz) break;

                  if(planIsLong)
                  {
                     if(rates[b].close > g_plan.entryLine && rates[b].close > rates[b].open)
                     {
                        hadValidBreak = true;
                        initialBreakPrice = rates[b].close;
                        breakBar = b;
                        break;
                     }
                  }
                  else
                  {
                     if(rates[b].close < g_plan.entryLine && rates[b].close < rates[b].open)
                     {
                        hadValidBreak = true;
                        initialBreakPrice = rates[b].close;
                        breakBar = b;
                        break;
                     }
                  }
               }

               if(hadValidBreak && breakBar > 0)
               {
                  double retracePercent = 0;
                  double currentMove = 0;

                  if(planIsLong)
                  {
                     currentMove = prevClose - initialBreakPrice;
                     double maxMove = rates[breakBar].high - initialBreakPrice;
                     if(maxMove > 0)
                        retracePercent = MathAbs(currentMove) / maxMove;
                  }
                  else
                  {
                     currentMove = initialBreakPrice - prevClose;
                     double maxMove = initialBreakPrice - rates[breakBar].low;
                     if(maxMove > 0)
                        retracePercent = MathAbs(currentMove) / maxMove;
                  }

                  bool retraceAcceptable = (retracePercent <= InpRetraceMaxPercent);
                  bool closingInDirection = planIsLong ? (prevClose > g_plan.entryLine) : (prevClose < g_plan.entryLine);
                  bool bullishCandle = (prevClose > prevOpen);
                  bool bearishCandle = (prevClose < prevOpen);
                  bool candleDirectionOk = planIsLong ? bullishCandle : bearishCandle;

                  if(retraceAcceptable && closingInDirection && candleDirectionOk)
                  {
                     validReac = true;
                     reactionType = StringFormat("RETRACE CONFIRMATION (retrace=%.1f%%)", retracePercent * 100);
                     Print("Smart detection: ", reactionType, " after valid break at bar ", breakBar);
                  }
               }
            }

            // SCALPER IMMEDIATE REACTION
            if(!validReac && g_isScalperActive && ArraySize(rates) >= 2)
            {
               double currOpen = rates[0].open, currHigh = rates[0].high, currLow = rates[0].low, currClose = rates[0].close;
               double currRange = currHigh - currLow;
               if(currRange > _Point)
               {
                  if(planIsLong)
                  {
                     bool currBullish = (currClose > currOpen);
                     double currBodyPct = MathAbs(currClose - currOpen) / currRange;
                     bool currTouched = (currLow <= g_plan.entryLine + touchBuf);

                     double currLowerWick = MathMin(currOpen, currClose) - currLow;
                     bool currRejection = (currLowerWick > MathAbs(currClose - currOpen) * 2.0);

                     if((currBullish && currTouched && currBodyPct >= InpScalperMinBodyPct * 0.8) || currRejection)
                     {
                        validReac = true;
                        reactionType = currRejection ? "IMMEDIATE WICK REJECTION" : "IMMEDIATE BULLISH MOVE";
                        Print("SCALPER: ", reactionType, " on current bar");
                     }
                  }
                  else
                  {
                     bool currBearish = (currClose < currOpen);
                     double currBodyPct = MathAbs(currClose - currOpen) / currRange;
                     bool currTouched = (currHigh >= g_plan.entryLine - touchBuf);

                     double currUpperWick = currHigh - MathMax(currOpen, currClose);
                     bool currRejection = (currUpperWick > MathAbs(currClose - currOpen) * 2.0);

                     if((currBearish && currTouched && currBodyPct >= InpScalperMinBodyPct * 0.8) || currRejection)
                     {
                        validReac = true;
                        reactionType = currRejection ? "IMMEDIATE WICK REJECTION" : "IMMEDIATE BEARISH MOVE";
                        Print("SCALPER: ", reactionType, " on current bar");
                     }
                  }
               }
            }

            if(validReac && g_plan.reactionBarTime != closedBarTime)
            {
               g_plan.reactionConfirmed = true;
               g_plan.reactionBarTime = closedBarTime;
               g_plan.reactionHigh = prevHigh;
               g_plan.reactionLow = prevLow;
               g_plan.reactionTime = closedBarTime;
               Print("Reaction candle confirmed | ", planIsLong ? "BULL" : "BEAR",
                     " | Type: ", reactionType,
                     " | barTime=", TimeToString(closedBarTime, TIME_MINUTES));
               DrawPlanLines();

               if(InpShowDashboard)
                  ShowToast("OK " + reactionType, clrLimeGreen);
            }
         }
      }
      g_plan.lastConfirmBarTime = closedBarTime;
   }

   bool requireReaction = InpRequirePriceReaction;
   if(g_isScalperActive)
   {
      if(!InpRequirePriceReaction)
         requireReaction = false;
   }

   bool immediateEntry = false;
   if(InpImmediateEntryOnStrongSignal && g_plan.score >= InpImmediateMinScore)
   {
      immediateEntry = true;
      if(InpDebugLogs) Print("Immediate entry mode: Strong signal score=", g_plan.score);
   }

   if(!immediateEntry && requireReaction && !g_plan.reactionConfirmed) return;

   bool entryFired = false;
   double breakBuf = GetScalperBreakBuffer(atr);

   if(g_plan.reactionConfirmed)
   {
      if(planIsLong) entryFired = (ask > g_plan.reactionHigh + breakBuf);
      else entryFired = (bid < g_plan.reactionLow - breakBuf);
   }
   else
   {
      if(InpEntryOnBarClose && ArraySize(rates) > 1)
      {
         double prevOpen = rates[1].open, prevHigh = rates[1].high, prevLow = rates[1].low, prevClose = rates[1].close;
         double touchBuf = MathMax(_Point * 2.0, atr * InpEntryLineBufATR * 0.5);
         if(planIsLong) entryFired = (prevLow <= g_plan.entryLine + touchBuf) && (prevClose >= g_plan.entryLine) && (prevClose > prevOpen);
         else entryFired = (prevHigh >= g_plan.entryLine - touchBuf) && (prevClose <= g_plan.entryLine) && (prevClose < prevOpen);
      }
      else if(!InpEntryOnBarClose)
      {
         double entryBuf = atr * InpEntryLineBufATR;
         if(planIsLong) entryFired = (rates[0].low <= g_plan.entryLine + entryBuf) && (ask >= g_plan.entryLine - entryBuf);
         else entryFired = (rates[0].high >= g_plan.entryLine - entryBuf) && (bid <= g_plan.entryLine + entryBuf);
      }
   }

   // IMMEDIATE ENTRY for strong signals
   if(!entryFired && immediateEntry)
   {
      double currentAsk = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
      double currentBid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      double currentPrice = planIsLong ? currentAsk : currentBid;
      double entryBuf = atr * InpEntryLineBufATR * 0.5;

      bool atEntry = planIsLong ?
                     (currentPrice >= g_plan.entryLine - entryBuf) :
                     (currentPrice <= g_plan.entryLine + entryBuf);

      if(atEntry)
      {
         entryFired = true;
         Print("IMMEDIATE ENTRY: Strong signal (score=", g_plan.score, ") executing at price ", currentPrice);
         ShowToast("IMMEDIATE ENTRY! Score=" + IntegerToString(g_plan.score), clrLimeGreen);
      }
      else
      {
         double maxSlippage = atr * 0.5;
         bool priceAcceptable = planIsLong ?
                                 (currentPrice <= g_plan.entryLine + maxSlippage) :
                                 (currentPrice >= g_plan.entryLine - maxSlippage);

         if(priceAcceptable)
         {
            entryFired = true;
            Print("IMMEDIATE ENTRY: Acceptable slippage. Planned=", g_plan.entryLine, " Actual=", currentPrice);
         }
         else
         {
            Print("IMMEDIATE ENTRY SKIPPED: Price moved too far. Planned=", g_plan.entryLine, " Actual=", currentPrice);
            CancelPlan("Price moved away from entry");
         }
      }
   }

   // RETRACEMENT ENTRY
   if(!entryFired && InpAllowRetraceEntry && g_plan.reactionConfirmed)
   {
      entryFired = ShouldEnterOnRetracement(rates, atr, planIsLong, g_plan.entryLine);
      if(entryFired)
         Print("RETRACEMENT ENTRY: Entering on pullback");
   }

   // SCALPER ENTRY
   if(!entryFired && g_isScalperActive && !InpEntryOnBarClose)
   {
      entryFired = CheckScalperEntry(rates, atr, planIsLong, g_plan.entryLine);
      if(entryFired && InpDebugLogs)
         Print("SCALPER: Immediate entry triggered without waiting for bar close");
   }

   if(!entryFired) return;
   if(!IsSpreadOK()) { Print("CheckPlanConfirmation: spread too high at execution time"); return; }

   Print("CheckPlanConfirmation: entry fired | ", planIsLong ? "LONG" : "SHORT", " execRef=", DoubleToString(planIsLong ? ask : bid, _Digits));
   bool placed = PlaceTrade(planIsLong, g_plan.entryLine, g_plan.sl, g_plan.tp1, g_plan.tp2, g_plan.tp3, g_plan.score, g_plan.isConflict);
   if(placed) { ClearPlan(); }
   else Print("CheckPlanConfirmation: order failed, plan retained");
}

//+------------------------------------------------------------------+
//| EVALUATE ENTRY SIGNALS                                           |
//| FIX v5.1:                                                        |
//|   - SL fallback no longer double-applies InpStopsLevelBuffer     |
//|   - LONG branch flattened to mirror SHORT (no nested duplication)|
//+------------------------------------------------------------------+
void EvaluateEntrySignals(const MqlRates &rates[], double atr, double rsi, double adxVal,
                          double diPlus, double diMinus, double emaFast, double emaSlow,
                          double emaTrend, double htfFast, double htfSlow)
{
   datetime curBar = iTime(_Symbol, PERIOD_CURRENT, 0);
   if(curBar == g_lastTradeBarTime) return;
   if(tradingPaused || HasOpenMultiPosition() || g_plan.active) return;
   if(!IsTradingSession()) return;

   int sz = ArraySize(rates);
   if(sz < 10) return;

   double cur = rates[0].close;
   bool emaBullStack = (emaFast > emaSlow && emaSlow > emaTrend);
   bool emaBearStack = (emaFast < emaSlow && emaSlow < emaTrend);
   bool emaLongBias = (emaFast > emaSlow);
   bool emaShortBias = (emaFast < emaSlow);
   bool emaPriceAbove = (cur > emaTrend);
   bool mtfBullish = (htfFast > htfSlow);
   bool mtfBearish = (htfFast < htfSlow);

   UpdateHTFConflictState(emaLongBias, emaShortBias, emaBullStack, emaBearStack, mtfBullish, mtfBearish);

   SniperResult srLong = CalcSniperScore(rates, atr, rsi, adxVal, diPlus, diMinus, emaFast, emaSlow, emaBullStack, emaBearStack, emaLongBias, emaShortBias, emaPriceAbove, mtfBullish, mtfBearish, g_htfConflict, true);
   lastSniperLong = srLong;

   SniperResult srShort = CalcSniperScore(rates, atr, rsi, adxVal, diPlus, diMinus, emaFast, emaSlow, emaBullStack, emaBearStack, emaLongBias, emaShortBias, emaPriceAbove, mtfBullish, mtfBearish, g_htfConflict, false);
   lastSniperShort = srShort;

   double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   if(g_initialDeposit > 0)
   {
      double overallDD = (g_initialDeposit - equity) / g_initialDeposit * 100.0;
      if(overallDD >= InpMaxOverallDDPct)
      {
         tradingPaused = true;
         Print("KILL SWITCH: overall DD ", DoubleToString(overallDD,2), "%");
         if(InpCloseAllOnKill && HasOpenMultiPosition()) { CloseAllMultiPositions(); }
         return;
      }
   }

   double dailyLoss = (dailyStartEquity > 0) ? (dailyStartEquity - equity) / dailyStartEquity * 100.0 : 0.0;
   if(dailyLoss >= InpMaxDailyLossPct) { tradingPaused = true; return; }
   if(tradingPaused) return;

   bool tryLong = false, tryShort = false;
   if(!g_htfConflict)
   {
      tryLong = (srLong.totalScore >= InpMinSniperScore && srLong.tier1Count >= InpMinTier1 && (mtfBullish || emaLongBias));
      tryShort = (srShort.totalScore >= InpMinSniperScore && srShort.tier1Count >= InpMinTier1 && (mtfBearish || emaShortBias));
   }
   else if(InpTradeOnConflict)
   {
      if(!InpConflictSROnly)
      {
         tryLong = (g_conflictLongAllow && srLong.totalScore >= InpConflictMinScore && srLong.tier1Count >= InpMinTier1);
         tryShort = (g_conflictShortAllow && srShort.totalScore >= InpConflictMinScore && srShort.tier1Count >= InpMinTier1);
      }
      else
      {
         tryLong = (g_conflictLongAllow && g_srState.atSupport && srLong.totalScore >= InpConflictMinScore && srLong.tier1Count >= InpMinTier1);
         tryShort = (g_conflictShortAllow && g_srState.atResistance && srShort.totalScore >= InpConflictMinScore && srShort.tier1Count >= InpMinTier1);
      }
   }

   if(tryLong && srLong.hasBearishCHoCH) { Print("Long blocked: bearish CHoCH in bullish structure"); tryLong = false; }
   if(tryShort && srShort.hasBullishCHoCH) { Print("Short blocked: bullish CHoCH in bearish structure"); tryShort = false; }

   if(tryLong && tryShort)
   {
      if(srLong.totalScore > srShort.totalScore) tryShort = false;
      else if(srShort.totalScore > srLong.totalScore) tryLong = false;
      else if(srLong.tier1Count > srShort.tier1Count) tryShort = false;
      else if(srShort.tier1Count > srLong.tier1Count) tryLong = false;
      else
      {
         Print("Ambiguous dual signal on bar ", TimeToString(curBar), " - skipping");
         if(InpSkipAmbiguousDualSignals) return;
         tryShort = false;
      }
   }

   bool longPlaced = false;
   if(tryLong)
   {
      double refPx = cur;
      int dzIdx = (srLong.zoneIdUsed >= 0) ? FindDemandZoneIdxById(srLong.zoneIdUsed) : -1;
      if(dzIdx >= 0 && demandZones[dzIdx].top > 0)
      {
         refPx = demandZones[dzIdx].top;
         Print("LONG: zone-based entry refPx=", DoubleToString(refPx, _Digits));
      }

      double slCalc = CalcLongSL(rates, atr, srLong, refPx);
      if(!IsValidInitialSL(true, slCalc, refPx))
      {
         // FIX v5.1: GetStopsLevelPrice() already includes InpStopsLevelBuffer.
         // Do NOT multiply again.
         slCalc = NormalizeDouble(refPx - GetStopsLevelPrice(), _Digits);
      }

      if(IsValidInitialSL(true, slCalc, refPx))
      {
         double slDist = refPx - slCalc;
         double totalLot = CalcLotSize(slDist, g_htfConflict);
         if(totalLot > 0 && RiskWithinBounds(totalLot, slDist, equity) && ValidateTradeContext(true, refPx, atr))
         {
            double tp1 = refPx + slDist * InpRRMultTP1;
            double tp2 = refPx + slDist * InpRRMultTP2;
            double tp3 = refPx + slDist * InpRRMultTP3;
            if(IsValidInitialTP(true, tp1, refPx))
            {
               double invalidLvl = (dzIdx >= 0) ? demandZones[dzIdx].bottom : 0.0;
               double slDistATR = (atr > 0) ? slDist / atr : 0.0;
               bool planOk = CreateTradePlan(true, totalLot, refPx, slCalc, tp1, tp2, tp3, srLong.totalScore, g_htfConflict, slDistATR, invalidLvl);
               if(planOk) { g_lastTradeBarTime = curBar; longPlaced = true; }
            }
         }
      }
      else
      {
         Print("EvaluateEntrySignals: LONG SL invalid - skip");
      }
   }

   if(!longPlaced && tryShort)
   {
      double refPx = cur;
      int szIdx = (srShort.zoneIdUsed >= 0) ? FindSupplyZoneIdxById(srShort.zoneIdUsed) : -1;
      if(szIdx >= 0 && supplyZones[szIdx].bottom > 0)
      {
         refPx = supplyZones[szIdx].bottom;
         Print("SHORT: zone-based entry refPx=", DoubleToString(refPx, _Digits));
      }

      double slCalc = CalcShortSL(rates, atr, srShort, refPx);
      if(!IsValidInitialSL(false, slCalc, refPx))
      {
         // FIX v5.1: same single-application of buffer
         slCalc = NormalizeDouble(refPx + GetStopsLevelPrice(), _Digits);
         if(!IsValidInitialSL(false, slCalc, refPx))
         {
            Print("EvaluateEntrySignals: SHORT SL invalid - skip");
            return;
         }
      }

      double slDist = slCalc - refPx;
      double totalLot = CalcLotSize(slDist, g_htfConflict);
      if(totalLot > 0 && RiskWithinBounds(totalLot, slDist, equity) && ValidateTradeContext(false, refPx, atr))
      {
         double tp1 = refPx - slDist * InpRRMultTP1;
         double tp2 = refPx - slDist * InpRRMultTP2;
         double tp3 = refPx - slDist * InpRRMultTP3;
         if(IsValidInitialTP(false, tp1, refPx))
         {
            double invalidLvl = (szIdx >= 0) ? supplyZones[szIdx].top : 0.0;
            double slDistATR = (atr > 0) ? slDist / atr : 0.0;
            bool planOk = CreateTradePlan(false, totalLot, refPx, slCalc, tp1, tp2, tp3, srShort.totalScore, g_htfConflict, slDistATR, invalidLvl);
            if(planOk) g_lastTradeBarTime = curBar;
         }
      }
   }
}

bool ValidateTradeContext(bool goLong, double entryPx, double atr)
{
   double cur = SymbolInfoDouble(_Symbol, goLong ? SYMBOL_BID : SYMBOL_ASK);
   double spreadPts = GetSpreadPoints();
   if(spreadPts > InpMaxSpread) return false;
   if(goLong && entryPx > cur + atr * 0.1) { Print("LONG entry too far above current price"); return false; }
   if(!goLong && entryPx < cur - atr * 0.1) { Print("SHORT entry too far below current price"); return false; }
   return true;
}


//+------------------------------------------------------------------+
//| BROKER AND UTILITY FUNCTIONS                                     |
//+------------------------------------------------------------------+
int GetStopsLevelPoints()  { return (int)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL); }
int GetFreezeLevelPoints() { return (int)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_FREEZE_LEVEL); }

double GetStopsLevelPrice()
{
   int pts = GetStopsLevelPoints();
   double raw = pts * _Point;
   double buffered = raw * InpStopsLevelBuffer;
   return MathMax(buffered, 10.0 * _Point);
}

double GetFreezeLevelPrice()
{
   int pts = GetFreezeLevelPoints();
   double raw = pts * _Point;
   double buffered = raw * InpStopsLevelBuffer;
   return MathMax(buffered, 10.0 * _Point);
}

bool IsValidInitialSL(bool isLongDir, double sl, double refPrice)
{
   double minDist = GetStopsLevelPrice();
   double dist = isLongDir ? (refPrice - sl) : (sl - refPrice);
   if(dist < minDist) { return false; }
   return true;
}

bool IsValidInitialTP(bool isLongDir, double tp, double refPrice)
{
   if(tp == 0) return true;
   double minDist = GetStopsLevelPrice();
   double dist = isLongDir ? (tp - refPrice) : (refPrice - tp);
   return (dist >= minDist);
}

bool IsValidStopModification(bool isLongDir, double newSL)
{
   double refPrice = isLongDir ? SymbolInfoDouble(_Symbol, SYMBOL_BID) : SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double minDist = GetFreezeLevelPrice();
   double dist = isLongDir ? (refPrice - newSL) : (newSL - refPrice);
   return (dist >= minDist);
}

bool AdjustSLToBrokerMinimum(bool isLongDir, double referencePrice, double &sl)
{
   double minDist = GetStopsLevelPrice();
   double currentD = isLongDir ? (referencePrice - sl) : (sl - referencePrice);
   if(currentD >= minDist) return true;
   double adjusted = isLongDir ? (referencePrice - minDist) : (referencePrice + minDist);
   if(isLongDir && adjusted >= referencePrice) return false;
   if(!isLongDir && adjusted <= referencePrice) return false;
   sl = NormalizeDouble(adjusted, _Digits);
   return true;
}

void LogBrokerStopLevels()
{
   Print("=== BROKER STOP LEVELS ===");
   Print("  Symbol           : ", _Symbol);
   Print("  StopsLevel  pts  : ", GetStopsLevelPoints());
   Print("  FreezeLevel pts  : ", GetFreezeLevelPoints());
   Print("==========================");
}

bool SafePositionModify(ulong ticket, bool isLongDir, double newSL, double newTP)
{
   if(ticket == 0) return false;
   if(!PositionSelectByTicket(ticket)) return false;

   newSL = NormalizeDouble(newSL, _Digits);
   newTP = NormalizeDouble(newTP, _Digits);

   if(newSL != 0)
   {
      double refPrice = isLongDir ? SymbolInfoDouble(_Symbol, SYMBOL_BID) : SymbolInfoDouble(_Symbol, SYMBOL_ASK);
      if(!IsValidStopModification(isLongDir, newSL))
      {
         if(!AdjustSLToBrokerMinimum(isLongDir, refPrice, newSL))
            return false;
      }
   }

   trade.SetTypeFilling(GetBrokerFillingMode());
   if(!trade.PositionModify(ticket, newSL, newTP))
      return false;

   return true;
}

double NormalizeLot(double lot)
{
   double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double stepLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   if(lot < minLot) return 0.0;
   if(lot > maxLot) lot = maxLot;
   if(stepLot > 0.0) lot = MathFloor(lot / stepLot) * stepLot;
   return NormalizeDouble(lot, GetLotDigits());
}

bool PriceInZone(double price, double top, double bottom, double buf)
{
   return (price <= top + buf && price >= bottom - buf);
}

double CalcVolumeSMA(const MqlRates &rates[], int period)
{
   int sz = MathMin(ArraySize(rates), period);
   if(sz <= 0) return 0;
   double sum = 0;
   for(int i = 0; i < sz; i++) sum += (double)rates[i].tick_volume;
   return sum / sz;
}

bool IsTradingSession()
{
   if(!InpUseSessionFilter) return true;
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   int hhmm = dt.hour * 100 + dt.min;
   bool in1 = (InpSession1Start <= InpSession1End) ? (hhmm >= InpSession1Start && hhmm < InpSession1End) : (hhmm >= InpSession1Start || hhmm < InpSession1End);
   bool in2 = (InpSession2Start <= InpSession2End) ? (hhmm >= InpSession2Start && hhmm < InpSession2End) : (hhmm >= InpSession2Start || hhmm < InpSession2End);
   if(InpBlockFridayClose) { if(dt.day_of_week == 5 && hhmm >= 2000) return false; if(dt.day_of_week == 0 && hhmm < 2200) return false; }
   return in1 || in2;
}

ulong GetOurPositionTicket()
{
   int total = PositionsTotal();
   for(int i = 0; i < total; i++)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      if(!PositionSelectByTicket(ticket)) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      if(PositionGetInteger(POSITION_MAGIC) != (long)InpMagicNumber) continue;
      return ticket;
   }
   return 0;
}

bool HasOpenPosition() { return GetOurPositionTicket() > 0; }
bool RefreshOpenPositionState() { return HasOpenPosition(); }
bool SelectAndRefreshOurPosition() { return HasOpenPosition(); }
bool HasConfirmedOpenPosition() { return HasOpenPosition(); }

ulong ResolveLivePositionTicket(int retries = 10, int sleepMs = 100)
{
   for(int i = 0; i < retries; i++)
   {
      ulong posTicket = GetOurPositionTicket();
      if(posTicket > 0) return posTicket;
      Sleep(sleepMs);
   }
   return 0;
}

int GetLotDigits()
{
   double stepLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   if(stepLot <= 0.0) return 2;
   int digits = 0;
   while(stepLot < 1.0 && digits < 8) { stepLot *= 10.0; digits++; }
   return digits;
}

bool IsSpreadOK()
{
   double spreadPts = GetSpreadPoints();
   return (spreadPts <= InpMaxSpread);
}

//+------------------------------------------------------------------+
//| FIX v5.1: SendPushAlert now respects all alert input flags       |
//+------------------------------------------------------------------+
void SendPushAlert(string msg)
{
   Print("[SDS] ", msg);

   static datetime lastSent = 0;
   if(TimeCurrent() - lastSent < 60) return;
   lastSent = TimeCurrent();

   if(InpEnableAlerts)
      Alert(msg);

   if(InpSendPush)
      SendNotification(msg);

   if(InpEnableEmail)
      SendMail("S&D Sniper EA - " + _Symbol, msg);
}

void LogTrade(string direction, double entry, double sl, double tp1, double lots, string notes)
{
   if(!InpEnableLogging) return;
   string fname = "SDS_EA_" + _Symbol + ".csv";
   int fh = FileOpen(fname, FILE_WRITE|FILE_READ|FILE_CSV|FILE_SHARE_READ);
   if(fh == INVALID_HANDLE) return;
   FileSeek(fh, 0, SEEK_END);
   string row = TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS) + "," + direction + "," + DoubleToString(entry, _Digits) + "," + DoubleToString(sl, _Digits) + "," + DoubleToString(tp1, _Digits) + "," + DoubleToString(lots, 2) + "," + IntegerToString((int)InpMagicNumber) + "," + notes;
   FileWriteString(fh, row + "\n");
   FileClose(fh);
}

void LogInfo(string tag, string msg) { Print("[", tag, "] ", msg); }
void LogWarn(string tag, string msg) { Print("[WARN][", tag, "] ", msg); }
void LogErr(string tag, string msg)  { Print("[ERR][", tag, "] ", msg); }
void DebugLog(string tag, string msg) { if(InpDebugLogs) Print("[DBG][", tag, "] ", msg); }

bool ValidateBrokerSettings()
{
   double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double stepLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double tickVal = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double tickSz = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(minLot <= 0 || maxLot <= 0) { Print("ERR: Invalid lot constraints"); return false; }
   if(stepLot <= 0) { Print("ERR: Invalid lot step"); return false; }
   if(tickVal <= 0 || tickSz <= 0) { Print("ERR: Invalid tick info"); return false; }
   Print("Broker OK | MinLot:", minLot, " MaxLot:", maxLot, " TickVal:", tickVal, " Digits:", _Digits);
   return true;
}

ENUM_ORDER_TYPE_FILLING GetBrokerFillingMode()
{
   int fm = (int)SymbolInfoInteger(_Symbol, SYMBOL_FILLING_MODE);
   if((fm & SYMBOL_FILLING_IOC) != 0) return ORDER_FILLING_IOC;
   if((fm & SYMBOL_FILLING_FOK) != 0) return ORDER_FILLING_FOK;
   return ORDER_FILLING_RETURN;
}

bool RiskWithinBounds(double lot, double dist, double equity)
{
   if(lot <= 0 || dist <= 0 || equity <= 0) return false;
   double tickVal = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tickSize <= 0 || tickVal <= 0) return false;
   double riskAmt = lot * (dist / tickSize) * tickVal;
   return riskAmt <= equity * InpMaxRiskPct / 100.0;
}

//+------------------------------------------------------------------+
//| STATE PERSISTENCE                                                |
//+------------------------------------------------------------------+
string GetStateFileName() { return "SDS_STATE_" + _Symbol + "_" + IntegerToString((int)InpMagicNumber) + ".bin"; }

void SaveStateToFile()
{
   string fn = GetStateFileName();
   int fh = FileOpen(fn, FILE_WRITE|FILE_BIN|FILE_COMMON);
   if(fh == INVALID_HANDLE) return;
   FileWriteInteger(fh, STATE_FILE_VERSION);
   FileWriteInteger(fh, g_mpTrade.active);
   FileWriteLong(fh, (long)g_mpTrade.entryTime);
   FileWriteInteger(fh, g_mpTrade.isLong);
   FileWriteLong(fh, (long)g_mpTrade.pos1Ticket);
   FileWriteLong(fh, (long)g_mpTrade.pos2Ticket);
   FileWriteLong(fh, (long)g_mpTrade.pos3Ticket);
   FileWriteLong(fh, (long)g_mpTrade.pos1Id);
   FileWriteLong(fh, (long)g_mpTrade.pos2Id);
   FileWriteLong(fh, (long)g_mpTrade.pos3Id);
   FileWriteDouble(fh, g_mpTrade.entryPrice);
   FileWriteDouble(fh, g_mpTrade.slPrice);
   FileWriteDouble(fh, g_mpTrade.tp1Price);
   FileWriteDouble(fh, g_mpTrade.tp2Price);
   FileWriteDouble(fh, g_mpTrade.tp3Price);
   FileWriteDouble(fh, g_mpTrade.lotPerPosition);
   FileWriteInteger(fh, g_mpTrade.tp1Hit);
   FileWriteInteger(fh, g_mpTrade.tp2Hit);
   FileWriteInteger(fh, g_mpTrade.tp3Hit);
   FileWriteInteger(fh, g_mpTrade.pos1Closed);
   FileWriteInteger(fh, g_mpTrade.pos2Closed);
   FileWriteInteger(fh, g_mpTrade.pos3Closed);
   FileWriteInteger(fh, g_mpTrade.beMoved);
   FileWriteInteger(fh, g_mpTrade.trailMoved);
   FileWriteInteger(fh, g_mpTrade.score);
   FileWriteInteger(fh, g_mpTrade.isConflictTrade);
   FileWriteDouble(fh, g_mpTrade.realizedPnL);
   FileWriteInteger(fh, g_mpTrade.finalized);
   FileWriteDouble(fh, g_mpTrade.initialRiskMoney);
   FileWriteLong(fh, (long)g_mpTrade.openStartTime);
   FileWriteInteger(fh, totalTrades);
   FileWriteInteger(fh, winTrades);
   FileWriteInteger(fh, consLosses);
   FileWriteInteger(fh, consWins);
   FileWriteDouble(fh, peakEquity);
   FileWriteDouble(fh, maxDrawdown);
   FileWriteDouble(fh, g_perf.maxDD);
   FileWriteDouble(fh, g_perf.peakEquity);
   FileWriteInteger(fh, g_perf.maxConsecWins);
   FileWriteInteger(fh, g_perf.maxConsecLosses);
   FileWriteInteger(fh, g_perf.beTrades);
   FileWriteDouble(fh, g_initialDeposit);
   FileWriteLong(fh, (long)g_lastResetDate);
   FileWriteDouble(fh, dailyStartEquity);
   FileWriteInteger(fh, tradingPaused);
   FileWriteDouble(fh, g_perf.todayPnL);
   FileWriteInteger(fh, g_perf.todayTrades);
   FileWriteInteger(fh, g_perf.todayWins);
   int pSz = ArraySize(pnlHistory);
   FileWriteInteger(fh, pSz);
   for(int i = 0; i < pSz; i++) FileWriteDouble(fh, pnlHistory[i]);
   FileClose(fh);
}

void LoadStateFromFile()
{
   string fn = GetStateFileName();
   if(!FileIsExist(fn, FILE_COMMON)) return;
   int fh = FileOpen(fn, FILE_READ|FILE_BIN|FILE_COMMON);
   if(fh == INVALID_HANDLE) return;
   int ver = (int)FileReadInteger(fh);
   if(ver != STATE_FILE_VERSION)
   {
      Print("WARNING: State file version mismatch (found:", ver, " expected:", STATE_FILE_VERSION, ")");
      FileClose(fh);
      return;
   }
   g_mpTrade.active = (bool)FileReadInteger(fh);
   g_mpTrade.entryTime = (datetime)FileReadLong(fh);
   g_mpTrade.isLong = (bool)FileReadInteger(fh);
   g_mpTrade.pos1Ticket = (ulong)FileReadLong(fh);
   g_mpTrade.pos2Ticket = (ulong)FileReadLong(fh);
   g_mpTrade.pos3Ticket = (ulong)FileReadLong(fh);
   g_mpTrade.pos1Id = (ulong)FileReadLong(fh);
   g_mpTrade.pos2Id = (ulong)FileReadLong(fh);
   g_mpTrade.pos3Id = (ulong)FileReadLong(fh);
   g_mpTrade.entryPrice = FileReadDouble(fh);
   g_mpTrade.slPrice = FileReadDouble(fh);
   g_mpTrade.tp1Price = FileReadDouble(fh);
   g_mpTrade.tp2Price = FileReadDouble(fh);
   g_mpTrade.tp3Price = FileReadDouble(fh);
   g_mpTrade.lotPerPosition = FileReadDouble(fh);
   g_mpTrade.tp1Hit = (bool)FileReadInteger(fh);
   g_mpTrade.tp2Hit = (bool)FileReadInteger(fh);
   g_mpTrade.tp3Hit = (bool)FileReadInteger(fh);
   g_mpTrade.pos1Closed = (bool)FileReadInteger(fh);
   g_mpTrade.pos2Closed = (bool)FileReadInteger(fh);
   g_mpTrade.pos3Closed = (bool)FileReadInteger(fh);
   g_mpTrade.beMoved = (bool)FileReadInteger(fh);
   g_mpTrade.trailMoved = (bool)FileReadInteger(fh);
   g_mpTrade.score = (int)FileReadInteger(fh);
   g_mpTrade.isConflictTrade = (bool)FileReadInteger(fh);
   g_mpTrade.realizedPnL = FileReadDouble(fh);
   g_mpTrade.finalized = (bool)FileReadInteger(fh);
   g_mpTrade.initialRiskMoney = FileReadDouble(fh);
   g_mpTrade.openStartTime = (datetime)FileReadLong(fh);
   totalTrades = (int)FileReadInteger(fh);
   winTrades = (int)FileReadInteger(fh);
   consLosses = (int)FileReadInteger(fh);
   consWins = (int)FileReadInteger(fh);
   peakEquity = FileReadDouble(fh);
   maxDrawdown = FileReadDouble(fh);
   g_perf.maxDD = FileReadDouble(fh);
   g_perf.peakEquity = FileReadDouble(fh);
   g_perf.maxConsecWins = (int)FileReadInteger(fh);
   g_perf.maxConsecLosses = (int)FileReadInteger(fh);
   g_perf.beTrades = (int)FileReadInteger(fh);
   g_initialDeposit = FileReadDouble(fh);
   g_lastResetDate = (datetime)FileReadLong(fh);
   dailyStartEquity = FileReadDouble(fh);
   tradingPaused = (bool)FileReadInteger(fh);
   g_perf.todayPnL = FileReadDouble(fh);
   g_perf.todayTrades = (int)FileReadInteger(fh);
   g_perf.todayWins = (int)FileReadInteger(fh);
   int pSz = (int)FileReadInteger(fh);
   if(pSz > 0 && pSz < 100000)
   {
      ArrayResize(pnlHistory, pSz);
      for(int i = 0; i < pSz; i++) pnlHistory[i] = FileReadDouble(fh);
   }
   g_dailyStartEquity = dailyStartEquity;
   g_tradingPaused = tradingPaused;
   SyncLegacyFromMultiPosition();
   FileClose(fh);
   Print("State loaded | Trades:", totalTrades, " Wins:", winTrades);
}

//+------------------------------------------------------------------+
//| Record Trade Close                                               |
//| FIX v5.1: g_closeRecorded reset is handled at OPEN time so       |
//|          subsequent closes are recorded.                         |
//+------------------------------------------------------------------+
void RecordTradeClose(double closedPnL, string result)
{
   if(g_closeRecorded) { Print("WARNING: Trade close already recorded - skipping duplicate"); return; }
   g_closeRecorded = true;
   g_closeRetryCount = 0;
   totalTrades++;

   double beThreshold = 0.01;
   if(g_mpTrade.initialRiskMoney > 0.0)
      beThreshold = MathMax(0.01, g_mpTrade.initialRiskMoney * 0.02);

   bool isWin = (closedPnL > beThreshold);
   bool isBE = (MathAbs(closedPnL) <= beThreshold);

   if(isBE) { g_perf.beTrades++; result = "BE"; }
   if(isWin) { winTrades++; consWins++; consLosses = 0; }
   else if(!isBE) { consLosses++; consWins = 0; }

   g_consWins = consWins;
   g_consLosses = consLosses;
   g_tradingPaused = tradingPaused;

   if(consWins > g_perf.maxConsecWins) g_perf.maxConsecWins = consWins;
   if(consLosses > g_perf.maxConsecLosses) g_perf.maxConsecLosses = consLosses;

   int pSz = ArraySize(pnlHistory);
   ArrayResize(pnlHistory, pSz + 1);
   pnlHistory[pSz] = closedPnL;
   g_perf.todayPnL += closedPnL;
   g_perf.todayTrades++;
   if(isWin) g_perf.todayWins++;

   if(entryTime > 0 && entryPrice > 0)
   {
      TradeBox tb; ZeroMemory(tb);
      tb.entry = entryPrice;
      tb.sl = slPrice;
      tb.tp1 = tp1Price;
      tb.tp2 = tp2Price;
      tb.tp3 = tp3Price;
      tb.entryTime = entryTime;
      tb.exitTime = TimeCurrent();
      tb.isLong = isLong;
      tb.result = result;
      tb.lots = g_initialLots;
      tb.score = g_mpTrade.score;
      int n = ArraySize(tradeBoxes);
      ArrayResize(tradeBoxes, n + 1);
      tradeBoxes[n] = tb;
      // FIX v5.1: bound history
      TrimTradeBoxes();
   }

   Print("TRADE CLOSED | PnL=", DoubleToString(closedPnL, 2), " Result=", result, " Total=", totalTrades, " Wins=", winTrades);

   if(consLosses >= InpConsLossLimit)
   {
      tradingPaused = true;
      g_tradingPaused = tradingPaused;
      Print("TRADING PAUSED: consecutive loss limit (", consLosses, ")");
      SendPushAlert("EA PAUSED: " + IntegerToString(consLosses) + " consecutive losses");
   }

   ZeroMemory(g_mpTrade);
   ResetLegacyTradeState();
   SaveStateToFile();
}

bool ValidateInputs()
{
   if(InpRiskPct <= 0.0 || InpMaxRiskPct <= 0.0 || InpRiskPct > InpMaxRiskPct) { Print("CONFIG ERROR: Invalid risk settings"); return false; }
   if(InpRRMultTP1 <= 0 || InpRRMultTP2 <= InpRRMultTP1 || InpRRMultTP3 <= InpRRMultTP2) { Print("CONFIG ERROR: TP RR multipliers must satisfy TP1 < TP2 < TP3"); return false; }
   if(InpPlanExpireBars < 1) { Print("CONFIG ERROR: InpPlanExpireBars must be >= 1"); return false; }
   if(InpConflictLotMul <= 0.0 || InpConflictLotMul > 1.0) { Print("CONFIG ERROR: InpConflictLotMul must be > 0 and <= 1"); return false; }
   if(InpBEBufferATR < 0.0) { Print("CONFIG ERROR: InpBEBufferATR must be >= 0"); return false; }
   int maxScore = InpTier1Weight * 4 + InpTier2Weight * 3 + InpTier3Weight * 3;
   if(InpMinSniperScore > maxScore) { Print("CONFIG ERROR: InpMinSniperScore exceeds max possible score"); return false; }
   if(InpSLMinATR <= 0 || InpSLMaxATR <= 0 || InpSLMinATR >= InpSLMaxATR) { Print("CONFIG ERROR: Invalid SL ATR settings"); return false; }
   if(InpStopsLevelBuffer < 1.0) { Print("CONFIG WARNING: InpStopsLevelBuffer < 1.0 may cause broker rejection"); }
   if(InpMaxSpread <= 0) { Print("CONFIG ERROR: InpMaxSpread must be > 0"); return false; }

   if(InpForceScalperMode && InpEntryOnBarClose)
   {
      Print("WARNING: Scalper mode works best with InpEntryOnBarClose = false");
   }

   return true;
}

//+------------------------------------------------------------------+
//| REFRESH INDICATOR CACHE                                          |
//+------------------------------------------------------------------+
bool RefreshIndicatorCache(double &atr, double &rsi, double &adxVal, double &diPlus, double &diMinus, double &emaFast, double &emaSlow, double &emaTrend, double &htfFast, double &htfSlow)
{
   datetime curBar = iTime(_Symbol, PERIOD_CURRENT, 0);
   if(curBar == g_indCacheBar && g_cATR > 0) { atr = g_cATR; rsi = g_cRSI; adxVal = g_cADX; diPlus = g_cDIP; diMinus = g_cDIM; emaFast = g_cEMAf; emaSlow = g_cEMAs; emaTrend = g_cEMAt; htfFast = g_cHTFf; htfSlow = g_cHTFs; return true; }
   double aBuf[2], rBuf[2], adxBuf[2], dipBuf[2], dimBuf[2], efBuf[2], esBuf[2], etBuf[2], hfBuf[2], hsBuf[2];
   if(CopyBuffer(hATR, 0, 0, 2, aBuf) != 2) return false;
   if(CopyBuffer(hRSI, 0, 0, 2, rBuf) != 2) return false;
   if(CopyBuffer(hADX, 0, 0, 2, adxBuf) != 2) return false;
   if(CopyBuffer(hADX, 1, 0, 2, dipBuf) != 2) return false;
   if(CopyBuffer(hADX, 2, 0, 2, dimBuf) != 2) return false;
   if(CopyBuffer(hEMAFast, 0, 0, 2, efBuf) != 2) return false;
   if(CopyBuffer(hEMASlow, 0, 0, 2, esBuf) != 2) return false;
   if(CopyBuffer(hEMATrend, 0, 0, 2, etBuf) != 2) return false;
   if(CopyBuffer(hHTFEMAFast, 0, 0, 2, hfBuf) != 2) return false;
   if(CopyBuffer(hHTFEMASlow, 0, 0, 2, hsBuf) != 2) return false;
   g_cATR = aBuf[0]; g_cRSI = rBuf[0]; g_cADX = adxBuf[0]; g_cDIP = dipBuf[0]; g_cDIM = dimBuf[0];
   g_cEMAf = efBuf[0]; g_cEMAs = esBuf[0]; g_cEMAt = etBuf[0]; g_cHTFf = hfBuf[0]; g_cHTFs = hsBuf[0];
   g_indCacheBar = curBar;
   atr = g_cATR; rsi = g_cRSI; adxVal = g_cADX; diPlus = g_cDIP; diMinus = g_cDIM;
   emaFast = g_cEMAf; emaSlow = g_cEMAs; emaTrend = g_cEMAt; htfFast = g_cHTFf; htfSlow = g_cHTFs;
   return true;
}


//+------------------------------------------------------------------+
//| ONTRADETRANSACTION - Primary basket close handler                |
//+------------------------------------------------------------------+
void OnTradeTransaction(const MqlTradeTransaction &trans,
                        const MqlTradeRequest &request,
                        const MqlTradeResult &result)
{
   if(trans.type != TRADE_TRANSACTION_DEAL_ADD)
      return;

   if(trans.deal == 0)
      return;

   HandleCloseDealTransaction(trans.deal);
}

//+------------------------------------------------------------------+
//| ONINIT                                                           |
//+------------------------------------------------------------------+
int OnInit()
{
   Print("=== S&D Sniper EA v5.1 MULTI-POSITION + ENHANCED DASHBOARD ===");
   Print("=== AUTO SCALPER FOR GOLD (M1/M3/M5) ===");
   Print("=== TRANSACTION-BASED CLOSE SYSTEM ===");
   Print("=== ADVANCED ENTRY CONFIRMATION ACTIVE ===");
   Print("=== STALE PLAN DETECTION ACTIVE ===");
   Print("=== v5.1 BUG FIXES APPLIED ===");

   if(!ValidateInputs()) return INIT_FAILED;
   if(InpSLMinATR >= InpSLMaxATR) { Print("CONFIG ERROR: InpSLMinATR (", InpSLMinATR, ") >= InpSLMaxATR (", InpSLMaxATR, ")"); return INIT_FAILED; }
   LogBrokerStopLevels();
   if(!ValidateBrokerSettings()) return INIT_FAILED;

   if(!IsHedgingAccount())
   {
      Print("INIT FAILED: Multi-position mode requires hedging account");
      return INIT_FAILED;
   }

   prefix = "SDEA_" + _Symbol + "_" + IntegerToString(Period()) + "_" + IntegerToString((int)InpMagicNumber) + "_";
   g_activeBoxPfx = prefix + "ATB_";

   if(g_initialDeposit <= 0.0) g_initialDeposit = AccountInfoDouble(ACCOUNT_BALANCE);
   g_cachedEquity = AccountInfoDouble(ACCOUNT_EQUITY);
   g_cachedBalance = AccountInfoDouble(ACCOUNT_BALANCE);
   g_dailyStartEquity = g_cachedEquity;
   g_peakEquity = g_cachedEquity;

   hEMAFast = iMA(_Symbol, PERIOD_CURRENT, InpEMAFast, 0, MODE_EMA, PRICE_CLOSE);
   hEMASlow = iMA(_Symbol, PERIOD_CURRENT, InpEMASlow, 0, MODE_EMA, PRICE_CLOSE);
   hEMATrend = iMA(_Symbol, PERIOD_CURRENT, InpEMATrend, 0, MODE_EMA, PRICE_CLOSE);
   hATR = iATR(_Symbol, PERIOD_CURRENT, InpATRPeriod);
   hRSI = iRSI(_Symbol, PERIOD_CURRENT, InpRSIPeriod, PRICE_CLOSE);
   hADX = iADX(_Symbol, PERIOD_CURRENT, InpADXPeriod);
   hHTFEMAFast = iMA(_Symbol, InpHTF, InpEMAFast, 0, MODE_EMA, PRICE_CLOSE);
   hHTFEMASlow = iMA(_Symbol, InpHTF, InpEMASlow, 0, MODE_EMA, PRICE_CLOSE);

   if(hEMAFast == INVALID_HANDLE || hEMASlow == INVALID_HANDLE || hEMATrend == INVALID_HANDLE || hATR == INVALID_HANDLE || hRSI == INVALID_HANDLE || hADX == INVALID_HANDLE || hHTFEMAFast == INVALID_HANDLE || hHTFEMASlow == INVALID_HANDLE) { Print("INIT FAILED: indicator handle creation error"); return INIT_FAILED; }

   trade.SetExpertMagicNumber(InpMagicNumber);
   trade.SetDeviationInPoints(InpMaxSlippage);
   trade.SetTypeFilling(GetBrokerFillingMode());

   ZeroMemory(ms);
   ZeroMemory(g_fibState);
   ZeroMemory(g_srState);
   ResetTradePlan(g_plan);
   ZeroMemory(g_perf);
   ZeroMemory(lastSniperLong);
   ZeroMemory(lastSniperShort);
   ResetMultiPositionTrade();

   LoadStateFromFile();
   SyncLegacyFromMultiPosition();

   if(g_lastResetDate == 0)
      ResetDailyStats();
   else
      CheckDailyReset();

   g_isScalperActive = IsScalperActive();
   if(g_isScalperActive)
   {
      Print("=== SCALPER MODE AUTO-ACTIVATED ===");
      Print("  Symbol: ", _Symbol);
      Print("  Timeframe: ", EnumToString(Period()));
      Print("  Faster entries enabled for Gold scalping");
   }

   if(g_perf.peakEquity <= 0.0) g_perf.peakEquity = g_cachedEquity;
   if(peakEquity <= 0.0) peakEquity = g_cachedEquity;

   // FIX v5.1: ensure flag is fresh on startup
   g_closeRecorded = false;
   g_closeRetryCount = 0;
   g_lastDashDraw = 0;
   g_dashInitialized = false;

   ArrayResize(demandZones, 0); ArrayResize(supplyZones, 0); ArrayResize(orderBlocks, 0);
   ArrayResize(fvgZones, 0); ArrayResize(liquidityLevels, 0); ArrayResize(srLevels, 0);
   ArrayResize(paPatterns, 0); ArrayResize(swingPoints, 0);
   // tradeBoxes preserved across reload (state is from disk persistence)

   g_lastManageBar = 0; g_lastPhase0Bar = 0; g_lastPhase1Bar = 0; g_lastPhase2Bar = 0;
   g_lastTradeBarTime = 0; g_indCacheBar = 0; lastBarTime = 0; lastRedrawTime = 0;
   lastSignalBarTime = 0; lastHeavyDrawBar = 0;

   CleanupAllObjects();
   Print("=== S&D Sniper EA v5.1 READY ===");
   Print("=== MULTI-POSITION SCALING VERSION WITH ENHANCED DASHBOARD ===");
   Print("=== TRANSACTION-BASED CLOSE SYSTEM ACTIVE ===");
   Print("=== ADVANCED ENTRY: PIN BARS, RETRACEMENTS, REJECTIONS ===");
   Print("=== STALE PLAN AUTO-CANCELLATION ACTIVE ===");
   if(g_isScalperActive)
      Print("=== AUTO SCALPER ACTIVE - Fast entries for Gold ===");
   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| ONDEINIT                                                         |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   Print("OnDeinit reason=", reason);
   SaveStateToFile();
   CleanupAllObjects();
   int handles[] = { hEMAFast, hEMASlow, hEMATrend, hATR, hRSI, hADX, hHTFEMAFast, hHTFEMASlow };
   int hSz = ArraySize(handles);
   for(int i = 0; i < hSz; i++) if(handles[i] != INVALID_HANDLE) IndicatorRelease(handles[i]);
   ChartRedraw(0);
}

//+------------------------------------------------------------------+
//| ONTRADE - Lightweight sync only, no finalization                 |
//+------------------------------------------------------------------+
void OnTrade()
{
   g_cachedEquity = AccountInfoDouble(ACCOUNT_EQUITY);
   g_cachedBalance = AccountInfoDouble(ACCOUNT_BALANCE);

   if(g_mpTrade.active)
   {
      if(g_mpTrade.pos1Ticket != 0 && !PositionSelectByTicket(g_mpTrade.pos1Ticket))
         g_mpTrade.pos1Closed = true;

      if(g_mpTrade.pos2Ticket != 0 && !PositionSelectByTicket(g_mpTrade.pos2Ticket))
         g_mpTrade.pos2Closed = true;

      if(g_mpTrade.pos3Ticket != 0 && !PositionSelectByTicket(g_mpTrade.pos3Ticket))
         g_mpTrade.pos3Closed = true;
   }

   CheckDailyReset();
}

//+------------------------------------------------------------------+
//| MANAGE TRADE (wrapper)                                           |
//+------------------------------------------------------------------+
void ManageTrade(const MqlRates &rates[], double atr) { ManageMultiPositionTrade(atr); SyncLegacyFromMultiPosition(); }

//+------------------------------------------------------------------+
//| FULL REDRAW (wrapper)                                            |
//| FIX v5.1: pass spread in POINTS instead of price difference      |
//+------------------------------------------------------------------+
void DoFullRedraw(const MqlRates &rates[], double atr, double rsi, double adxVal, double diPlus, double diMinus, double emaFast, double emaSlow, double emaTrend, double htfFast, double htfSlow)
{
   double spreadPts = GetSpreadPoints();
   double volSMA = CalcVolumeSMA(rates, InpVolSMAPeriod);
   double curVol = (ArraySize(rates) > 0) ? (double)rates[0].tick_volume : 0;
   bool emaBullStack = (emaFast > emaSlow && emaSlow > emaTrend);
   bool emaBearStack = (emaFast < emaSlow && emaSlow < emaTrend);
   bool emaLongBias = (emaFast > emaSlow);
   bool emaShortBias = (emaFast < emaSlow);
   bool mtfBullish = (htfFast > htfSlow);
   bool mtfBearish = (htfFast < htfSlow);
   UpdateHTFConflictState(emaLongBias, emaShortBias, emaBullStack, emaBearStack, mtfBullish, mtfBearish);
   if(InpShowDashboard) DrawDashboard(atr, rsi, adxVal, diPlus, diMinus, emaFast, emaSlow, emaBullStack, emaBearStack, emaLongBias, emaShortBias, mtfBullish, mtfBearish, g_htfConflict, volSMA, curVol, spreadPts);
   if(InpShowEMA) DrawEMALines(emaFast, emaSlow, emaTrend);
   if(InpShowZones) DrawZones();
   if(InpShowOBs) DrawOrderBlocks();
   if(InpShowFVG) DrawFVG();
   if(InpShowMS) DrawMarketStructure();
   if(InpShowSR) DrawSRLevels();
   if(InpShowFib) DrawFibLevels();
   if(InpShowLiquidity) DrawLiquidity();
   if(InpShowPA) DrawPAShapes();
   if(InpShowTradeBoxes) DrawTradeBoxes();
   if(InpShowPnLCurve) DrawPnLCurve();
   if(g_plan.active) DrawPlanLines();
   ChartRedraw(0);
}

//+------------------------------------------------------------------+
//| ONTICK - MAIN ENTRY POINT                                        |
//+------------------------------------------------------------------+
void OnTick()
{
   g_cachedEquity = AccountInfoDouble(ACCOUNT_EQUITY);
   g_cachedBalance = AccountInfoDouble(ACCOUNT_BALANCE);
   double eq = g_cachedEquity;
   if(eq > peakEquity) peakEquity = eq;
   if(eq > g_perf.peakEquity) g_perf.peakEquity = eq;
   if(eq > g_peakEquity) g_peakEquity = eq;
   CheckDailyReset();

   static datetime lastScalperCheck = 0;
   if(TimeCurrent() - lastScalperCheck >= 60)
   {
      bool wasActive = g_isScalperActive;
      g_isScalperActive = IsScalperActive();
      if(wasActive != g_isScalperActive && InpDebugLogs)
      {
         Print("Scalper mode changed: ", g_isScalperActive ? "ACTIVE" : "INACTIVE");
         if(g_isScalperActive)
            Print("  - Faster entries for Gold on M1/M3/M5");
      }
      lastScalperCheck = TimeCurrent();
   }

   // Check for stale plans on every tick
   if(g_plan.active && !HasOpenMultiPosition() && InpAutoCancelStalePlans)
   {
      if(IsPlanStale(g_lastATR))
      {
         CancelPlan("Plan stale - immediate cancellation");
      }
   }

   MqlRates rates[];
   ArraySetAsSeries(rates, true);
   int copied = CopyRates(_Symbol, PERIOD_CURRENT, 0, InpLookback + 10, rates);
   if(copied < 10) return;

   double atr = 0, rsi = 0, adxVal = 0, diPlus = 0, diMinus = 0;
   double emaFast = 0, emaSlow = 0, emaTrend = 0, htfFast = 0, htfSlow = 0;
   if(!RefreshIndicatorCache(atr, rsi, adxVal, diPlus, diMinus, emaFast, emaSlow, emaTrend, htfFast, htfSlow)) return;
   if(atr <= 0) return;
   g_lastATR = atr;

   datetime curBar = iTime(_Symbol, PERIOD_CURRENT, 0);
   bool newBar = (curBar != lastBarTime);
   if(newBar) lastBarTime = curBar;

   if(newBar)
   {
      UpdateSwingPoints(rates, atr);
      UpdateMarketStructure(rates, atr);
      RebuildZones(rates, atr);
      UpdateZoneActiveStatus(rates, atr);
      CheckZoneMitigation(rates, atr);
      AnalyseOrderBlocks(rates, atr);
      AnalyseFVG(rates);
      AnalyseLiquidity(rates, atr);
      AnalysePAPatterns(rates);
      UpdateSRLevels(rates, atr);
      UpdateSRState(rates, atr);
      UpdateFibState(rates, atr);
   }

   double curPrice = rates[0].close;
   double approachBuf = atr * InpSRProximityATR;
   g_inDemandApproach = false; g_approachDemandIdx = -1;
   int dSz = ArraySize(demandZones);
   for(int i = 0; i < dSz; i++) { if(!demandZones[i].active || demandZones[i].mitigated) continue; if(curPrice >= demandZones[i].bottom - approachBuf && curPrice <= demandZones[i].top + approachBuf * 3) { g_inDemandApproach = true; g_approachDemandIdx = i; break; } }
   g_inSupplyApproach = false; g_approachSupplyIdx = -1;
   int sSz = ArraySize(supplyZones);
   for(int i = 0; i < sSz; i++) { if(!supplyZones[i].active || supplyZones[i].mitigated) continue; if(curPrice <= supplyZones[i].top + approachBuf && curPrice >= supplyZones[i].bottom - approachBuf * 3) { g_inSupplyApproach = true; g_approachSupplyIdx = i; break; } }

   ManageTrade(rates, atr);
   if(g_plan.active && !HasOpenMultiPosition()) CheckPlanConfirmation(rates, atr);
   if(newBar && !HasOpenMultiPosition() && !g_plan.active) EvaluateEntrySignals(rates, atr, rsi, adxVal, diPlus, diMinus, emaFast, emaSlow, emaTrend, htfFast, htfSlow);

   datetime now = TimeCurrent();
   if(now - lastRedrawTime >= (datetime)InpLightRedrawSec) { lastRedrawTime = now; DoFullRedraw(rates, atr, rsi, adxVal, diPlus, diMinus, emaFast, emaSlow, emaTrend, htfFast, htfSlow); }
   else { if(g_mpTrade.active) UpdateActiveTradeBox(); if(g_plan.active) DrawPlanLines(); }
}

//+------------------------------------------------------------------+
//| ONCHARTEVENT - Keyboard shortcuts                                |
//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id != CHARTEVENT_KEYDOWN) return;
   switch((int)lparam)
   {
      case 80: // 'P'
         tradingPaused = !tradingPaused;
         g_tradingPaused = tradingPaused;
         Print(tradingPaused ? "EA PAUSED by user" : "EA RESUMED by user");
         ShowToast(tradingPaused ? "EA PAUSED" : "EA RESUMED", tradingPaused ? clrRed : clrLime);
         SendPushAlert(tradingPaused ? "EA PAUSED" : "EA RESUMED");
         break;
      case 82: // 'R'
      {
         MqlRates r[];
         ArraySetAsSeries(r, true);
         if(g_lastATR <= 0.0) { Print("Zones rebuild skipped: ATR not initialized"); break; }
         if(CopyRates(_Symbol, PERIOD_CURRENT, 0, InpLookback + 10, r) >= 10)
         { RebuildZones(r, g_lastATR); UpdateZoneActiveStatus(r, g_lastATR); Print("Zones rebuilt by user"); ShowToast("Zones rebuilt", clrCyan); }
         break;
      }
      case 67: CleanupAllObjects(); Print("Chart cleared by user"); ShowToast("Chart cleared", clrYellow); break;
      case 88: if(HasOpenMultiPosition()) { CloseAllMultiPositions(); Print("Close requests submitted for all positions"); ShowToast("Close requests sent", clrOrange); } else Print("No open position to close"); break;
      case 75: if(g_plan.active) CancelPlan("User cancelled (K key)"); else Print("No active plan to cancel"); break;
      case 69: // 'E' key - Force entry on active plan
         if(g_plan.active)
         {
            Print("MANUAL FORCE: Executing plan immediately");
            ShowToast("FORCING ENTRY...", clrYellow);
            bool placed = PlaceTrade(g_plan.isLong, g_plan.entryLine, g_plan.sl,
                                      g_plan.tp1, g_plan.tp2, g_plan.tp3,
                                      g_plan.score, g_plan.isConflict);
            if(placed)
            {
               ClearPlan();
               ShowToast("MANUAL ENTRY EXECUTED!", clrLime);
            }
            else
               ShowToast("Manual entry failed!", clrRed);
         }
         else
            ShowToast("No active plan to execute", clrYellow);
         break;
      case 73: // 'I' key
         UpdatePerfStats();
         ShowToast("PERF: T=" + IntegerToString(totalTrades) +
                   " W=" + IntegerToString(winTrades) +
                   " L=" + IntegerToString(g_perf.lossTrades) +
                   " BE=" + IntegerToString(g_perf.beTrades) +
                   " PnL=" + DoubleToString(g_perf.totalPnL, 2), clrCyan);
         Print("=== PERFORMANCE REPORT ===");
         Print("  Trades     : ", totalTrades);
         Print("  Wins       : ", winTrades, " (", DoubleToString(g_perf.winRate,1), "%)");
         Print("  Losses     : ", g_perf.lossTrades);
         Print("  BE Trades  : ", g_perf.beTrades);
         Print("  Total PnL  : ", DoubleToString(g_perf.totalPnL, 2));
         Print("  Today PnL  : ", DoubleToString(g_perf.todayPnL, 2));
         Print("  Avg Win    : ", DoubleToString(g_perf.avgWin, 2));
         Print("  Avg Loss   : ", DoubleToString(g_perf.avgLoss, 2));
         Print("  Prof.Factor: ", DoubleToString(g_perf.profitFactor, 2));
         Print("  Expectancy : ", DoubleToString(g_perf.expectancy, 2));
         Print("  Max DD     : ", DoubleToString(g_perf.maxDD, 2), "%");
         Print("  Curr DD    : ", DoubleToString(g_perf.currentDD, 2), "%");
         Print("  MaxConsWin : ", g_perf.maxConsecWins);
         Print("  MaxConsLoss: ", g_perf.maxConsecLosses);
         Print("==========================");
         break;
      case 84: // 'T' key
         {
            string msg = "STATE: Active=" + string(g_mpTrade.active) +
                        " Plan=" + string(g_plan.active) +
                        " Paused=" + string(tradingPaused);
            if(g_mpTrade.active)
               msg += " PnL=" + DoubleToString(g_mpTrade.realizedPnL, 2);
            if(g_plan.active)
               msg += " Score=" + IntegerToString(g_plan.score) +
                      " Entry=" + DoubleToString(g_plan.entryLine, _Digits);
            ShowToast(msg, clrYellow);
         }
         Print("=== TRADE STATE ===");
         Print("  Multi-Pos Active: ", g_mpTrade.active);
         Print("  Finalized: ", g_mpTrade.finalized);
         Print("  Realized PnL: ", g_mpTrade.realizedPnL);
         if(g_mpTrade.active)
         {
            Print("  Tickets: ", g_mpTrade.pos1Ticket, ", ", g_mpTrade.pos2Ticket, ", ", g_mpTrade.pos3Ticket);
            Print("  Pos IDs: ", g_mpTrade.pos1Id, ", ", g_mpTrade.pos2Id, ", ", g_mpTrade.pos3Id);
            Print("  Phase: TP1=", g_mpTrade.tp1Hit, " TP2=", g_mpTrade.tp2Hit, " TP3=", g_mpTrade.tp3Hit);
         }
         Print("  PlanActive : ", g_plan.active);
         if(g_plan.active)
         {
            Print("  PlanDir    : ", g_plan.isLong ? "LONG" : "SHORT");
            Print("  PlanEntry  : ", DoubleToString(g_plan.entryLine, _Digits));
            Print("  PlanScore  : ", g_plan.score);
            Print("  Confirmed  : ", g_plan.reactionConfirmed);
            Print("  Bars Waited: ", g_plan.barsWaited);
         }
         Print("  ATR        : ", DoubleToString(g_lastATR, _Digits));
         Print("  Scalper    : ", g_isScalperActive ? "ACTIVE" : "OFF");
         Print("===================");
         break;
      case 71: // 'G' key
         {
            string status = g_isScalperActive ? "ACTIVE" : "INACTIVE";
            string reason = "";
            if(InpForceScalperMode)
               reason = " (FORCED)";
            else if(IsScalperActive())
               reason = " (AUTO: Gold on " + EnumToString(Period()) + ")";
            else
               reason = " (Not Gold or wrong TF)";
            ShowToast("SCALPER: " + status + reason, g_isScalperActive ? clrLimeGreen : clrGray);
         }
         Print("=== SCALPER STATUS ===");
         Print("  Active: ", g_isScalperActive ? "YES" : "NO");
         Print("  Symbol: ", _Symbol);
         Print("  Timeframe: ", EnumToString(Period()));
         Print("  Force mode: ", InpForceScalperMode ? "ON" : "OFF");
         Print("  Auto symbols: ", g_autoScalperSymbols[0], ", ", g_autoScalperSymbols[1]);
         break;
      case 89: // 'Y'
         if(tradingPaused)
         {
            tradingPaused = false;
            g_tradingPaused = false;
            Print("Trading pause manually reset (Y key)");
            ShowToast("Trading resumed", clrLime);
            SendPushAlert("EA pause reset manually");
         }
         else Print("EA not paused (Y key ignored)");
         break;
   }
   ChartRedraw(0);
}

//+------------------------------------------------------------------+
//| END OF S&D SNIPER EA v5.1 - COMPLETE FIXED VERSION               |
//+------------------------------------------------------------------+
