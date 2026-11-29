import "@ebusd/ebus-typespec";
import "./_templates.tsp";
import "./hcmode_hw5103_inc.tsp";
import "./errors_inc.tsp";
import "./b516_inc.tsp";
import "./b531_inc.tsp";
using Ebus;
using Ebus.Num;
using Ebus.Dtm;
using Ebus.Str;
namespace Vaillant;

// @zz(0x08)
namespace Hmu_HW5103 {
  /** default *r */
  @base(MF, 0x11)
  model r_1 {}

  @condition(Id.Id.sw, ">=902")
  @inherit(r_1)
  @ext(0x18, 1)
  model CompressorHc {
    @maxLength(1) ign: IGN;
    runtime: minutes4;
    cycles: cntstarts;
  }

  @condition(Id.Id.sw, ">=902")
  @inherit(r_1)
  @ext(0x18, 0x2)
  model CompressorHwc {
    @maxLength(1) ign: IGN;
    runtime: minutes4;
    cycles: cntstarts;
  }

  /** HMU display state: compressor power, environmental yield and heater main/backup operating mode */
  @inherit(r_1)
  @ext(0x7)
  model Status07 {
    /** compressor power */
    @unit("%")
    power: UCH;

    /** daily environmental energy yield */
    @divisor(10)
    dailyenvyield: energy;

    /** heater main enabled */
    @values(Values_onoff)
    display_b0_heaterenabled: BI0;

    /** reserved bit 1 */
    @values(Values_onoff)
    display_b1: BI1;

    /** backup heater active */
    @values(Values_onoff)
    display_b2_backupheater: BI2;

    /** reserved bit 3 */
    @values(Values_onoff)
    display_b3: BI3;

    /** reserved bit 4 */
    @values(Values_onoff)
    display_b4: BI4;

    /** noise reduction active */
    @values(Values_onoff)
    display_b5_noisereduction: BI5;

    /** DHW eco mode */
    @values(Values_onoff)
    display_b6_dhwecomode: BI6;

    /** reserved bit 7 */
    @values(Values_onoff)
    display_b7: BI7;

    // heater main operating mode (bit field; bit semantics per @hanjo in #614,
    // confirmed against a 72 h bus capture: only standby/heating/warmwater seen here)

    /** reserved bit 0 */
    @values(Values_onoff)
    heatermain_b0: BI0;

    /** error active (Komfortsicherung) */
    @values(Values_onoff)
    heatermain_b1_error: BI1;

    /** reserved bit 2 */
    @values(Values_onoff)
    heatermain_b2: BI2;

    /** heating active */
    @values(Values_onoff)
    heatermain_b3_heating: BI3;

    /** cooling active */
    @values(Values_onoff)
    heatermain_b4_cooling: BI4;

    /** pressure loss */
    @values(Values_onoff)
    heatermain_b5_pressureloss: BI5;

    /** reserved bit 6 */
    @values(Values_onoff)
    heatermain_b6: BI6;

    /** hot water active */
    @values(Values_onoff)
    heatermain_b7_warmwater: BI7;

    /** system pressure */
    @unit("bar")
    @divisor(30)
    DisplayPressure: UCH;

    // backup heater operating mode (same bit field as the main heater)

    /** reserved bit 0 */
    @values(Values_onoff)
    heaterbackup_b0: BI0;

    /** error active (Komfortsicherung) */
    @values(Values_onoff)
    heaterbackup_b1_error: BI1;

    /** reserved bit 2 */
    @values(Values_onoff)
    heaterbackup_b2: BI2;

    /** heating active */
    @values(Values_onoff)
    heaterbackup_b3_heating: BI3;

    /** cooling active */
    @values(Values_onoff)
    heaterbackup_b4_cooling: BI4;

    /** pressure loss */
    @values(Values_onoff)
    heaterbackup_b5_pressureloss: BI5;

    /** reserved bit 6 */
    @values(Values_onoff)
    heaterbackup_b6: BI6;

    /** hot water active */
    @values(Values_onoff)
    heaterbackup_b7_warmwater: BI7;
  }

  /** default *r */
  @base(MF, 0x1a, 0x5, 0xff, 0x32)
  model r_2 {
    @maxLength(3)
    ign: IGN;
  }

  @inherit(r_2)
  @ext(0)
  model YieldHcDay {
    @unit("kWh")
    @divisor(10)
    value: energy;
  }

  @inherit(r_2)
  @ext(1)
  model YieldCoolDay {
    @unit("kWh")
    @divisor(10)
    value: energy;
  }

  @inherit(r_2)
  @ext(0x2)
  model YieldHwcDay {
    @unit("kWh")
    @divisor(10)
    value: energy;
  }

