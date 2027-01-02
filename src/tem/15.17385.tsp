import "@ebusd/ebus-typespec";
using Ebus;
using Ebus.Num;
using Ebus.Dtm;
using Ebus.Str;
using Ebus.Contrib;
namespace Tem;

// TEM SE 6000 WPC heat pump manager (Hautec heat pumps, 2006/2007) with room displays TEM HFB 5811.
// Scan result: 15;TEM;17385;0106;0100
//
// Parameters are read by number, same scheme as in the other TEM files:
//   QQ 15 06 21 04 GG PP 00 MM   GG = group, PP = 0x80 | number, MM = 0x40 | module
// A parameter that is unknown or not accessible is answered with number 31-127 and value 0.
// SW 0106 knows fewer parameters than newer versions, e.g. neither 02-053 nor 09-075.
//
// The manager also broadcasts its state every 80 s in eight telegrams 10 fe 10 0a, selected by
// the first two data bytes. Meanings marked as "derived" come from comparison with the
// telegrams to and from the heat generators, not from a manufacturer document.
namespace _17385 {
  /** Parameter data type */
  enum Values_type {
    none: 0x00,
    number: 0x04,
    decimal_1: 0x0d,
    limit_decimal_1: 0x4d,
    setpoint_decimal_1: 0x8d,
  }

  /** Parameter unit */
  enum Values_unit {
    none: 0x00,
    °C: 0x02,
    K: 0x04,
    date: 0x28,
    `hh:mm`: 0x2a,
  }

  enum Values_accesslevel {
    user: 0,
    expert: 1,
  }

  enum Values_hcstate {
    reduced: 0,
    comfort: 1,
    off: 4,
  }

  enum Values_hcmode {
    standby: 0,
    auto: 1,
    comfort: 2,
    reduced: 3,
    summer: 4,
    manual: 5,
  }

  enum Values_hcprogram {
    program1: 1,
    program2: 3,
    program3: 5,
  }

  enum Values_demand {
    off: 0x00,
    hwc: 0x55,
    heat: 0xaa,
    emissioncheck: 0xcc,
    techcheck: 0xdd,
    controlstop: 0xee,
  }

  enum Values_operation {
    heating: 0,
    hwc: 1,
  }

  /** Temperature */
  @unit("°C")
  @divisor(10)
  scalar temp10 extends SIN;

  /** Parameter number, data type and unit */
  model header {
    tem_p: TEM_P;

    /** Data type */
    @values(Values_type)
    type: UCH;

    /** Unit */
    @values(Values_unit)
    unit: UCH;
  }

  /** Temperature parameter with limits */
  model readTemp10 {
    ...header;

    /** Maximum */
    max: temp10;

    /** Minimum */
    min: temp10;

    value: temp10;
  }

  /** Number parameter with limits */
  model readNumber {
    ...header;

    /** Maximum */
    max: UIN;

    /** Minimum */
    min: UIN;

    value: UIN;
  }

  /** default *r */
  @zz(0x15)
  @base(0x6, 0x21)
  model r {}

  /** Outside temperature 00-000 */
  @inherit(r)
  @ext(0x0, 0x80, 0, 0x42)
  model EhpOutsideTemp is readTemp10;

  /** Heat pump flow temperature 00-007 */
  @inherit(r)
  @ext(0x0, 0x87, 0, 0x42)
  model EhpFlowTempActual is readTemp10;

  /** Heat pump return temperature 00-008 */
  @inherit(r)
  @ext(0x0, 0x88, 0, 0x42)
  model EhpReturnTempActual is readTemp10;

  /** Heat source outlet temperature 00-070 */
  @inherit(r)
  @ext(0x0, 0xc6, 0, 0x42)
  model EhpSourceTempOutlet is readTemp10;

  /** Heat source inlet temperature 00-071 */
  @inherit(r)
  @ext(0x0, 0xc7, 0, 0x42)
  model EhpSourceTempInlet is readTemp10;

  /** Hot water temperature 00-004 */
  @inherit(r)
  @ext(0x0, 0x84, 0, 0x4e)
  model HwcTempActual is readTemp10;

  /** Average outside temperature 02-020 */
  @inherit(r)
  @ext(0x2, 0x94, 0, 0x40)
  model GlobalOutsideTempAverage is readTemp10;

  /** Date as days since 31.12.1899 (1 = 01.01.1900) 02-070 */
  @inherit(r)
  @ext(0x2, 0xc6, 0, 0x40)
  model GlobalDate is readNumber;

  /** Minutes since Monday 00:00 02-071 */
  @inherit(r)
  @ext(0x2, 0xc7, 0, 0x40)
  model GlobalWeekMinutes is readNumber;

  /** Access level 04-043 */
  @inherit(r)
  @ext(0x4, 0xab, 0, 0x4a)
  model GlobalAccessLevel {
    ...header;
    @maxLength(4) limits: IGN;

    @values(Values_accesslevel)
    value: UIN;
  }

  /** default *b */
  @passive
  @qq(0x10)
  @zz(BROADCAST)
  @base(0x10, 0xa)
  model b {}

  /** System temperatures */
  @inherit(b)
  @ext(0x10, 0x0)
  model SystemTemps {
    /** Heat pump flow temperature 00-007 */
    flow: temp10;

    /** Heat pump return temperature 00-008 */
    returntemp: temp10;

    /** Heating circuit 1 flow temperature 00-002 */
    hc1flow: temp10;

    @maxLength(2) ign: IGN;

    /** Hot water temperature 00-004 */
    hwc: temp10;
  }

