import "@ebusd/ebus-typespec";
import "./_templates.tsp";
using Ebus;
using Ebus.Num;
using Ebus.Dtm;
using Ebus.Str;
namespace Vaillant;

// @zz(0x06)
namespace Vmd {
  // ,VMD01,VMS 8/D

  /** off/on status values */
  enum Values_onoff {
    off: 0,
    on: 1,
  }

  /** T5 Sensor: Solar collector Temperature */
  @ext(0x5, 0)
  model T5 is ReadonlyRegister<tempsensor>;

  /** T1 Sensor: Temperature in solar back flow (from solar collector) */
  @ext(0x7, 0)
  model T1 is ReadonlyRegister<tempsensor>;

  /** T7 Sensor: Temperature at top of tank */
  @ext(0xc, 0)
  model T7 is ReadonlyRegister<tempsensor>;

  /** Solar pump relay status */
  @inherit(r)
  @ext(0xf, 0)
  model SolPumpStatus {
    /** pump relay state */
    @values(Values_onoff)
    status: UCH;
  }

  /** Solar pump actual PWM speed */
  @inherit(r)
  @ext(0x10, 0)
  model SolPumpSpeed {
    /** PWM speed command */
    @unit("%")
    value: UCH;
  }

  /** PowerOnCounter: Power On Counter (in hours) */
  @inherit(r)
  @ext(0x19, 0)
  model PowerOnCounter {
    /** power on hours */
    @unit("h")
    value: UIN;
  }

  /** Runtime of solar pump in minutes */
  @inherit(r)
  @ext(0x1a, 0)
  model RunTimePump1Minutes {
    /** runtime minutes */
    @unit("min")
    value: UCH;
  }

  /** Runtime of solar pump in hours */
  @inherit(r)
  @ext(0x1b, 0)
  model RunTimePump1Hours {
    /** runtime hours */
    @unit("h")
    value: ULG;
  }

  /** Controller time */
  @inherit(r)
  @ext(0x23, 0)
  model Time {
    /** time */
    value: VTI;
  }

  /** Controller date */
  @inherit(r)
  @ext(0x24, 0)
  model Date {
    /** date */
    @maxLength(3)
    value: HDA;
  }

  /** Desired domestic hot water temperature */
  @inherit(r)
  @ext(0x2e, 0)
  model HwcTempDesired {
    /** desired DHW temperature */
    @unit("°C")
    temp: D2C;
  }

  /** Solar pump electrical power (PWM feedback) */
  @inherit(r)
  @ext(0x31, 0)
  model SolPumpElectricalPower {
    /** electrical power consumption */
    @unit("W")
    value: UCH;
  }

  /** Drainback fill time correction (0..500 s, step 10) */
  @inherit(r, wi)
  @ext(0x33, 0)
  model FillTimeCorrection {
    /** fill time correction */
    @unit("s")
    value: UIN;
  }

  /** Maximum tank temperature */
  @inherit(r)
  @ext(0x34, 0)
  model HwcTempMax {
    /** max tank temperature */
    @unit("°C")
    temp: D2C;
  }

  /** Minimum solar pump PWM (10..100 %, step 1) */
  @inherit(r, wi)
  @ext(0x3e, 0)
  model SolPumpPowerMin {
    /** minimum pump PWM */
    @unit("%")
    value: UCH;
  }

  /** Frost protection start temperature (0..12 °C, step 1) */
  @inherit(r, wi)
  @ext(0x3f, 0)
  model FrostProtectionTempStart {
    /** frost protection start */
    @unit("°C")
    temp: D2C;
  }

  /** Frost protection stop temperature (14..20 °C, step 1) */
  @inherit(r, wi)
  @ext(0x40, 0)
  model FrostProtectionTempStop {
    /** frost protection stop */
    @unit("°C")
    temp: D2C;
  }

  /** Accumulated solar gain since installation */
  @inherit(r)
  @ext(0x56, 0)
  model YieldTotal {
    /** total yield */
    @unit("kWh")
    value: ULG;
  }

  /** Switch-off temperature difference (1..5 °C, step 1) */
  @inherit(r, wi)
  @ext(0x68, 0)
  model SolTempDiffOff {
    /** switch-off delta T */
    @unit("°C")
    temp: D2C;
  }

  /** Accumulated solar gain today */
  @inherit(r)
  @ext(0x6b, 0)
  model YieldCurrentDay {
    /** daily yield */
    @unit("kWh")
    value: ULG;
  }

  /** Accumulated solar gain previous day */
  @inherit(r)
  @ext(0x6c, 0)
  model YieldPreviousDay {
    /** previous day yield */
    @unit("kWh")
    value: ULG;
  }

  /** Accumulated solar gain current month */
  @inherit(r)
  @ext(0x6d, 0)
  model YieldCurrentMonth {
    /** monthly yield */
    @unit("kWh")
    value: ULG;
  }

  /** Accumulated solar gain current year */
  @inherit(r)
  @ext(0x6e, 0)
  model YieldCurrentYear {
    /** yearly yield */
    @unit("kWh")
    value: ULG;
  }

  /** Legionella/bypass valve setting */
  @inherit(r)
  @ext(0x86, 0)
  model LegBypValveEnabled {
    /** bypass valve enabled */
    @values(Values_onoff)
    status: UCH;
  }

  /** FlowRate */
  @inherit(r, wi)
  @ext(0x9e, 0)
  model FlowRate {
    /** chosen flow rate of the collector pump (to calculate solar gain) */
    @unit("L/min")
    @divisor(10)
    value: SIN;
  }

  /** T6 Sensor: Temperature at mid of tank */
  @ext(0xa1, 0)
  model T6 is ReadonlyRegister<tempsensor>;

  /** Switch-on temperature difference (6..20 °C, step 1) */
  @inherit(r, wi)
  @ext(0xa5, 0)
  model SolTempDiffOn {
    /** switch-on delta T */
    @unit("°C")
    temp: D2C;
  }

  /** Actual solar thermal power */
  @inherit(r)
  @ext(0xb0, 0)
  model SolThermalPower {
    /** thermal power (20 W per step) */
    @unit("W")
    @factor(20)
    value: UCH;
  }

  /** Bypass switch-over temperature (20..65 °C, step 1) */
  @inherit(r, wi)
  @ext(0xcc, 0)
  model BypassSwitchTemp {
    /** bypass switch-over temperature */
    @unit("°C")
    temp: D2C;
  }
}