  @inherit(r_2)
  @ext(0xe)
  model YieldHcMonth {
    @unit("kWh")
    @divisor(10)
    value: energy;
  }

  @inherit(r_2)
  @ext(0xf)
  model CopHcMonth {
    @divisor(10)
    value: UIN;
  }

  @inherit(r_2)
  @ext(0x10)
  model YieldHc {
    @unit("kWh")
    value: energy;
  }

  @inherit(r_2)
  @ext(0x11)
  model CopHc {
    @divisor(10)
    value: UIN;
  }

  @inherit(r_2)
  @ext(0x12)
  model YieldHwcMonth {
    @unit("kWh")
    @divisor(10)
    value: energy;
  }

  @inherit(r_2)
  @ext(0x13)
  model CopHwcMonth {
    @divisor(10)
    value: UIN;
  }

  /** energy yield hot water */
  @inherit(r_2)
  @ext(0x16)
  @Ebus.example("2227 kWh", "08b51a0405ff3216", "0aff0826b3080000000000")
  model YieldHwc {
    value: energy4;
  }

  @inherit(r_2)
  @ext(0x17)
  model CopHwc {
    @divisor(10)
    value: UIN;
  }

  @inherit(r_2)
  @ext(0x1e)
  model CompressorBlocktime {
    @unit("min")
    value: UIN;
  }

  /** weighted target flow temperature (name used in PR #604) */
  @inherit(r_2)
  @ext(0x1f)
  model TargetFlowTemp {
    value: temp;
  }

  /** current flow temperature */
  @inherit(r_2)
  @ext(0x20)
  model FlowTemp {
    value: temp;
  }

  /** current energy integral */
  @inherit(r_2)
  @ext(0x21)
  model EnergyIntegral {
    value: integral;
  }

  /** current yielded energy from the environment */
  @inherit(r_2)
  @ext(0x23)
  model CurrentYieldPower {
    @unit("kW")
    @divisor(10)
    value: D1B;
  }

  /** current power consumption */
  @inherit(r_2)
  @ext(0x24)
  model CurrentConsumedPower {
    @unit("kW")
    @divisor(10)
    value: D1B;
  }

  /** current compressor utilization */
  @inherit(r_2)
  @ext(0x25)
  @Ebus.example("52%", "3108b51a0405ff3225", "0aff08384d030000000000")
  model CurrentCompressorUtil {
    value: percent;
  }

  /** air intake temperature */
  @inherit(r_2)
  @ext(0x26)
  model AirIntakeTemp {
    value: temp;
  }

  @inherit(r_2)
  @ext(0x2A)
  model YieldCoolingMonth {
    @unit("kWh")
    @divisor(10)
    value: energy;
  }

  @inherit(r_2)
  @ext(0x2B)
  model CopCoolingMonth {
    @divisor(10)
    value: UIN;
  }

  @inherit(r_2)
  @ext(0x2C)
  model YieldCooling {
    @unit("kWh")
    @divisor(10)
    value: energy;
  }

  @inherit(r_2)
  @ext(0x2D)
  model CopCooling {
    @divisor(10)
    value: UIN;
  }

  @inherit(r_2)
  @ext(0x3c)
  model BuildingCircuitFlow {
    @unit("L/h")
    value: UIN;
  }

  @condition(Id.Id.sw, ">=902")
  @inherit(r_2)
  @ext(0x3d)
  model FlowPressure {
    @unit("bar")
    @divisor(4)
    value: D2C;
  }

  @inherit(r_2)
  @ext(0x4d)
  model TotalEnergyUsage {
    @unit("kWh")
    value: energy;
  }

  // Settings that can be changed from the indoors controller unit

  /** default *r */
  @auth("install")
  @base(MF, 0x1a, 0x5, 0xff)
  model r_3 {
    @maxLength(3)
    ign: IGN;
  }

  /** default *w */
  @write
  @auth("install")
  @base(MF, 0x1a, 0x6, 0xff)
  model wi_1 {}

  /** EEV step count */
  @inherit(r_3)
  @ext(0x34, 0x0d)
  model EEVSteps {
    value: UIN;
  }

  /** heat curve 0.1 to 4.0 */
  @inherit(r_3, wi_1)
  @ext(0x35, 0x2d)
  model HeatCurve {
    @divisor(10)
    bcd: BCD;
  }

  /** summer switch-off temperature */
  @inherit(r_3, wi_1)
  @ext(0x35, 0x2e)
  model SummerSwitchOffTemp {
    @minValue(10)
    @maxValue(90)
    temp: temp;
  }