  /** Temperatures of heating circuit 2 */
  @inherit(b)
  @ext(0x10, 0x1)
  model Hc2Temps {
    /** Heat pump flow temperature 00-007 */
    flow: temp10;

    @maxLength(2) ign: IGN;

    /** Heating circuit 2 flow temperature 00-002 */
    hc2flow: temp10;

    @maxLength(2) ign_1: IGN;

    /** Hot water temperature 00-004 */
    hwc: temp10;
  }

  /** Heating circuit setpoints */
  model setpoints {
    /** Flow setpoint of the heat generator, 0 without demand */
    generatorflow: temp10;

    @maxLength(2) ign: IGN;

    /** Flow setpoint of the heating circuit, 0 without demand */
    flow: temp10;

    @maxLength(2) ign_1: IGN;

    /** Hot water setpoint, 10 °C while switched off */
    hwc: temp10;

    /** Effective room setpoint, 10 °C while switched off */
    room: temp10;
  }

  /** Setpoints of heating circuit 1 and heat generator 1 */
  @inherit(b)
  @ext(0x10, 0x2)
  model Hc1Setpoints is setpoints;

  /** Setpoints of heating circuit 2 and heat generator 2 */
  @inherit(b)
  @ext(0x10, 0x3)
  model Hc2Setpoints is setpoints;

  /** Requested outputs (derived), not a measured compressor or pump state */
  @inherit(b)
  @ext(0x11, 0x0)
  model SystemOutputs {
    /** Outside temperature 00-000 */
    outsidetemp: temp10;

    /** Heat generator 1 stage 1 */
    stage1: BI1;

    /** Heat generator 1 stage 2 */
    stage2: BI2;

    /** Heat source pump */
    sourcepump: BI3;

    /** Heating circuit pump */
    hcpump: BI7;

    /** Hot water loading including pump overrun */
    hwcloading: BI0;

    /** Follows stage 1 with overrun */
    generatorpump: BI1;

    /** Heat generator 2 */
    generator2: BI2;
  }

  /** Outputs of heating circuit 2 */
  @inherit(b)
  @ext(0x11, 0x1)
  model Hc2Outputs {
    /** Outside temperature 00-000 */
    outsidetemp: temp10;

    /** Mixer opens (derived) */
    mixeropen: BI5;

    /** Mixer closes, as shown on the room display */
    mixerclose: BI6;
  }

  /** Operating state of a heating circuit */
  model hcstatus {
    @maxLength(2) ign: IGN;

    /** Minutes since Monday 00:00 */
    weekminutes: UIN;

    /** Effective state */
    @values(Values_hcstate)
    state: UCH;

    /** Operating mode 03-050 */
    @values(Values_hcmode)
    mode: UCH;

    @maxLength(1) ign_1: IGN;

    /** Time program, only used in mode auto */
    @values(Values_hcprogram)
    program: UCH;
  }

  /** Operating state of heating circuit 1 */
  @inherit(b)
  @ext(0x11, 0x2)
  model Hc1Status is hcstatus;

  /** Operating state of heating circuit 2 */
  @inherit(b)
  @ext(0x11, 0x3)
  model Hc2Status is hcstatus;

  /** Room temperature of heating circuit 1 */
  @passive
  @qq(0x10)
  @zz(BROADCAST)
  @id(0x5, 0xd)
  model Hc1RoomTemp {
    /** Effective room setpoint */
    @unit("°C")
    setpoint: D1C;

    /** Room temperature */
    @unit("°C")
    value: D2C;
  }

  /** Demand sent to a heat generator */
  model demand {
    @values(Values_demand)
    status: UCH;

    /** Flow setpoint */
    @unit("°C")
    flow: UCH;

    /** Hot water setpoint */
    @unit("°C")
    hwc: UCH;

    /** Outside temperature */
    @unit("°C")
    outsidetemp: SCH;

    /** Requested power */
    @unit("%")
    power: UCH;

    @maxLength(4) ign: IGN;

    /** Operation the demand is for, without pump overrun */
    @values(Values_operation)
    operation: BI0;
  }

  /** Demand to heat generator 1 */
  @write
  @passive
  @qq(0x10)
  @zz(0x3)
  @id(0x5, 0x1)
  model Generator1Demand is demand;

  /** Demand to heat generator 2 */
  @write
  @passive
  @qq(0x10)
  @zz(0x13)
  @id(0x5, 0x1)
  model Generator2Demand is demand;

  /** State sent by a heat generator, not a measured compressor state */
  model state {
    @maxLength(1) ign: IGN;

    /** Compressor requested */
    compressor: BI3;

    /** Pump requested */
    pump: BI6;

    /** Power level */
    @unit("%")
    power: UCH;

    /** Flow temperature, 120 °C without valid sensor value */
    @unit("°C")
    @divisor(2)
    flow: UCH;

    /** Return temperature */
    @unit("°C")
    returntemp: UCH;
  }

  /** State of heat generator 1 */
  @write
  @passive
  @qq(0x3)
  @zz(0x10)
  @id(0x5, 0x3, 0x1)
  model Generator1State is state;

  /** State of heat generator 2 */
  @write
  @passive
  @qq(0x13)
  @zz(0x10)
  @id(0x5, 0x3, 0x1)
  model Generator2State is state;
}