  /** bivalence point central heating */
  @inherit(r_3, wi_1)
  @ext(0x35, 0x2f)
  model HcBivalencePoint {
    @minValue(-30)
    @maxValue(20)
    temp: temp;
  }

  /** bivalence point domestic hot water */
  @inherit(r_3, wi_1)
  @ext(0x35, 0x30)
  model HwcBivalencePoint {
    @minValue(-20)
    @maxValue(20)
    temp: temp;
  }

  /** alternative point central heating */
  @inherit(r_3, wi_1)
  @ext(0x35, 0x31)
  model HcAlternativePoint {
    temp: temp;
  }

  /** maximum allowed flow temperature */
  @inherit(r_3, wi_1)
  @ext(0x35, 0x32)
  model MaxFlowTemp {
    @minValue(15)
    @maxValue(90)
    temp: temp;
  }

  /** minimum allowed flow temperature */
  @inherit(r_3, wi_1)
  @ext(0x35, 0x33)
  model MinFlowTemp {
    @minValue(15)
    @maxValue(90)
    temp: temp;
  }

  /** heating function enabled */
  @inherit(r_3, wi_1)
  @ext(0x35, 0x34)
  model HcEnabled {
    yesno: yesno;
  }

  /** domestic hot water function enabled */
  @inherit(r_3, wi_1)
  @ext(0x35, 0x35)
  model HwcEnabled {
    yesno: yesno;
  }

  /** hysteresis for cylinder charging */
  @inherit(r_3, wi_1)
  @ext(0x35, 0x39)
  model HwcChargeHysteresis {
    value: hysteresis;
  }

  /** normal immersion heater activation */
  @inherit(r_3, wi_1)
  @ext(0x33, 0x1e)
  model ImmersionHeaterEnabled {
    @values(Values_immersion_heater_applications)
    value: UIN;
  }

  /** emergency immersion heater activation */
  @inherit(r_3, wi_1)
  @ext(0x35, 0x37)
  model EmergencyModeImmersionHeaterEnabled {
    // also called "limp home mode" and "Notbetrieb"
    @values(Values_immersion_heater_applications)
    value: UIN;
  }

  /** cooling target flow temperature */
  @inherit(r_3, wi_1)
  @ext(0x35, 0x2b)
  model CoolTargetFlowTemp {
    @minValue(7)
    @maxValue(24)
    temp: temp;
  }

  /** start heating at energy integral value */
  @inherit(r_3, wi_1)
  @ext(0x34, 0x1e)
  model CompStartHeatingFrom {
    @minValue(-100)
    @maxValue(-30)
    @step(5)
    value: integral;
  }

  /** start cooling at energy integral value */
  @inherit(r_3, wi_1)
  @ext(0x34, 0x21)
  model CompStartCoolingFrom {
    @minValue(30)
    @maxValue(100)
    @step(5)
    value: integral;
  }

  /** hysteresis for heating */
  @inherit(r_3, wi_1)
  @ext(0x34, 0x43)
  model CompHysteresisHeating {
    @minValue(3)
    @maxValue(15)
    value: hysteresis;
  }

  /** hysteresis for cooling */
  @inherit(r_3, wi_1)
  @ext(0x35, 0x3f)
  model CompHysteresisCooling {
    @minValue(3)
    @maxValue(15)
    value: hysteresis;
  }

  /** maximum allowed differential pressure */
  @inherit(r_3, wi_1)
  @ext(0x34, 0x1f)
  model MaxRemainingDeltaP {
    @minValue(200)
    @maxValue(900)
    @step(10)
    value: pressm2;
  }

  /** domestic hot water charging mode */
  @inherit(r_3, wi_1)
  @ext(0x34, 0x44)
  model HwcMode {
    @values(Values_Domestic_hot_water_mod__eco_normal_balance_)
    uch: UCH;
  }

  /** maximum block time by energy company (S21 contact) */
  @inherit(r_3, wi_1)
  @ext(0x34, 0x2d)
  model MaximumS21BlockAllowed {
    @minValue(0)
    @maxValue(9)
    value: hour;
  }

  /** pump speed for heating */
  @inherit(r_3, wi_1)
  @ext(0x33, 0x16)
  model BuildingCircuitPumpOutputHeating {
    /** pump percentage or auto */
    @values(Values_pumpperc)
    @minValue(49)
    @maxValue(100)
    value: percent2;
  }

  /** pump speed for cooling */
  @inherit(r_3, wi_1)
  @ext(0x33, 0x17)
  model BuildingCircuitPumpOutputCooling {
    /** pump percentage or auto */
    @values(Values_pumpperc)
    @minValue(49)
    @maxValue(100)
    value: percent2;
  }

  /** pump speed for domestic hot water */
  @inherit(r_3, wi_1)
  @ext(0x33, 0x18)
  model BuildingCircuitPumpOutputHwc {
    /** pump percentage or auto */
    @values(Values_pumpperc)
    @minValue(49)
    @maxValue(100)
    value: percent2;
  }

  /** minutes to wait after mains switch on */
  @inherit(r_3, wi_1)
  @ext(0x33, 0x19)
  model BlockTimeAfterRestart {
    @minValue(0)
    @maxValue(120)
    value: minutes2;
  }

  /** maximum compressor speed in noise reduction mode */
  @inherit(r_3, wi_1)
  @ext(0x34, 0x28)
  @Ebus.example("40%", "3108b51a0405ff3428", "0aff021b280028003c0001")
  model NoiseReductionLevel {
    @maxValue(60)
    value: percent2;
  }

  /** number of main heat pump starts */
  @inherit(r_3)
  @ext(0x34, 0x30)
  model HMUSystemStarts {
    value: cntstarts2;
  }

  /** cooling enabled */
  @inherit(r_3, wi_1)
  @ext(0x33, 0x1b)
  model ActiveCoolingEnabled {
    value: onoff;
  }

  // B509
  /** default *r */
  @base(MF, 0x9, 0x54, 0x2, 0)
  model r_7 {
    @maxLength(4)
    ign: IGN;
  }

  /** current electrical power consumption */
  @inherit(r_7)
  @ext(0x5b, 0x0d)
  model RunDataElectricPowerConsumption {
    @unit("W")
    value: EXP;
  }

  /** building circuit flow */
  @inherit(r_7)
  @ext(0xba, 0x09)
  model RunDataBuildingCircuitFlow {
    @unit("L/h")
    value: EXP;
  }

  /** current thermal power output */
  @inherit(r_7)
  @ext(0x5e, 0x0d)
  model RunDataHeatOutput {
    @unit("W")
    value: EXP;
  }

  @inherit(r_7)
  @ext(0xd, 0xa)
  model RunDataCompressorSpeed {
    @unit("rps")
    value: EXP;
  }

  /** (EEV Position in different scale?) */
  @inherit(r_7)
  @ext(0x28, 0xa)
  model RunDataEEVPositionAbs {
    value: UIN;
  }

  @inherit(r_7)
  @ext(0x47, 0xa)
  model RunDataFan1Speed {
    value: fanspeedv;
  }

  @inherit(r_7)
  @ext(0x49, 0xa)
  model RunDataFan2Speed {
    value: fanspeedv;
  }

  /**
   * effective HMU flow-temperature target;
   * meaning inferred from observed operating behaviour
   */
  @inherit(r_7)
  @ext(0x4a, 0x0d)
  model RunDataTargetFlowTemp {
    value: tempv;
  }

  @inherit(r_7)
  @ext(0x53, 0xd)
  model RunDataStatuscode {
    value: hmucode;
  }
  /** passive gateway live monitor: current status codes; f1 source, separate from service LiveMonitorMain */
  @passive
  @base(MF, 0x3, 0)
  model u_live_monitor_f1 {}

  @inherit(u_live_monitor_f1)
  @qq(0xf1)
  @ext(0x03)
  model Currentstatus {
    /** primary current status code */
    status: hmucode;

    /** additional status codes; empty slots are reported as ffff */
    status_1?: hmucode;

    status_2?: hmucode;
    status_3?: hmucode;
    status_4?: hmucode;
  }

  /** default *r for B503 */
  @base(MF, 0x3, 0x1)
  model r_statushistory {}

  /** indexed status history entry, indexes 0-9 */
  @inherit(r_statushistory)
  @ext(0x03)
  model statushistory {
    @out
    index: UCH;

    /** entry present (2) or empty (1) */
    @values(Values_statushistoryentry)
    status: UCH;

    time: BTM;
    date: BDA3;
    value: hmucode;

    /** two trailing bytes with unknown meaning */
    @maxLength(2)
    ign: IGN;
  }

  enum Values_statushistoryentry {
    empty: 1,
    entry: 2,
  }

  @inherit(r_7)
  @ext(0x6a, 0x9)
  model RunDataHighPressure {
    value: pressv;
  }

  @inherit(r_7)
  @ext(0x98, 0x8)
  model RunDataCompressorInletTemp {
    value: tempv;
  }

  @inherit(r_7)
  @ext(0xa2, 0x8)
  model RunDataCompressorOutletTemp {
    value: tempv;
  }

  @inherit(r_7)
  @ext(0xac, 0x8)
  model RunDataEEVOutletTemp {
    value: tempv;
  }
  /** evaporation temperature, Vaillant RefrigerantCircuitEvaporationTemperature */
  @inherit(r_7)
  @ext(0xa7, 0x0e)
  model RunDataEvaporationTemp {
    value: tempv;
  }

  /** actual superheating, Vaillant RefrigerantCircuitCurrentSuperheating */
  @inherit(r_7)
  @ext(0xa9, 0x0e)
  model RunDataOverheatingActualValue {
    @unit("K")
    value: EXP;
  }
  /** condensation temperature, Vaillant RefrigerantCircuitCondensationTemperature */
  @inherit(r_7)
  @ext(0xa6, 0x0e)
  model RunDataCondensationTemp {
    value: tempv;
  }

  /** target superheating, Vaillant RefrigerantCircuitTargetSuperheating */
  @inherit(r_7)
  @ext(0xa8, 0x0e)
  model RunDataTargetSuperheat {
    @unit("K")
    value: EXP;
  }

  /** actual subcooling, Vaillant RefrigerantCircuitCurrentSubcooling */
  @inherit(r_7)
  @ext(0xaa, 0x0e)
  model RunDataSubcooling {
    @unit("K")
    value: EXP;
  }

  /** target subcooling, Vaillant RefrigerantCircuitSetpointSubcooling */
  @inherit(r_7)
  @ext(0xac, 0x0e)
  model RunDataTargetSubcooling {
    @unit("K")
    value: EXP;
  }
  @inherit(r_7)
  @ext(0xb8, 0xb)
  model RunStatsHMUHours {
    value: hoursum2;
  }

  @inherit(r_7)
  @ext(0xb9, 0xb)
  model RunStatsHcHours {
    value: hoursum2;
  }

  @inherit(r_7)
  @ext(0xbb, 0xb)
  model RunStatsCoolHours {
    value: hoursum2;
  }

  @inherit(r_7)
  @ext(0xbc, 0xb)
  model RunStatsHwcHours {
    /** total runtime of Hwc mode */
    value: hoursum2;
  }

  @inherit(r_7)
  @ext(0xc2, 0xb)
  model RunStatsCompressorHours {
    value: hoursum2;
  }

  @inherit(r_7)
  @ext(0xc3, 0xb)
  model RunStatsCompressorStarts {
    value: cntstarts2;
  }

  @inherit(r_7)
  @ext(0xc4, 0xb)
  model RunStatsBuildingPumpHours {
    value: hoursum2;
  }

  @inherit(r_7)
  @ext(0xc5, 0x9)
  model RunDataBuildingCPumpPower {
    @unit("%")
    value: EXP;
  }

  @inherit(r_7)
  @ext(0xc5, 0xb)
  model RunStatsBuildingCPumpStarts {
    /** total starts of building circuit pump */
    value: cntstarts2;
  }

  @inherit(r_7)
  @ext(0xc8, 0xb)
  model RunStats4PortValveHours {
    value: hoursum2;
  }

  @inherit(r_7)
  @ext(0xc9, 0xb)
  model RunStats4PortValveSwitches {
    value: cntstarts2;
  }

  @inherit(r_7)
  @ext(0xd7, 0xb)
  model RunStatsFan1Hours {
    value: hoursum2;
  }

  @inherit(r_7)
  @ext(0xd8, 0xb)
  model RunStatsFan1Starts {
    value: cntstarts2;
  }

  @inherit(r_7)
  @ext(0xd9, 0xb)
  model RunStatsFan2Hours {
    value: hoursum2;
  }

  @inherit(r_7)
  @ext(0xda, 0xb)
  model RunStatsFan2Starts {
    value: cntstarts2;
  }

  @inherit(r_7)
  @ext(0xde, 0x8)
  model RunDataAirInletTemp {
    value: tempv;
  }

  // ---------------------------------------------------------------------------
  // Additions 2026-11-26 from the Vaillant EU Data Act export (myVaillant
  // "download data"): the gateway (NETX3, f1) polls these registers since
  // 2026-11-23 every 1-5 min. Names/units/register numbers are Vaillant's own
  // ("symbolicAddress" = register, e.g. 3422 = 0x0d5e -> ext 0x5e, 0xd).
  // Byte-exact cross check against a passive eBUS log: 10.433 values, 0 diffs.
  // Vaillant name given in the doc comment.
  // ---------------------------------------------------------------------------

  // B509 54 02 00 <reg_lo> <reg_hi>, answer 02 01 <reg_lo> <reg_hi> <data>

  /** flow temperature, accurate to 2 decimal places, Vaillant FlowTemperatureSensor */
  @inherit(r_7)
  @ext(0xfc, 0x8)
  model RunDataFlowTemp {
    value: tempv;
  }

  /** return temperature, accurate to 2 decimal places, Vaillant ReturnTemperatureSensor */
  @inherit(r_7)
  @ext(0x6, 0x9)
  @Ebus.example("28.68 °C", "08b509055402000609", "0802010609e06ce541")
  model RunDataReturnTemp {
    value: tempv;
  }

  /** water pressure, Vaillant WaterPressureSensor */
  @inherit(r_7)
  @ext(0x74, 0x9)
  model RunDataWaterPressure {
    value: pressv;
  }

  /** 4 way valve status, observed on during the core defrost phase, Vaillant FourWayValve */
  @inherit(r_7)
  @ext(0x19, 0xa)
  model RunDataFourWayValve {
    value: onoff;
  }

  /** Vaillant ESC */
  @inherit(r_7)
  @ext(0x4, 0xa)
  model RunDataESC {
    value: yesno;
  }

  /** refrigerant temperature after building heat exchanger/EEV, Vaillant TRefriBuildHexEev */
  @inherit(r_7)
  @ext(0xb6, 0x8)
  model RunDataRefrigerantBuildHexTemp {
    value: tempv;
  }

  /** building circuit heat exchanger outlet temperature (0 if not fitted), Vaillant BuildingCircuitHeatExchangerOutletTemperature */
  @inherit(r_7)
  @ext(0xba, 0x8)
  model RunDataBuildingHexOutletTemp {
    value: tempv;
  }

  /** building circuit heat exchanger inlet temperature (0 if not fitted), Vaillant BuildingCircuitHeatExchangerInletTemperature */
  @inherit(r_7)
  @ext(0xc4, 0x8)
  model RunDataBuildingHexInletTemp {
    value: tempv;
  }

  /** building circuit flow DN15 scaling, Vaillant VortexFlowDN15_lph */
  @inherit(r_7)
  @ext(0xbc, 0x9)
  model RunDataVortexFlowDN15 {
    @unit("l/h")
    value: EXP;
  }

  /** building circuit flow DN20 scaling (approx. 2x DN15), Vaillant VortexFlowDN20_lph */
  @inherit(r_7)
  @ext(0xbd, 0x9)
  model RunDataVortexFlowDN20 {
    @unit("l/h")
    value: EXP;
  }

  /** inverter input current limit, Vaillant Inv_InputCurrentLimit (the Vaillant export shows only the first byte, e.g. 102 for 66 66 56 41 = 13.4) */
  @inherit(r_7)
  @ext(0x7c, 0x8)
  model RunDataInverterCurrentLimit {
    @unit("A")
    value: EXP;
  }

  /** requested operation mode (raw, seen: single unit 0/1/5, cascade 4/5/6), Vaillant ASW1_ReqOpMode */
  @inherit(r_7)
  @ext(0x48, 0xd)
  model RunDataReqOpMode {
    value: UCH;
  }

  /** current operation mode, Vaillant ASW1_CurOpMode */
  @inherit(r_7)
  @ext(0x49, 0xd)
  model RunDataCurOpMode {
    @values(Values_hmucuropmode)
    value: UCH;
  }

  /** device specific number start, Vaillant DeviceSpecificNumberStart */
  @inherit(r_7)
  @ext(0x83, 0xb)
  model DeviceSpecificNumberStart {
    value: UIN;
  }

  /** device specific number offset, Vaillant DeviceSpecificNumberOffset */
  @inherit(r_7)
  @ext(0x84, 0xb)
  model DeviceSpecificNumberOffset {
    value: UCH;
  }

  /** device specific number (= start + offset), Vaillant DeviceSpecificNumber */
  @inherit(r_7)
  @ext(0x85, 0xb)
  model DeviceSpecificNumber {
    value: UIN;
  }

  /** noise reduction demand, Vaillant ASW1_NoiseReductionDemand */
  @inherit(r_7)
  @ext(0x4e, 0xd)
  model RunDataNoiseReductionDemand {
    value: yesno;
  }

  /** maintenance list (65535 = empty), Vaillant MaintenanceList */
  @inherit(r_7)
  @ext(0x54, 0xd)
  model RunDataMaintenanceList {
    code1: UIN;
    code2: UIN;
    code3: UIN;
    code4: UIN;
    code5: UIN;
  }

  /** emergency list (65535 = empty), Vaillant EmergencyList */
  @inherit(r_7)
  @ext(0x55, 0xd)
  model RunDataEmergencyList {
    code1: UIN;
    code2: UIN;
    code3: UIN;
    code4: UIN;
    code5: UIN;
  }

  /** fault list (65535 = empty), Vaillant FaultList */
  @inherit(r_7)
  @ext(0x56, 0xd)
  model RunDataFaultList {
    code1: UIN;
    code2: UIN;
    code3: UIN;
    code4: UIN;
    code5: UIN;
  }

  /** crank case heater hours, Vaillant HP_CrankCaseHeaterOperatingHours */
  @inherit(r_7)
  @ext(0xe1, 0xb)
  model RunStatsCrankCaseHeaterHours {
    @unit("h")
    value: ULG;
  }

  /** crank case heater switches, Vaillant HP_CrankCaseHeaterCommutations */
  @inherit(r_7)
  @ext(0xe2, 0xb)
  model RunStatsCrankCaseHeaterSwitches {
    value: ULG;
  }

  /** condensate tray heater hours, Vaillant HP_CondensateTrayHeaterOperatingHours */
  @inherit(r_7)
  @ext(0xe3, 0xb)
  model RunStatsCondensateTrayHeaterHours {
    @unit("h")
    value: ULG;
  }

  /** condensate tray heater switches, Vaillant HP_CondensateTrayHeaterCommutations */
  @inherit(r_7)
  @ext(0xe4, 0xb)
  model RunStatsCondensateTrayHeaterSwitches {
    value: ULG;
  }

  /** compressor safety relay hours, Vaillant HP_CompressorSafetyRelayOperatingHours */
  @inherit(r_7)
  @ext(0xe5, 0xb)
  model RunStatsCompressorSafetyRelayHours {
    @unit("h")
    value: ULG;
  }

  /** compressor safety relay switches, Vaillant HP_CompressorSafetyRelayCommutations */
  @inherit(r_7)
  @ext(0xe6, 0xb)
  model RunStatsCompressorSafetyRelaySwitches {
    value: ULG;
  }

  /** flow setpoint backup heater, Vaillant ASW0_FlowSetpointBackupHeater */
  @inherit(r_7)
  @ext(0xea, 0xc)
  model RunDataBackupHeaterFlowSetpoint {
    value: tempv;
  }

  /** refrigerant high pressure switch, Vaillant RefrigerantCircuitHighPressureSwitch */
  @inherit(r_7)
  @ext(0xf7, 0x9)
  model RunDataHighPressureSwitch {
    value: yesno;
  }

  // B51A 05 FF 32 <nr>, answer FF 08 <type> <value LE>

  /** appliance hours powered, Vaillant ApplianceOperatingHoursPowered */
  @inherit(r_2)
  @ext(0x40)
  model OperatingHoursPowered {
    @unit("h")
    value: ULG;
  }

  /** appliance hours central heating, Vaillant ApplianceOperatingHoursCentralHeating */
  @inherit(r_2)
  @ext(0x41)
  model OperatingHoursHc {
    @unit("h")
    value: ULG;
  }

  /** appliance hours cooling, Vaillant ApplianceOperatingHoursCooling */
  @inherit(r_2)
  @ext(0x43)
  model OperatingHoursCooling {
    @unit("h")
    value: ULG;
  }

  /** appliance hours hot water, Vaillant ApplianceOperatingHoursDomesticHotWater */
  @inherit(r_2)
  @ext(0x44)
  model OperatingHoursHwc {
    @unit("h")
    value: ULG;
  }

  // B51A 05 FF 34 <nr>, answer FF 08 <type> <value LE> (counters)
  // or FF 02 <type> <value> <min> <max> <step> (parameters)

  /** default *r (b51a 05 ff 34) */
  @base(MF, 0x1a, 0x5, 0xff, 0x34)
  model r_x34 {
    @maxLength(3)
    ign: IGN;
  }

  /** building pump hours, Vaillant WaterPumpOperatingHours */
  @inherit(r_x34)
  @ext(0x2)
  model BuildingPumpHours {
    value: hoursum2;
  }

  /** building pump starts, Vaillant WaterPumpCommutations */
  @inherit(r_x34)
  @ext(0x3)
  model BuildingPumpStarts {
    value: UIN;
  }

  /** 4 way valve hours (defrost), Vaillant FourWayValveOperatingHours */
  @inherit(r_x34)
  @ext(0x6)
  model FourWayValveHours {
    value: hoursum2;
  }

  /** 4 way valve switches (one increment per defrost, on units with active cooling also per cooling cycle), Vaillant FourWayValveCommutations */
  @inherit(r_x34)
  @ext(0x7)
  @Ebus.example("1032", "08b51a0405ff3407", "0aff082808040000000000")
  model FourWayValveSwitches {
    value: UIN;
  }

  /** fan hours, Vaillant VentilatorOperatingHours */
  @inherit(r_x34)
  @ext(0x51)
  model Fan1Hours {
    value: hoursum2;
  }

  /** fan starts, Vaillant VentilatorCounter */
  @inherit(r_x34)
  @ext(0x52)
  model Fan1Starts {
    value: UIN;
  }

  /** current operation mode of the outdoor unit (ASW1_CurOpMode) */
  enum Values_hmucuropmode {
    off: 0,
    heating: 1,
    hwc: 2,
    defrost: 4,
  }

  // B516
  /** default *r */
  @base(MF, 0x16)
  model r_x16 {
    @maxLength(1)
    ign: IGN;
  }

  @inherit(r_x16)
  @ext(0x14)
  model PowerConsumptionHmu {
    @unit("kW")
    @divisor(1000)
    value: EXP;
  }

  // energy counters as polled by the myVaillant gateway (b516 10 00 ff ff <source> <usage> 00 00),
  // names from the Vaillant EU Data Act export (energyType/operationMode, values in Wh, exact match).
  // source with flag bits: 0x42 = earned environment energy, 0x49 = heat generated, 0x83 = consumed electrical energy.
  // answer: <period> <0> <index> <source> <usage> <date> <value EXP Wh>
  // date: bits yyyyyyy mmmm ddddd, device date of the last 100 Wh step of any of the device's counters (shared by all counters of the device)
  /** default *r for gateway energy counters (b516 10, period total) */
  @base(MF, 0x16, 0x10, 0, 0xff, 0xff)
  model r_x16stat {
    @maxLength(7)
    ign: IGN;
  }

  /** heat generated for heating, Vaillant HEAT_GENERATED/HEATING */
  @inherit(r_x16stat)
  @ext(0x49, 0x03, 0, 0)
  model HeatGeneratedHc {
    value: energye;
  }

  /** heat generated for hot water, Vaillant HEAT_GENERATED/DOMESTIC_HOT_WATER */
  @inherit(r_x16stat)
  @ext(0x49, 0x04, 0, 0)
  model HeatGeneratedHwc {
    value: energye;
  }

  /** earned environment energy for heating, Vaillant EARNED_ENVIRONMENT_ENERGY/HEATING */
  @inherit(r_x16stat)
  @ext(0x42, 0x03, 0, 0)
  model EnvironmentEnergyHc {
    value: energye;
  }

  /** earned environment energy for hot water, Vaillant EARNED_ENVIRONMENT_ENERGY/DOMESTIC_HOT_WATER */
  @inherit(r_x16stat)
  @ext(0x42, 0x04, 0, 0)
  model EnvironmentEnergyHwc {
    value: energye;
  }

  /** consumed electrical energy for heating, Vaillant CONSUMED_ELECTRICAL_ENERGY/HEATING */
  @inherit(r_x16stat)
  @ext(0x83, 0x03, 0, 0)
  model ConsumedElectricalEnergyHc {
    value: energye;
  }

  /** consumed electrical energy for hot water, Vaillant CONSUMED_ELECTRICAL_ENERGY/DOMESTIC_HOT_WATER */
  @inherit(r_x16stat)
  @ext(0x83, 0x04, 0, 0)
  model ConsumedElectricalEnergyHwc {
    value: energye;
  }

  /** heat generated for cooling, Vaillant HEAT_GENERATED/COOLING */
  @inherit(r_x16stat)
  @ext(0x49, 0x05, 0, 0)
  model HeatGeneratedCool {
    value: energye;
  }

  /** earned environment energy for cooling (seen 0 on all units), Vaillant EARNED_ENVIRONMENT_ENERGY/COOLING */
  @inherit(r_x16stat)
  @ext(0x42, 0x05, 0, 0)
  model EnvironmentEnergyCool {
    value: energye;
  }

  /** consumed electrical energy for cooling, Vaillant CONSUMED_ELECTRICAL_ENERGY/COOLING */
  @inherit(r_x16stat)
  @ext(0x83, 0x05, 0, 0)
  model ConsumedElectricalEnergyCool {
    value: energye;
  }

  /** included parts */
  union _includes {
    Hcmode_HW5103_inc,
    Errors_inc,
    B516_inc,
    B531_inc,
  }

  enum Values_Domestic_hot_water_mod__eco_normal_balance_ {
    eco: 0,
    normal: 1,
    balance: 2,
  }

  enum Values_immersion_heater_applications {
    off: 0,
    heating: 1,
    dhw: 2,
    both: 3,
  }

  enum Values_pumpperc {
    auto: 49,
  }
}
