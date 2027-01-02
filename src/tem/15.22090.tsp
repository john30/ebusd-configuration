import "@ebusd/ebus-typespec";
import "./_templates.tsp";
using Ebus;
using Ebus.Num;
using Ebus.Dtm;
using Ebus.Str;
namespace Tem;

@zz(0x15)
namespace _15 {
  // TEM heat pump manager (Bartl heat pumps, e.g. WP Eco 6S-HG from PR 129, ECO 5 LS/HG)
  // The file is named after the software ID 22090 of the manager (scan ID, also in 04-094).
  //
  // Addresses
  //   The manager answers as slave 0x15. Its master address is 0x10 (slave = master + 5), so writes are
  //   master-master telegrams to 0x10, just like the ones sent by the room display.
  //
  // Parameter numbers
  //   Every value has a parameter number GG-PPP as shown on the display, e.g. 03-051.
  //   GG is the parameter group (00..31), PPP the number within the group (000..127).
  //   Both are written as plain numbers into one byte each, e.g. group 21 -> 0x15, group 23 -> 0x17.
  //   Groups used here: 00 actual values, 01 setpoints/outputs, 02 states/counters/clock, 03 heating circuit,
  //   04 global settings, 05 hot water, 06 heat manager, 07 heating circuit (mixer), 08 solar, 09/10 heat
  //   generator, 15 heat pump, 17 energy/flow meter, 21 energy meter flow, 22 outputs, 23 energy counters.
  //
  // Modules
  //   The same parameter number exists in several function modules (e.g. 02-053 is the state of the 1st and
  //   of the 2nd heat generator), so every request also names the module:
  //     0x00 global functions
  //     0x02 heat pump (1st heat generator)
  //     0x04 2nd heat generator (e.g. electric heater)
  //     0x0a heating circuit
  //     0x0e hot water
  //     0x10 heat manager
  //
  // Read a single value (PBSB 0621)
  //   QQ 15 06 21 04 GG PP II MM
  //     GG  parameter group
  //     PP  0x80 | PPP (bit 7 is always set)
  //     II  index of a sub element, 00 for single values
  //     MM  0x40 | module (bit 6 selects addressing by parameter number, see menu addressing below)
  //   Answer: header, max, min, value (templates header, limits, limits1 in _templates.tsp)
  //     header   parameter number (2 bytes, ebusd type TEM_P): (GG << 7) | PPP little endian, the upper
  //              bits are flags (0x8000 seen for actual values and states, 0x4000 for settings),
  //              data type (1 byte), unit (1 byte)
  //              type: low nibble = format, upper bits = kind of value:
  //                    0x00 unsigned, 0x01 signed byte, 0x02 on/off, 0x04 unsigned number (2 bytes),
  //                    0x09 selection, 0x0d 1 decimal (2 bytes, divisor 10), 0x0e 2 decimals (divisor 100),
  //                    0x1d counter, 0x1e time program;
  //                    0x40 limit, 0x80 setpoint, 0xc0 range (e.g. 0x4d, 0x8d, 0xc1), exact meaning unknown
  //              unit: 0x00 none, 0x02 °C, 0x04 K, 0x06 V, 0x08 %, 0x0a h, 0x0c min, 0x10 kW, 0x12 kWh,
  //                    0x1c K/min, 0x22 code, 0x26 d, 0x28 date, 0x2a hh:mm, 0x34 l/min, 0x38 K/d,
  //                    0x3c MWh, 0x44 per pulse (17-001, l or kWh depending on 17-000)
  //     max/min  limits of the value, 2 bytes each, little endian.
  //              One byte values (format 0x00/0x01 with small limits) use the low byte only. The high byte
  //              of min then holds the step: 0x00 = 1, 0x01 = 0.5, 0x09 = 0.1, e.g. 15-037
  //              "fa 00 00 01" = 0..125.0 min in steps of 0.5. Format 0x01 is signed: "ff" is -1.
  //              Selections (format 0x09) use max | (min << 16) as bit mask of the selectable values,
  //              e.g. 04-045 "11 02 22 01" = 0x01220211 = values 0, 4, 9, 17, 21, 24. The current value
  //              may be outside the mask (09-007 reads 9 with mask 0, 5, 6).
  //     value    2 bytes little endian, scaled like max/min, e.g. temp10 = SIN / 10: d7 00 = 21.5 °C;
  //              one byte values use the low byte; counters (02-080, 02-081) are HCD (4 bytes BCD)
  //              with 1 byte each for max/min
  //   Example: 10 15 06 21 04 03 b3 00 4a reads 03-051 (normal room temperature) of the heating circuit.
  //
  // Write a single value (PBSB 0623)
  //   QQ 10 06 23 NN GG PP II MM <value>
  //   Same address bytes as for reading, followed by the new value in the same encoding as the answer.
  //   Example: 10 10 06 23 06 03 b3 00 4a d7 00 sets 03-051 to 21.5 °C.
  //
  // Read a block (PBSB 0622)
  //   QQ 15 06 22 04 GG PP II MM
  //   Used for values longer than one parameter: the answer is the raw data without header/max/min,
  //   II selects the part. Writes use PBSB 0623 with the same address bytes, followed by the data.
  //   Holidays 03-071 (heating circuit): parts 0x00..0x02 = holiday period 1..3, 10 bytes each
  //   (start and end as days since 31.12.1899, 6 bytes unused, empty periods read as 2). They are read as
  //   one chained message.
  //
  // Time programs
  //   Heating circuit (module 0x0a): 03-061, 03-062, 03-063 = heating program 1..3
  //   Hot water (module 0x0e): 05-061 hot water, 05-062 legionella protection, 05-064 circulation
  //   Each program consists of 10 parts, read with 0622 and written with 0623:
  //     part 0x00      assignment, 10 bytes
  //     part 0x01..08  day programs, 10 bytes each
  //     part 0x09      day programs, 4 bytes
  //   Part 0x00:
  //     byte 0     number of different day programs - 1 (0x00..0x06)
  //     byte 1     number of day blocks (groups of more than one day with the same day program)
  //     byte 2..8  day program used on Mo, Tu, We, Th, Fr, Sa, Su
  //     byte 9     0x00
  //     e.g. 0x03 0x03 0x00 0x00 0x01 0x01 0x02 0x02 0x03 0x00: Mo+Tu, We+Th, Fr+Sa, Su
  //   Parts 0x01..0x09 are one chain of 84 bytes = 7 slots of 12 bytes. Each slot is one day program
  //   from 00:00 to 24:00 with 1 bit per 15 minutes, bit 0 of the first byte = 00:00-00:15.
  //   The slots do not end at part boundaries (part 0x02 starts with the last 2 bytes of slot 0).
  //   Slots 0..n-1 hold day programs 0..n-1, the remaining slots are not used. The room display fills
  //   them with copies (e.g. 0 1 2 3 2 1 0 or 0 1 2 3 0 0 0), the manager may return them as zero.
  //   The manager may renumber the day programs after a write, e.g. written Mo..Su = 0 0 0 0 3 2 1 was
  //   read back as 0 0 0 0 1 2 3 with the slots moved accordingly. There is no fixed order though:
  //   05-064 set on the display reads Mo..Su = 1 0 0 0 0 0 0, so the slots are always taken by number.
  //   Identical day programs are not merged: the assignment in part 0 alone defines the day blocks.
  //   Therefore every program is read as one chained message (part length 10), decoded as assignment
  //   plus day programs program0..program6. The room display always writes all parts and reads them back.
  //   Chained writes are not possible: ebusd requires 2 spare bytes per chain and one length for all parts,
  //   which does not fit 3 x 10 bytes (holidays) or 9 x 10 + 4 bytes (time programs). Therefore every part
  //   has its own write message (...WritePart0..9 as raw hex, holidays per period). The manager only takes
  //   over complete writes: a time program needs all parts, part 0 first (tested with 05-064), the holidays
  //   need all 3 periods, period 1 first (tested with 03-071, a single period is ignored).
  //   Reading the program number itself with 0621 (e.g. 03-061) answers type 0x1e with value 0x0001
  //   for the heating and 0x0003 for the hot water programs (meaning unknown).
  //
  // Access level
  //   Most settings are only accessible on the expert level. Without an active expert code the manager
  //   answers "ff 9f" (also returned for parameters not available in the module). The current level is read from 04-043 (0 user, 2 expert), the
  //   messages of the expert level are therefore conditioned on Globals.GlobalAccessLevel.
  //   The expert level is entered by writing the code to 04-042 (0..999). It falls back to the user level
  //   after a timeout or when a wrong code is written. Reading 04-042 does not show the code.
  //
  // Menu addressing (not used here)
  //   The room display also uses a second scheme: QQ 15 06 21 04 <page> <0x80|entry> 00 <module>, i.e.
  //   module without bit 6 and the position of the value on a menu page (pages 0x63..0x7d).
  //   The position depends on access level, software version and configuration, so it is not suitable
  //   for a configuration file.
  //
  // Notes
  //   Energy values (17-xxx, 21-xxx, 23-xxx) need a flow meter, otherwise they are meaningless.
  //   Messages of the 2nd heat generator answer with an error if it is not present.

  enum Values_OnOff {
    off: 0,
    on: 1,
  }

  /** compressor output, values 1/2 assumed from the maximum 2 reported by the manager */
  enum Values_EhpCompressor {
    off: 0,
    stage_1: 1,
    stage_2: 2,
  }

  enum Values_GlobalCommands {
    no_function: 0,
    clear_datalogger: 4,
    device_reset: 9,
    clear_error_memory: 17,
    unlock: 21,
    oem_unlock: 24,
  }

  enum Values_GlobalAccessLevel {
    user: 0,
    expert: 2,
  }

  enum Values_EhpOperatingState {
    off: 0,
    heating: 1,
    heating_prerun: 2,
    externally_locked: 3,
    cooling: 4,
    cooling_prerun: 5,
    defrost_prerun: 6,
    defrost: 7,
    fault: 8,
    dripping: 9,
    dt_monitoring: 10,
    defrost_preheating: 11,
    defrost_1: 12,
  }

  enum Values_EhpOperatingMode {
    off: 0,
    auto: 1,
    manual_heating: 4,
    source_pump: 6,
  }

  enum Values_EhpType {
    none: 0,
    controllable_without_protection: 1,
    heat_pump_without_cooling: 5,
    heat_pump_with_cooling: 6,
    heat_pump_free_cooling: 9,
  }

  enum Values_EhpApplicationType {
    inactive: 0,
    brine_water: 1,
    brine_water_high_temp: 2,
    brine_water_tandem: 3,
    brine_water_tandem_modulating: 4,
    brine_water_reversible: 5,
    brine_water_reversible_tandem: 6,
    brine_water_reversible_tandem_modulating: 7,
    air: 8,
    air_high_temp: 9,
    air_tandem: 10,
    air_tandem_modulating: 11,
    air_reversible: 12,
    air_reversible_tandem: 13,
    air_reversible_tandem_modulating: 14,
  }

  enum Values_EhpEbusAddress {
    none: 0,
    hg1: 11,
    hg2: 12,
    hg3: 13,
    hg4: 14,
    hg5: 15,
    hg6: 22,
    hg7: 23,
    hg8: 24,
  }

  enum Values_EhpConditionalEnable {
    enabled: 0,
    locked: 1,
    bivalence_point: 2,
    bivalence_point_1: 3,
  }

  /** -1 (inverted) is 255, ebusd does not accept negative values in value lists */
  enum Values_EhpExternalLock {
    unlocked: 0,
    locked: 1,
    inverted: 255,
  }

  enum Values_EhpOperatingModePump {
    on_with_demand: 0,
    on_with_heat_generator: 1,
    off: 2,
    on_with_hc_pump_1: 3,
    on_with_hg_pump_1_2: 4,
    on_with_hg_pump_1_2_and_hc_pump_1: 5,
  }

  enum Values_HwcOperatingState {
    off: 0,
    normal_charging: 1,
    comfort_charging: 2,
    forced_throttling: 3,
    forced_charging: 4,
    fault: 5,
  }

  enum Values_HwcOperatingMode {
    no_charging: 0,
    auto: 1,
    normal_temp: 2,
  }

  enum Values_HwcApplicationType {
    inactive: 0,
    charging_pump: 1,
    diverter_valve: 2,
    charging_pump_circulation: 3,
    diverter_valve_circulation: 4,
  }

  enum Values_HwcModeChargingPumpOverrun {
    time_based: 0,
    temp_based: 1,
    heat_generator_based: 2,
  }

  enum Values_HwcCirculationPumpOperatingMode {
    inactive: 0,
    time_program: 1,
  }

  enum Values_HwcPump {
    inactive: 0,
    hc_pump_active: 1,
  }

  /** 2 does not exist, 7 is shown without description on the display */
  enum Values_HwcModeCharging {
    off: 0,
    standard: 1,
    hw_setpoint: 3,
    thermostat: 4,
    local_charging: 5,
    reheating: 6,
  }

  enum Values_ForcedEnergyNumber {
    none: 0,
    negative: 1,
    positive: 2,
    both: 3,
  }

  enum Values_HcOperatingState {
    off: 0,
    normal_heating: 1,
    reduced_heating: 3,
    frost_protection: 4,
    forced_consumption: 5,
    forced_throttling: 6,
    holiday: 7,
    party: 8,
    normal_cooling: 9,
    reduced_cooling: 11,
    fault: 12,
    manual: 13,
    protective_cooling: 14,
    party_cooling: 15,
    drying_heat_up: 16,
    drying_hold: 17,
    drying_cool_down: 18,
    drying_end: 19,
  }

  enum Values_HcOperatingMode {
    standby: 0,
    auto_1: 1,
    auto_2: 2,
    auto_3: 3,
    normal: 4,
    reduced: 5,
    standby_hw_enabled: 6,
    manual_heating: 7,
  }

  enum Values_HcApplicationType {
    inactive: 0,
    pump_circuit: 1,
    pump_circuit_cooling: 2,
    mixer_circuit: 3,
    mixer_circuit_cooling: 4,
  }

  enum Values_HcType {
    mixer_3_point: 0,
    mixer_2_point: 1,
    pump_circuit: 2,
    none: 3,
  }

  enum Values_HmOperatingState {
    off: 0,
    heating: 1,
    cooling: 2,
    fault: 16,
  }

  enum Values_HmOperatingMode {
    off: 0,
    auto: 1,
    manual: 2,
    manual_heating: 4,
    manual_cooling: 5,
  }

  enum Values_HmApplicationType {
    none: 0,
    buffer: 1,
    buffer_hw: 2,
    reversible_buffer: 3,
    buffer_hw_cooling_buffer: 4,
  }

  enum Values_HmBuffer {
    none: 0,
    heating_buffer: 1,
    combi_buffer: 2,
  }

  enum Values_HmSequenceChangeTime {
    none: 0,
    after_1_week: 1,
    after_2_weeks: 2,
    after_3_weeks: 3,
    after_4_weeks: 4,
    after_5_weeks: 5,
    after_6_weeks: 6,
    after_7_weeks: 7,
    other: 8,
  }

  enum Values_ZhOperatingMode {
    off: 0,
    auto: 1,
    manual_heating: 4,
  }

  enum Values_ZhOperatingState {
    off: 0,
    heating: 1,
    heating_prerun: 2,
    externally_locked: 3,
    cooling: 4,
    cooling_prerun: 5,
    defrost_prerun: 6,
    defrost: 7,
    fault: 8,
    dripping: 9,
    dt_monitoring: 10,
    defrost_preheating: 11,
    defrost_1: 12,
    bivalence_shutdown: 26,
  }

  namespace Globals {
    /** default *r */
    @zz(0x15)
    @base(0x06, 0x21)
    model r {}

    /** default *w */
    @write
    @zz(0x10)
    @base(0x06, 0x23)
    model w {}

    /** Access level 04-043 */
    @inherit(r)
    @ext(0x04, 0xab, 0x00, 0x4a)
    model GlobalAccessLevel {
      ...limits<SIN>;

      /** Current access level for the settings */
      @values(Values_GlobalAccessLevel)
      value: status;
    }

    /** Set global password (256) 04-042 */
    @inherit(w)
    @ext(0x04, 0xaa, 0x00, 0x40)
    model GlobalPasswordWrite {
      /** 256 */
      value: UIN;
    }
  }
  /** Heat pump */
  namespace Wp {
    /** default *r */
    @zz(0x15)
    @base(0x06, 0x21)
    model r {}

    /** default *w */
    @write
    @zz(0x10)
    @base(0x06, 0x23)
    model w {}

    /** Outside temperature 00-000 */
    @inherit(r)
    @ext(0x00, 0x80, 0x00, 0x42)
    model EhpOutsideTemp {
      ...limits<temp10>;

      /** Outside temperature */
      value: temp10;
    }

    /** Heat generator flow temperature 00-007 */
    @inherit(r)
    @ext(0x00, 0x87, 0x00, 0x42)
    model EhpFlowTempActual {
      ...limits<temp10>;

      /** Heat generator flow temperature */
      value: temp10;
    }

    /** Heat generator requested flow temperature setpoint 01-007 */
    @inherit(r)
    @ext(0x01, 0x87, 0x00, 0x42)
    model EhpFlowTempSetpoint {
      ...limits<temp10>;

      /** Calculated setpoint for the heat generator flow temperature */
      value: temp10;
    }

    /** Heat generator return temperature 00-008 */
    @inherit(r)
    @ext(0x00, 0x88, 0x00, 0x42)
    model EhpReturnTempActual {
      ...limits<temp10>;

      /** Heat generator return temperature */
      value: temp10;
    }

    /** Heat source outlet temperature 00-070 */
    @inherit(r)
    @ext(0x00, 0xc6, 0x00, 0x42)
    model EhpSourceTempOutlet {
      ...limits<temp10>;

      /** Heat source outlet temperature from the evaporator */
      value: temp10;
    }

    /** Heat source inlet temperature 00-071 */
    @inherit(r)
    @ext(0x00, 0xc7, 0x00, 0x42)
    model EhpSourceTempInlet {
      ...limits<temp10>;

      /** Heat source inlet temperature to the evaporator */
      value: temp10;
    }

    /** Hot gas temperature 00-072 */
    @inherit(r)
    @ext(0x00, 0xc8, 0x00, 0x42)
    model EhpHotGasTemp {
      ...limits<temp10>;

      /** Hot gas temperature in the refrigerant circuit */
      value: temp10;
    }

    /** State 02-053 */
    @inherit(r)
    @ext(0x02, 0xb5, 0x00, 0x42)
    model EhpOperatingState {
      ...limits<SIN>;

      /** Heat pump state */
      @values(Values_EhpOperatingState)
      value: status;
    }

    /** Switching cycles 02-080 */
    @inherit(r)
    @ext(0x02, 0xd0, 0x00, 0x42)
    model EhpSwitchingCycles1 {
      ...limitsCounter;

      /** Compressor switching cycles */
      value: HCD;
    }

    /** Operating hours 02-081 */
    @inherit(r)
    @ext(0x02, 0xd1, 0x00, 0x42)
    model EhpOperatingHours1 {
      ...limitsCounter;

      /** Compressor operating hours */
      ...hours_minutes;
    }

    /** Operating hours 2nd stage 02-082 */
    @inherit(r)
    @ext(0x02, 0xd2, 0x00, 0x42)
    model EhpOperatingHours2 {
      ...limitsCounter;

      /** Compressor operating hours 2nd stage */
      ...hours_minutes;
    }

    /** Switching cycles 2nd stage 02-083 */
    @inherit(r)
    @ext(0x02, 0xd3, 0x00, 0x42)
    model EhpSwitchingCycles2 {
      ...limitsCounter;

      /** Compressor switching cycles 2nd stage */
      value: HCD;
    }

    /** Flow temperature separate hot water energy metering 21-004 */
    @inherit(r)
    @ext(0x15, 0x84, 0x00, 0x42)
    model EhpHwChargingFlowTemp {
      ...limits<temp10>;

      /** Flow temperature for the separate hot water charging energy metering */
      value: temp10;
    }

    /** Heat generator type 09-007 */
    @inherit(r)
    @ext(0x09, 0x87, 0x00, 0x42)
    model EhpType {
      ...limits<SIN>;

      /** Heat generator type */
      @values(Values_EhpType)
      value: status;
    }

    /** Heat generator type 09-007 */
    @inherit(w)
    @ext(0x09, 0x87, 0x00, 0x42)
    model EhpTypeWrite {
      /** Heat generator type */
      @values(Values_EhpType)
      value: status;
    }

    /** Heat generator operating mode 09-075 */
    @inherit(r)
    @ext(0x09, 0xcb, 0x00, 0x42)
    model EhpOperatingMode {
      ...limits<SIN>;

      /** Heat generator operating mode */
      @values(Values_EhpOperatingMode)
      value: status;
    }

    /** Heat generator operating mode 09-075 */
    @inherit(w)
    @ext(0x09, 0xcb, 0x00, 0x42)
    model EhpOperatingModeWrite {
      /** Heat generator operating mode */
      @values(Values_EhpOperatingMode)
      value: status;
    }

    /** Heat pump application type 15-006 */
    @inherit(r)
    @ext(0x0f, 0x86, 0x00, 0x42)
    model EhpApplicationType {
      ...limits<SIN>;

      /** Loads a predefined parameter set for the heat pump function */
      @values(Values_EhpApplicationType)
      value: status;
    }

    /** Heat pump application type 15-006 */
    @inherit(w)
    @ext(0x0f, 0x86, 0x00, 0x42)
    model EhpApplicationTypeWrite {
      /** Loads a predefined parameter set for the heat pump function */
      @values(Values_EhpApplicationType)
      value: status;
    }

    /** Compressor 01-076 */
    @inherit(r)
    @ext(0x01, 0xcc, 0x00, 0x42)
    model EhpCompressor {
      ...limits<SIN>;

      /** Output for the compressor */
      @values(Values_EhpCompressor)
      value: status;
    }

    /** Diverter valve passive cooling 01-086 */
    @inherit(r)
    @ext(0x01, 0xd6, 0x00, 0x42)
    model EhpPassiveCoolingDiverterValve {
      ...limits<SIN>;

      /** Output for the passive cooling diverter valve */
      @values(Values_OnOff)
      value: status;
    }

    /** Evaporator temperature 00-074 */
    @inherit(r)
    @ext(0x00, 0xca, 0x00, 0x42)
    model EhpEvaporatorTemp is readTemp10;

    /** Successful defrost cycles 02-062 */
    @inherit(r)
    @ext(0x02, 0xbe, 0x00, 0x42)
    model EhpDefrostCyclesSuccessful is readNumber;

    /** Failed defrost cycles 02-063 */
    @inherit(r)
    @ext(0x02, 0xbf, 0x00, 0x42)
    model EhpDefrostCyclesFailed is readNumber;

    /** DT reference 1 02-064 */
    @inherit(r)
    @ext(0x02, 0xc0, 0x00, 0x42)
    model EhpDtReference {
      ...limits<temp10K>;
      value: temp10K;
    }

    /** Flow rate energy metering 21-002 */
    @inherit(r)
    @ext(0x15, 0x82, 0x00, 0x42)
    model EhpFlowRateEnergyMeter {
      ...limits<SIN>;

      @unit("l/min")
      @divisor(10)
      value: SIN;
    }

    /** Current heating power 23-003 (energy metering, needs a flow meter) */
    @inherit(r)
    @ext(0x17, 0x83, 0x00, 0x42)
    model EhpHeatingPower {
      ...limits<SIN>;

      @unit("kW")
      @divisor(100)
      value: UIN;
    }

    /** Heating energy kWh part (0-999.9) 23-001 */
    @inherit(r)
    @ext(0x17, 0x81, 0x00, 0x42)
    model EhpHeatingEnergyKwh is readEnergyKwh10;

    /** Heating energy MWh part 23-010 */
    @inherit(r)
    @ext(0x17, 0x8a, 0x00, 0x42)
    model EhpHeatingEnergyMwh is readEnergyMwh;

    /** Hot water energy kWh part 23-006 */
    @inherit(r)
    @ext(0x17, 0x86, 0x00, 0x42)
    model EhpHwEnergyKwh is readEnergyKwh10;

    /** Hot water energy MWh part 23-013 */
    @inherit(r)
    @ext(0x17, 0x8d, 0x00, 0x42)
    model EhpHwEnergyMwh is readEnergyMwh;

    /** Defrost energy kWh part 23-004 */
    @inherit(r)
    @ext(0x17, 0x84, 0x00, 0x42)
    model EhpDefrostEnergyKwh is readEnergyKwh10;

    /** Defrost energy MWh part 23-011 */
    @inherit(r)
    @ext(0x17, 0x8b, 0x00, 0x42)
    model EhpDefrostEnergyMwh is readEnergyMwh;
  }
  @condition(Globals.GlobalAccessLevel.value, "'expert'")
  namespace Wp.expertlevel {
    /** eBUS heat generator address 04-027 */
    @inherit(r)
    @ext(0x04, 0x9b, 0x00, 0x42)
    model EhpEbusAddress {
      ...limits<SIN>;

      /** Integrates a burner control unit into the heat generator function. */
      @values(Values_EhpEbusAddress)
      value: status;
    }

    /** eBUS heat generator address 04-027 */
    @inherit(w)
    @ext(0x04, 0x9b, 0x00, 0x42)
    model EhpEbusAddressWrite {
      /** Integrates a burner control unit into the heat generator function. */
      @values(Values_EhpEbusAddress)
      value: status;
    }

    /** Heat generator pump overrun time 09-000 */
    @inherit(r)
    @ext(0x09, 0x80, 0x00, 0x42)
    model EhpOverrunTimePump {
      ...limits<SIN>;

      /** After the heat generator demand ends, the heat generator pump keeps running for this overrun time. */
      @unit("min")
      @divisor(10)
      value: SIN;
    }

    /** Heat generator pump overrun time 09-000 */
    @inherit(w)
    @ext(0x09, 0x80, 0x00, 0x42)
    model EhpOverrunTimePumpWrite {
      /** After the heat generator demand ends, the heat generator pump keeps running for this overrun time. */
      @unit("min")
      @divisor(10)
      value: SIN;
    }

    /** Heat generator start delay 09-004 */
    @inherit(r)
    @ext(0x09, 0x84, 0x00, 0x42)
    model EhpStartupDelay {
      ...limits<SIN>;

      /** Start delay of the heat generator after a heat demand. */
      @unit("min")
      @divisor(10)
      value: SIN;
    }

    /** Heat generator start delay 09-004 */
    @inherit(w)
    @ext(0x09, 0x84, 0x00, 0x42)
    model EhpStartupDelayWrite {
      /** Start delay of the heat generator after a heat demand. */
      @unit("min")
      @divisor(10)
      value: SIN;
    }

    /** Conditional enable heat generator 09-011 */
    @inherit(r)
    @ext(0x09, 0x8b, 0x00, 0x42)
    model EhpConditionalEnable {
      ...limits<SIN>;

      /** Sets a conditional enable for the heat generator. */
      @values(Values_EhpConditionalEnable)
      value: status;
    }

    /** Conditional enable heat generator 09-011 */
    @inherit(w)
    @ext(0x09, 0x8b, 0x00, 0x42)
    model EhpConditionalEnableWrite {
      /** Sets a conditional enable for the heat generator. */
      @values(Values_EhpConditionalEnable)
      value: status;
    }

    /** Outside temperature enable 09-012 */
    @inherit(r)
    @ext(0x09, 0x8c, 0x00, 0x42)
    model EhpOutsideTempEnable {
      ...limits1<temp2_sch>;

      /** Outside temperature at which the conditional enable of the heat generator takes place. */
      value: temp2_sch;

      @maxLength(1) ign: IGN;
    }

    /** Outside temperature enable 09-012 */
    @inherit(w)
    @ext(0x09, 0x8c, 0x00, 0x42)
    model EhpOutsideTempEnableWrite {
      /** Outside temperature at which the conditional enable of the heat generator takes place. */
      value: temp2_sch;

      @maxLength(1) ign: IGN;
    }

    /** Manual mode setpoint 09-020 */
    @inherit(r)
    @ext(0x09, 0x94, 0x00, 0x42)
    model EhpManualModeTempSetpoint {
      ...limits<SIN>;

      /** Setpoint for the heat generator flow temperature in manual mode. */
      value: temp10;
    }

    /** Manual mode setpoint 09-020 */
    @inherit(w)
    @ext(0x09, 0x94, 0x00, 0x42)
    model EhpManualModeTempSetpointWrite {
      /** Setpoint for the heat generator flow temperature in manual mode. */
      value: temp10;
    }

    /** Heat generator control switch-off differential 09-021 */
    @inherit(r)
    @ext(0x09, 0x95, 0x00, 0x42)
    model EhpShutdownDifferentialTemp {
      ...limits<temp10K>;

      /** The heat generator switches off when its flow sensor exceeds the flow setpoint plus this value. */
      value: temp10K;
    }

    /** Heat generator control switch-off differential 09-021 */
    @inherit(w)
    @ext(0x09, 0x95, 0x00, 0x42)
    model EhpShutdownDifferentialTempWrite {
      /** The heat generator switches off when its flow sensor exceeds the flow setpoint plus this value. */
      value: temp10K;
    }

    /** Heat generator minimum standstill time 09-023 */
    @inherit(r)
    @ext(0x09, 0x97, 0x00, 0x42)
    model EhpStandstillTimeMin {
      ...limits<SIN>;

      /** Minimum standstill time after the heat generator was switched off. */
      @unit("min")
      @divisor(10)
      value: SIN;
    }

    /** Heat generator minimum standstill time 09-023 */
    @inherit(w)
    @ext(0x09, 0x97, 0x00, 0x42)
    model EhpStandstillTimeMinWrite {
      /** Minimum standstill time after the heat generator was switched off. */
      @unit("min")
      @divisor(10)
      value: SIN;
    }

    /** Heat generator minimum run time 09-031 */
    @inherit(r)
    @ext(0x09, 0x9f, 0x00, 0x42)
    model EhpRuntimeMin {
      ...limits<SIN>;

      /** Minimum run time of the heat generator after switching on. */
      @unit("min")
      @divisor(10)
      value: SIN;
    }

    /** Heat generator minimum run time 09-031 */
    @inherit(w)
    @ext(0x09, 0x9f, 0x00, 0x42)
    model EhpRuntimeMinWrite {
      /** Minimum run time of the heat generator after switching on. */
      @unit("min")
      @divisor(10)
      value: SIN;
    }

    /** External heat generator lock 09-074 */
    @inherit(r)
    @ext(0x09, 0xca, 0x00, 0x42)
    model EhpExternalLock {
      ...limits1<SCH>;

      @values(Values_EhpExternalLock)
      value: SCH;

      @maxLength(1) ign: IGN;
    }

    /** External heat generator lock 09-074 */
    @inherit(w)
    @ext(0x09, 0xca, 0x00, 0x42)
    model EhpExternalLockWrite {
      @values(Values_EhpExternalLock)
      value: SCH;

      @maxLength(1) ign: IGN;
    }

    /** Heat generator return temperature offset 09-079 */
    @inherit(r)
    @ext(0x09, 0xcf, 0x00, 0x42)
    model EhpOffsetReturn {
      ...limits1<temp10K_sch>;

      /** Adjusts the measured heat generator return temperature. */
      value: temp10K_sch;

      @maxLength(1) ign: IGN;
    }

    /** Heat generator return temperature offset 09-079 */
    @inherit(w)
    @ext(0x09, 0xcf, 0x00, 0x42)
    model EhpOffsetReturnWrite {
      /** Adjusts the measured heat generator return temperature. */
      value: temp10K_sch;

      @maxLength(1) ign: IGN;
    }

    /** Heat generator pump operating mode 09-099 */
    @inherit(r)
    @ext(0x09, 0xe3, 0x00, 0x42)
    model EhpOperatingModePump {
      ...limits<SIN>;

      /** Heat generator pump enabled with */
      @values(Values_EhpOperatingModePump)
      value: status;
    }

    /** Heat generator pump operating mode 09-099 */
    @inherit(w)
    @ext(0x09, 0xe3, 0x00, 0x42)
    model EhpOperatingModePumpWrite {
      /** Heat generator pump enabled with */
      @values(Values_EhpOperatingModePump)
      value: status;
    }

    /** Heat generator maximum flow temperature 10-031 */
    @inherit(r)
    @ext(0x0a, 0x9f, 0x00, 0x42)
    model EhpFlowTempMax {
      ...limits<temp10>;

      /** The heat generator is switched off unconditionally when its maximum temperature is exceeded. */
      value: temp10;
    }

    /** Heat generator maximum flow temperature 10-031 */
    @inherit(w)
    @ext(0x0a, 0x9f, 0x00, 0x42)
    model EhpFlowTempMaxWrite {
      /** The heat generator is switched off unconditionally when its maximum temperature is exceeded. */
      value: temp10;
    }

    /** Switch-on differential after maximum temperature shutdown 10-037 */
    @inherit(r)
    @ext(0x0a, 0xa5, 0x00, 0x42)
    model EhpStartupDifferentialTempMaxShutdown {
      ...limits<temp10>;

      /** Hysteresis for switching on again after a maximum flow temperature shutdown. */
      value: temp10;
    }

    /** Switch-on differential after maximum temperature shutdown 10-037 */
    @inherit(w)
    @ext(0x0a, 0xa5, 0x00, 0x42)
    model EhpStartupDifferentialTempMaxShutdownWrite {
      /** Hysteresis for switching on again after a maximum flow temperature shutdown. */
      value: temp10;
    }

    /** Hot gas maximum temperature 15-010 */
    @inherit(r)
    @ext(0x0f, 0x8a, 0x00, 0x42)
    model EhpHotGasTempMax {
      ...limits<temp10>;

      /** When the hot gas temperature exceeds this value, the compressor is switched off immediately and a hot gas fault is raised. */
      value: temp10;
    }

    /** Hot gas maximum temperature 15-010 */
    @inherit(w)
    @ext(0x0f, 0x8a, 0x00, 0x42)
    model EhpHotGasTempMaxWrite {
      /** When the hot gas temperature exceeds this value, the compressor is switched off immediately and a hot gas fault is raised. */
      value: temp10;
    }

    /** Minimum condenser flow rate 15-011 */
    @inherit(r)
    @ext(0x0f, 0x8b, 0x00, 0x42)
    model EhpCondenserFlowRateMin {
      ...limits1<flow10_uch>;
      value: flow10_uch;
      @maxLength(1) ign: IGN;
    }

    /** Minimum condenser flow rate 15-011 */
    @inherit(w)
    @ext(0x0f, 0x8b, 0x00, 0x42)
    model EhpCondenserFlowRateMinWrite {
      value: flow10_uch;
      @maxLength(1) ign: IGN;
    }

    /** Source pump standstill time in passive cooling 15-020 */
    @inherit(r)
    @ext(0x0f, 0x94, 0x00, 0x42)
    model EhpStandstillTimeSourcePump is readMinutes;

    /** Source pump standstill time in passive cooling 15-020 */
    @inherit(w)
    @ext(0x0f, 0x94, 0x00, 0x42)
    model EhpStandstillTimeSourcePumpWrite {
      @unit("min")
      value: UIN;
    }

    /** Source pump overrun time 15-021 */
    @inherit(r)
    @ext(0x0f, 0x95, 0x00, 0x42)
    model EhpOverrunTimeSourcePump {
      ...limits<SIN>;

      @unit("min")
      @divisor(10)
      value: UIN;
    }

    /** Source pump overrun time 15-021 */
    @inherit(w)
    @ext(0x0f, 0x95, 0x00, 0x42)
    model EhpOverrunTimeSourcePumpWrite is writeMinutes10;

    /** Heat source outlet frost protection temperature 15-022 */
    @inherit(r)
    @ext(0x0f, 0x96, 0x00, 0x42)
    model EhpFrostProtectionTempSourceOutlet is readTemp10;

    /** Heat source outlet frost protection temperature 15-022 */
    @inherit(w)
    @ext(0x0f, 0x96, 0x00, 0x42)
    model EhpFrostProtectionTempSourceOutletWrite is writeTemp10;

    /** Heat source pump cycle time 15-023 */
    @inherit(r)
    @ext(0x0f, 0x97, 0x00, 0x42)
    model EhpSourcePumpCycleTime is readMinutes;

    /** Heat source pump cycle time 15-023 */
    @inherit(w)
    @ext(0x0f, 0x97, 0x00, 0x42)
    model EhpSourcePumpCycleTimeWrite {
      @unit("min")
      value: UIN;
    }

    /** Source frost protection switch-off offset 15-025 */
    @inherit(r)
    @ext(0x0f, 0x99, 0x00, 0x42)
    model EhpSourceFrostProtectionShutdownOffset {
      ...limits<SIN>;

      @unit("K")
      @divisor(10)
      value: UIN;
    }

    /** Source frost protection switch-off offset 15-025 */
    @inherit(w)
    @ext(0x0f, 0x99, 0x00, 0x42)
    model EhpSourceFrostProtectionShutdownOffsetWrite {
      @unit("K")
      @divisor(10)
      value: UIN;
    }

    /** Heat source inlet frost protection temperature 15-031 */
    @inherit(r)
    @ext(0x0f, 0x9f, 0x00, 0x42)
    model EhpFrostProtectionTempSourceInlet {
      ...limits<SIN>;
      value: temp10;
    }

    /** Heat source inlet frost protection temperature 15-031 */
    @inherit(w)
    @ext(0x0f, 0x9f, 0x00, 0x42)
    model EhpFrostProtectionTempSourceInletWrite is writeTemp10;

    /** Low pressure fault delay heating mode 15-037 */
    @inherit(r)
    @ext(0x0f, 0xa5, 0x00, 0x42)
    model EhpLowPressureErrorDelayHeating {
      ...limits1<mins2_uch>;
      value: mins2_uch;
      @maxLength(1) ign: IGN;
    }

    /** Low pressure fault delay heating mode 15-037 */
    @inherit(w)
    @ext(0x0f, 0xa5, 0x00, 0x42)
    model EhpLowPressureErrorDelayHeatingWrite {
      value: mins2_uch;
      @maxLength(1) ign: IGN;
    }

    /** Low pressure fault delay 15-046 */
    @inherit(r)
    @ext(0x0f, 0xae, 0x00, 0x42)
    model EhpLowPressureErrorDelay {
      ...limits1<mins2_uch>;
      value: mins2_uch;
      @maxLength(1) ign: IGN;
    }

    /** Low pressure fault delay 15-046 */
    @inherit(w)
    @ext(0x0f, 0xae, 0x00, 0x42)
    model EhpLowPressureErrorDelayWrite {
      value: mins2_uch;
      @maxLength(1) ign: IGN;
    }

    /** Heat generator pump frost threshold 15-048 */
    @inherit(r)
    @ext(0x0f, 0xb0, 0x00, 0x42)
    model EhpFrostProtectionTempPump {
      ...limits1<temp2_sch>;
      value: temp2_sch;
      @maxLength(1) ign: IGN;
    }

    /** Heat generator pump frost threshold 15-048 */
    @inherit(w)
    @ext(0x0f, 0xb0, 0x00, 0x42)
    model EhpFrostProtectionTempPumpWrite {
      value: temp2_sch;
      @maxLength(1) ign: IGN;
    }

    /** Source outlet temperature offset 15-060 */
    @inherit(r)
    @ext(0x0f, 0xbc, 0x00, 0x42)
    model EhpOffsetSourceOutlet {
      ...limits<temp10>;

      @unit("K")
      @divisor(10)
      value: SIN;
    }

    /** Source outlet temperature offset 15-060 */
    @inherit(w)
    @ext(0x0f, 0xbc, 0x00, 0x42)
    model EhpOffsetSourceOutletWrite is writeTemp10K;

    /** Configuration source pressure fault 15-070 */
    @inherit(r)
    @ext(0x0f, 0xc6, 0x00, 0x42)
    model EhpConfigurationSourcePressureError is readNumber1;

    /** Configuration source pressure fault 15-070 */
    @inherit(w)
    @ext(0x0f, 0xc6, 0x00, 0x42)
    model EhpConfigurationSourcePressureErrorWrite is writeNumber1;

    /** Configuration source pump motor protection fault 15-071 */
    @inherit(r)
    @ext(0x0f, 0xc7, 0x00, 0x42)
    model EhpConfigurationSourcePumpMotorError is readNumber1;

    /** Configuration source pump motor protection fault 15-071 */
    @inherit(w)
    @ext(0x0f, 0xc7, 0x00, 0x42)
    model EhpConfigurationSourcePumpMotorErrorWrite is writeNumber1;

    /** Configuration compressor motor protection fault 15-072 */
    @inherit(r)
    @ext(0x0f, 0xc8, 0x00, 0x42)
    model EhpConfigurationCompressorMotorError is readNumber1;

    /** Configuration compressor motor protection fault 15-072 */
    @inherit(w)
    @ext(0x0f, 0xc8, 0x00, 0x42)
    model EhpConfigurationCompressorMotorErrorWrite is writeNumber1;

    /** Configuration high pressure fault 15-075 */
    @inherit(r)
    @ext(0x0f, 0xcb, 0x00, 0x42)
    model EhpConfigurationHighPressureError is readNumber1;

    /** Configuration high pressure fault 15-075 */
    @inherit(w)
    @ext(0x0f, 0xcb, 0x00, 0x42)
    model EhpConfigurationHighPressureErrorWrite is writeNumber1;

    /** Configuration low pressure fault 15-076 */
    @inherit(r)
    @ext(0x0f, 0xcc, 0x00, 0x42)
    model EhpConfigurationLowPressureError is readNumber1;

    /** Configuration low pressure fault 15-076 */
    @inherit(w)
    @ext(0x0f, 0xcc, 0x00, 0x42)
    model EhpConfigurationLowPressureErrorWrite is writeNumber1;

    /** Configuration heat source frost protection fault 15-077 */
    @inherit(r)
    @ext(0x0f, 0xcd, 0x00, 0x42)
    model EhpConfigurationSourceFrostProtectionTempError is readNumber1;

    /** Configuration heat source frost protection fault 15-077 */
    @inherit(w)
    @ext(0x0f, 0xcd, 0x00, 0x42)
    model EhpConfigurationSourceFrostProtectionTempErrorWrite is writeNumber1;

    /** Configuration condenser frost protection fault 15-079 */
    @inherit(r)
    @ext(0x0f, 0xcf, 0x00, 0x42)
    model EhpConfigurationCondenserFrostProtectionTempError is readNumber1;

    /** Configuration condenser frost protection fault 15-079 */
    @inherit(w)
    @ext(0x0f, 0xcf, 0x00, 0x42)
    model EhpConfigurationCondenserFrostProtectionTempErrorWrite
      is writeNumber1;

    /** Configuration hot gas shutdown 15-083 */
    @inherit(r)
    @ext(0x0f, 0xd3, 0x00, 0x42)
    model EhpHotGasShutdownConfiguration is readNumber1;

    /** Configuration hot gas shutdown 15-083 */
    @inherit(w)
    @ext(0x0f, 0xd3, 0x00, 0x42)
    model EhpHotGasShutdownConfigurationWrite is writeNumber1;

    /** Configuration condenser flow rate fault 15-085 */
    @inherit(r)
    @ext(0x0f, 0xd5, 0x00, 0x42)
    model EhpConfigurationCondenserFlowRateError is readNumber1;

    /** Configuration condenser flow rate fault 15-085 */
    @inherit(w)
    @ext(0x0f, 0xd5, 0x00, 0x42)
    model EhpConfigurationCondenserFlowRateErrorWrite is writeNumber1;

    /** Passive cooling frost protection temperature 15-090 */
    @inherit(r)
    @ext(0x0f, 0xda, 0x00, 0x42)
    model EhpPassiveCoolingFrostProtectionTemp is readTemp10;

    /** Passive cooling frost protection temperature 15-090 */
    @inherit(w)
    @ext(0x0f, 0xda, 0x00, 0x42)
    model EhpPassiveCoolingFrostProtectionTempWrite is writeTemp10;

    /** Configuration flow sensor 17-007 */
    @inherit(r)
    @ext(0x11, 0x87, 0x00, 0x42)
    model EhpFlowSensorConfiguration is readStatus;

    /** Configuration flow sensor 17-007 */
    @inherit(w)
    @ext(0x11, 0x87, 0x00, 0x42)
    model EhpFlowSensorConfigurationWrite is writeStatus;

    /** Flow rate heating 17-008 */
    @inherit(r)
    @ext(0x11, 0x88, 0x00, 0x42)
    model EhpFlowRateHeating is readFlow10;

    /** Flow rate heating 17-008 */
    @inherit(w)
    @ext(0x11, 0x88, 0x00, 0x42)
    model EhpFlowRateHeatingWrite is writeFlow10;

    /** Flow rate hot water charging 17-009 */
    @inherit(r)
    @ext(0x11, 0x89, 0x00, 0x42)
    model EhpHwFlowRate is readFlow10;

    /** Flow rate hot water charging 17-009 */
    @inherit(w)
    @ext(0x11, 0x89, 0x00, 0x42)
    model EhpHwFlowRateWrite is writeFlow10;

    /** Power correction factor 17-012 */
    @inherit(r)
    @ext(0x11, 0x8c, 0x00, 0x42)
    model EhpOffsetFactorOutput {
      ...limits<SIN>;

      @unit("%")
      value: UIN;
    }

    /** Power correction factor 17-012 */
    @inherit(w)
    @ext(0x11, 0x8c, 0x00, 0x42)
    model EhpOffsetFactorOutputWrite {
      @unit("%")
      value: UIN;
    }

    /** Configuration flow sensor hot water 17-014 */
    @inherit(r)
    @ext(0x11, 0x8e, 0x00, 0x42)
    model EhpHwFlowSensorConfiguration is readStatus;

    /** Configuration flow sensor hot water 17-014 */
    @inherit(w)
    @ext(0x11, 0x8e, 0x00, 0x42)
    model EhpHwFlowSensorConfigurationWrite is writeStatus;

    /** Power correction factor hot water 17-015 */
    @inherit(r)
    @ext(0x11, 0x8f, 0x00, 0x42)
    model EhpHwOffsetFactor {
      ...limits<SIN>;

      @unit("%")
      value: UIN;
    }

    /** Power correction factor hot water 17-015 */
    @inherit(w)
    @ext(0x11, 0x8f, 0x00, 0x42)
    model EhpHwOffsetFactorWrite {
      @unit("%")
      value: UIN;
    }

    /** Flow rate separate hot water charging 17-016 */
    @inherit(r)
    @ext(0x11, 0x90, 0x00, 0x42)
    model EhpHwFlowRateSep is readFlow10;

    /** Flow rate separate hot water charging 17-016 */
    @inherit(w)
    @ext(0x11, 0x90, 0x00, 0x42)
    model EhpHwFlowRateSepWrite is writeFlow10;

    /** Heat generator pump power share for COP 17-017 */
    @inherit(r)
    @ext(0x11, 0x91, 0x00, 0x42)
    model EhpPowerShareForCop {
      ...limits<SIN>;

      @unit("kW")
      @divisor(100)
      value: SIN;
    }

    /** Heat generator pump power share for COP 17-017 */
    @inherit(w)
    @ext(0x11, 0x91, 0x00, 0x42)
    model EhpPowerShareForCopWrite {
      @unit("kW")
      @divisor(100)
      value: SIN;
    }

    /** Heat source pump power share for COP 17-018 */
    @inherit(r)
    @ext(0x11, 0x92, 0x00, 0x42)
    model EhpSourcePumpPowerShareForCop {
      ...limits<SIN>;

      @unit("kW")
      @divisor(100)
      value: SIN;
    }

    /** Heat source pump power share for COP 17-018 */
    @inherit(w)
    @ext(0x11, 0x92, 0x00, 0x42)
    model EhpSourcePumpPowerShareForCopWrite {
      @unit("kW")
      @divisor(100)
      value: SIN;
    }

    /** Heat generator pump 01-022 */
    @inherit(r)
    @ext(0x01, 0x96, 0x00, 0x42)
    model EhpPump {
      ...limits<SIN>;

      /** Output for the heat generator pump */
      @values(Values_OnOff)
      value: status;
    }

    /** Heat source pump 01-077 */
    @inherit(r)
    @ext(0x01, 0xcd, 0x00, 0x42)
    model EhpSourcePump {
      ...limits<SIN>;

      @values(Values_OnOff)
      value: status;
    }
  }
  /** 2nd heat generator (e.g. electric heater) */
  namespace Zh {
    /** default *r */
    @zz(0x15)
    @base(0x06, 0x21)
    model r {}

    /** default *w */
    @write
    @zz(0x10)
    @base(0x06, 0x23)
    model w {}

    /** 2nd heat generator state 02-053 */
    @inherit(r)
    @ext(0x02, 0xb5, 0x00, 0x44)
    model ZhOperatingState {
      ...limits<SIN>;

      @values(Values_ZhOperatingState)
      value: status;
    }

    /** 2nd heat generator requested flow temperature setpoint 01-007 */
    @inherit(r)
    @ext(0x01, 0x87, 0x00, 0x44)
    model ZhFlowTempSetpoint is readTemp10;

    /** 2nd heat generator switching cycles 02-080 */
    @inherit(r)
    @ext(0x02, 0xd0, 0x00, 0x44)
    model ZhSwitchingCycles {
      ...limitsCounter;
      value: HCD;
    }

    /** 2nd heat generator operating hours 02-081 */
    @inherit(r)
    @ext(0x02, 0xd1, 0x00, 0x44)
    model ZhOperatingHours {
      ...limitsCounter;
      ...hours_minutes;
    }

    /** 2nd heat generator heating energy kWh part 23-001 */
    @inherit(r)
    @ext(0x17, 0x81, 0x00, 0x44)
    model ZhHeatingEnergyKwh is readEnergyKwh10;

    /** 2nd heat generator heating energy MWh part 23-010 */
    @inherit(r)
    @ext(0x17, 0x8a, 0x00, 0x44)
    model ZhHeatingEnergyMwh is readEnergyMwh;
  }
  @condition(Globals.GlobalAccessLevel.value, "'expert'")
  namespace Zh.expertlevel {
    /** 2nd heat generator type 09-007 */
    @inherit(r)
    @ext(0x09, 0x87, 0x00, 0x44)
    model ZhType {
      ...limits<SIN>;

      @values(Values_EhpType)
      value: status;
    }

    /** 2nd heat generator manual mode setpoint 09-020 */
    @inherit(r)
    @ext(0x09, 0x94, 0x00, 0x44)
    model ZhManualModeTempSetpoint {
      ...limits<temp10>;

      /** Setpoint for the 2nd heat generator in manual mode. */
      value: temp10;
    }

    /** 2nd heat generator manual mode setpoint 09-020 */
    @inherit(w)
    @ext(0x09, 0x94, 0x00, 0x44)
    model ZhManualModeTempSetpointWrite {
      /** Setpoint for the 2nd heat generator in manual mode. */
      value: temp10;
    }

    /** 2nd heat generator operating mode 09-075 */
    @inherit(r)
    @ext(0x09, 0xcb, 0x00, 0x44)
    model ZhOperatingMode {
      ...limits<SIN>;

      /** In manual heating mode the 2nd heat generator is requested permanently with the manual setpoint 09-020. */
      @values(Values_ZhOperatingMode)
      value: status;
    }

    /** 2nd heat generator operating mode 09-075 */
    @inherit(w)
    @ext(0x09, 0xcb, 0x00, 0x44)
    model ZhOperatingModeWrite {
      /** In manual heating mode the 2nd heat generator is requested permanently with the manual setpoint 09-020. */
      @values(Values_ZhOperatingMode)
      value: status;
    }
  }
  /** Hot water */
  namespace Ww {
    /** default *r */
    @zz(0x15)
    @base(0x06, 0x21)
    model r {}

    /** default *r for block reads (0622) */
    @zz(0x15)
    @base(0x06, 0x22)
    model r22 {}

    /** default *w */
    @write
    @zz(0x10)
    @base(0x06, 0x23)
    model w {}

    /** Hot water time program 05-061 */
    @inherit(r22)
    @ext(0x05, 0xbd, 0x00, 0x4e)
    @chain(
      10,
      #[0x05, 0xbd, 0x01, 0x4e],
      #[0x05, 0xbd, 0x02, 0x4e],
      #[0x05, 0xbd, 0x03, 0x4e],
      #[0x05, 0xbd, 0x04, 0x4e],
      #[0x05, 0xbd, 0x05, 0x4e],
      #[0x05, 0xbd, 0x06, 0x4e],
      #[0x05, 0xbd, 0x07, 0x4e],
      #[0x05, 0xbd, 0x08, 0x4e],
      #[0x05, 0xbd, 0x09, 0x4e]
    )
    model HwcSchedule is schedule;

    /** Hot water time program 05-061, write part 0 (assignment, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xbd, 0x00, 0x4e)
    model HwcScheduleWritePart0 is writePart10;

    /** Hot water time program 05-061, write part 1 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xbd, 0x01, 0x4e)
    model HwcScheduleWritePart1 is writePart10;

    /** Hot water time program 05-061, write part 2 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xbd, 0x02, 0x4e)
    model HwcScheduleWritePart2 is writePart10;

    /** Hot water time program 05-061, write part 3 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xbd, 0x03, 0x4e)
    model HwcScheduleWritePart3 is writePart10;

    /** Hot water time program 05-061, write part 4 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xbd, 0x04, 0x4e)
    model HwcScheduleWritePart4 is writePart10;

    /** Hot water time program 05-061, write part 5 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xbd, 0x05, 0x4e)
    model HwcScheduleWritePart5 is writePart10;

    /** Hot water time program 05-061, write part 6 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xbd, 0x06, 0x4e)
    model HwcScheduleWritePart6 is writePart10;

    /** Hot water time program 05-061, write part 7 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xbd, 0x07, 0x4e)
    model HwcScheduleWritePart7 is writePart10;

    /** Hot water time program 05-061, write part 8 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xbd, 0x08, 0x4e)
    model HwcScheduleWritePart8 is writePart10;

    /** Hot water time program 05-061, write part 9 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xbd, 0x09, 0x4e)
    model HwcScheduleWritePart9 is writePart4;

    /** Circulation time program 05-064 */
    @inherit(r22)
    @ext(0x05, 0xc0, 0x00, 0x4e)
    @chain(
      10,
      #[0x05, 0xc0, 0x01, 0x4e],
      #[0x05, 0xc0, 0x02, 0x4e],
      #[0x05, 0xc0, 0x03, 0x4e],
      #[0x05, 0xc0, 0x04, 0x4e],
      #[0x05, 0xc0, 0x05, 0x4e],
      #[0x05, 0xc0, 0x06, 0x4e],
      #[0x05, 0xc0, 0x07, 0x4e],
      #[0x05, 0xc0, 0x08, 0x4e],
      #[0x05, 0xc0, 0x09, 0x4e]
    )
    model HwcCirculationSchedule is schedule;

    /** Circulation time program 05-064, write part 0 (assignment, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xc0, 0x00, 0x4e)
    model HwcCirculationScheduleWritePart0 is writePart10;

    /** Circulation time program 05-064, write part 1 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xc0, 0x01, 0x4e)
    model HwcCirculationScheduleWritePart1 is writePart10;

    /** Circulation time program 05-064, write part 2 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xc0, 0x02, 0x4e)
    model HwcCirculationScheduleWritePart2 is writePart10;

    /** Circulation time program 05-064, write part 3 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xc0, 0x03, 0x4e)
    model HwcCirculationScheduleWritePart3 is writePart10;

    /** Circulation time program 05-064, write part 4 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xc0, 0x04, 0x4e)
    model HwcCirculationScheduleWritePart4 is writePart10;

    /** Circulation time program 05-064, write part 5 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xc0, 0x05, 0x4e)
    model HwcCirculationScheduleWritePart5 is writePart10;

    /** Circulation time program 05-064, write part 6 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xc0, 0x06, 0x4e)
    model HwcCirculationScheduleWritePart6 is writePart10;

    /** Circulation time program 05-064, write part 7 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xc0, 0x07, 0x4e)
    model HwcCirculationScheduleWritePart7 is writePart10;

    /** Circulation time program 05-064, write part 8 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xc0, 0x08, 0x4e)
    model HwcCirculationScheduleWritePart8 is writePart10;

    /** Circulation time program 05-064, write part 9 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xc0, 0x09, 0x4e)
    model HwcCirculationScheduleWritePart9 is writePart4;

    /** Legionella protection time program 05-062 */
    @inherit(r22)
    @ext(0x05, 0xbe, 0x00, 0x4e)
    @chain(
      10,
      #[0x05, 0xbe, 0x01, 0x4e],
      #[0x05, 0xbe, 0x02, 0x4e],
      #[0x05, 0xbe, 0x03, 0x4e],
      #[0x05, 0xbe, 0x04, 0x4e],
      #[0x05, 0xbe, 0x05, 0x4e],
      #[0x05, 0xbe, 0x06, 0x4e],
      #[0x05, 0xbe, 0x07, 0x4e],
      #[0x05, 0xbe, 0x08, 0x4e],
      #[0x05, 0xbe, 0x09, 0x4e]
    )
    model HwcLegionellaProtectionSchedule is schedule;

    /** Legionella protection time program 05-062, write part 0 (assignment, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xbe, 0x00, 0x4e)
    model HwcLegionellaProtectionScheduleWritePart0 is writePart10;

    /** Legionella protection time program 05-062, write part 1 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xbe, 0x01, 0x4e)
    model HwcLegionellaProtectionScheduleWritePart1 is writePart10;

    /** Legionella protection time program 05-062, write part 2 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xbe, 0x02, 0x4e)
    model HwcLegionellaProtectionScheduleWritePart2 is writePart10;

    /** Legionella protection time program 05-062, write part 3 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xbe, 0x03, 0x4e)
    model HwcLegionellaProtectionScheduleWritePart3 is writePart10;

    /** Legionella protection time program 05-062, write part 4 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xbe, 0x04, 0x4e)
    model HwcLegionellaProtectionScheduleWritePart4 is writePart10;

    /** Legionella protection time program 05-062, write part 5 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xbe, 0x05, 0x4e)
    model HwcLegionellaProtectionScheduleWritePart5 is writePart10;

    /** Legionella protection time program 05-062, write part 6 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xbe, 0x06, 0x4e)
    model HwcLegionellaProtectionScheduleWritePart6 is writePart10;

    /** Legionella protection time program 05-062, write part 7 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xbe, 0x07, 0x4e)
    model HwcLegionellaProtectionScheduleWritePart7 is writePart10;

    /** Legionella protection time program 05-062, write part 8 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xbe, 0x08, 0x4e)
    model HwcLegionellaProtectionScheduleWritePart8 is writePart10;

    /** Legionella protection time program 05-062, write part 9 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x05, 0xbe, 0x09, 0x4e)
    model HwcLegionellaProtectionScheduleWritePart9 is writePart4;

    /** Hot water temperature 00-004 */
    @inherit(r)
    @ext(0x00, 0x84, 0x00, 0x4e)
    model HwcTempActual {
      ...limits<temp10>;

      /** Upper hot water storage temperature */
      value: temp10;
    }

    /** Hot water temperature setpoint 01-004 */
    @inherit(r)
    @ext(0x01, 0x84, 0x00, 0x4e)
    model HwcTempSetpointCalculated {
      ...limits<temp10>;

      /** Calculated setpoint for the hot water temperature */
      value: temp10;
    }

    /** Hot water control state 02-052 */
    @inherit(r)
    @ext(0x02, 0xb4, 0x00, 0x4e)
    model HwcOperatingState {
      ...limits<SIN>;

      /** Hot water control state */
      @values(Values_HwcOperatingState)
      value: status;
    }

    /** Hot water operating mode 05-050 */
    @inherit(r)
    @ext(0x05, 0xb2, 0x00, 0x4e)
    model HwcOperatingMode {
      ...limits<SIN>;

      /** Hot water operating mode */
      @values(Values_HwcOperatingMode)
      value: status;
    }

    /** Hot water operating mode 05-050 */
    @inherit(w)
    @ext(0x05, 0xb2, 0x00, 0x4e)
    model HwcOperatingModeWrite {
      /** Hot water operating mode */
      @values(Values_HwcOperatingMode)
      value: status;
    }

    /** Normal hot water temperature 05-051 */
    @inherit(r)
    @ext(0x05, 0xb3, 0x00, 0x4e)
    model HwcComfortTempSetpoint {
      ...limits<temp10>;

      /** Hot water setpoint */
      value: temp10;
    }

    /** Normal hot water temperature 05-051 */
    @inherit(w)
    @ext(0x05, 0xb3, 0x00, 0x4e)
    model HwcComfortTempSetpointWrite {
      /** Hot water setpoint */
      value: temp10;
    }

    /** Hot water application type 05-076 */
    @inherit(r)
    @ext(0x05, 0xcc, 0x00, 0x4e)
    model HwcApplicationType {
      ...limits<SIN>;

      /** Selects a predefined application type */
      @values(Values_HwcApplicationType)
      value: status;
    }

    /** Hot water application type 05-076 */
    @inherit(w)
    @ext(0x05, 0xcc, 0x00, 0x4e)
    model HwcApplicationTypeWrite {
      /** Selects a predefined application type */
      @values(Values_HwcApplicationType)
      value: status;
    }

    /** Hot water charging request 01-054 */
    @inherit(r)
    @ext(0x01, 0xb6, 0x00, 0x4e)
    model HwcChargingRequest {
      ...limits<SIN>;

      /** Output for the hot water charging request */
      @values(Values_OnOff)
      value: status;
    }

    /** Hot water circulation pump 01-065 */
    @inherit(r)
    @ext(0x01, 0xc1, 0x00, 0x4e)
    model HwcCirculationPump {
      ...limits<SIN>;

      /** Output for a hot water circulation pump */
      @values(Values_OnOff)
      value: status;
    }

    /** Hot water charging pump 01-066 */
    @inherit(r)
    @ext(0x01, 0xc2, 0x00, 0x4e)
    model HwcChargingPump {
      ...limits<SIN>;

      /** Output for a hot water charging pump or diverter valve */
      @values(Values_OnOff)
      value: status;
    }

    /** Hot water party timer 02-011 */
    @inherit(r)
    @ext(0x02, 0x8b, 0x00, 0x4e)
    model HwcPartyTimer is readMinutes;
  }
  @condition(Globals.GlobalAccessLevel.value, "'expert'")
  namespace Ww.expertlevel {
    /** Holiday zone assignment 03-092 */
    @inherit(r)
    @ext(0x03, 0xdc, 0x00, 0x4e)
    model HwcZoneHoliday {
      ...limits<SIN>;

      /** Use the local holiday program or that of an existing heating circuit */
      value: status;
    }

    /** Holiday zone assignment 03-092 */
    @inherit(w)
    @ext(0x03, 0xdc, 0x00, 0x4e)
    model HwcZoneHolidayWrite {
      /** Use the local holiday program or that of an existing heating circuit */
      value: status;
    }

    /** Timer zone assignment 03-093 */
    @inherit(r)
    @ext(0x03, 0xdd, 0x00, 0x4e)
    model HwcZoneTimer {
      ...limits<SIN>;

      /** Use the local timer functions or those of an existing heating circuit */
      value: status;
    }

    /** Timer zone assignment 03-093 */
    @inherit(w)
    @ext(0x03, 0xdd, 0x00, 0x4e)
    model HwcZoneTimerWrite {
      /** Use the local timer functions or those of an existing heating circuit */
      value: status;
    }

    /** Operating mode zone assignment 03-094 */
    @inherit(r)
    @ext(0x03, 0xde, 0x00, 0x4e)
    model HwcZoneOperatingMode {
      ...limits<SIN>;

      /** Use the local operating mode or that of an existing heating circuit */
      value: status;
    }

    /** Operating mode zone assignment 03-094 */
    @inherit(w)
    @ext(0x03, 0xde, 0x00, 0x4e)
    model HwcZoneOperatingModeWrite {
      /** Use the local operating mode or that of an existing heating circuit */
      value: status;
    }

    /** Time program zone assignment 03-095 */
    @inherit(r)
    @ext(0x03, 0xdf, 0x00, 0x4e)
    model HwcZoneProgram {
      ...limits<SIN>;

      /** Use the local time program or that of an existing heating circuit */
      value: status;
    }

    /** Time program zone assignment 03-095 */
    @inherit(w)
    @ext(0x03, 0xdf, 0x00, 0x4e)
    model HwcZoneProgramWrite {
      /** Use the local time program or that of an existing heating circuit */
      value: status;
    }

    /** Hot water switch-on differential 05-000 */
    @inherit(r)
    @ext(0x05, 0x80, 0x00, 0x4e)
    model HwcStartupDifferentialTemp {
      ...limits<temp10K>;

      /** Hot water charging starts when the hot water temperature falls below its setpoint by this value */
      @unit("K")
      @divisor(10)
      value: SIN;
    }

    /** Hot water switch-on differential 05-000 */
    @inherit(w)
    @ext(0x05, 0x80, 0x00, 0x4e)
    model HwcStartupDifferentialTempWrite {
      /** Hot water charging starts when the hot water temperature falls below its setpoint by this value */
      @unit("K")
      @divisor(10)
      value: SIN;
    }

    /** Charging setpoint increase 05-001 */
    @inherit(r)
    @ext(0x05, 0x81, 0x00, 0x4e)
    model HwcLoadingOffset {
      ...limits<temp10K>;

      /** Increase of the charging setpoint */
      @unit("K")
      @divisor(10)
      value: SIN;
    }

    /** Charging setpoint increase 05-001 */
    @inherit(w)
    @ext(0x05, 0x81, 0x00, 0x4e)
    model HwcLoadingOffsetWrite {
      /** Increase of the charging setpoint */
      @unit("K")
      @divisor(10)
      value: SIN;
    }

    /** Hot water charging priority 05-002 */
    @inherit(r)
    @ext(0x05, 0x82, 0x00, 0x4e)
    model HwcChargingPriority {
      ...limits<SIN>;

      /** Charging priority */
      @unit("h")
      @divisor(10)
      value: SIN;
    }

    /** Hot water charging priority 05-002 */
    @inherit(w)
    @ext(0x05, 0x82, 0x00, 0x4e)
    model HwcChargingPriorityWrite {
      /** Charging priority */
      @unit("h")
      @divisor(10)
      value: SIN;
    }

    /** Hot water charging pump overrun time 05-003 */
    @inherit(r)
    @ext(0x05, 0x83, 0x00, 0x4e)
    model HwcOverrunTimeChargingPump {
      ...limits1<mins10_uch>;

      /** After hot water charging, the charging pump keeps running for this time */
      value: mins10_uch;

      @maxLength(1) ign: IGN;
    }

    /** Hot water charging pump overrun time 05-003 */
    @inherit(w)
    @ext(0x05, 0x83, 0x00, 0x4e)
    model HwcOverrunTimeChargingPumpWrite {
      /** After hot water charging, the charging pump keeps running for this time */
      value: mins10_uch;

      @maxLength(1) ign: IGN;
    }

    /** Legionella protection temperature 05-004 */
    @inherit(r)
    @ext(0x05, 0x84, 0x00, 0x4e)
    model HwcTempLegionellaProtection {
      ...limits<temp10>;

      /** Legionella protection or comfort hot water temperature */
      value: temp10;
    }

    /** Legionella protection temperature 05-004 */
    @inherit(w)
    @ext(0x05, 0x84, 0x00, 0x4e)
    model HwcTempLegionellaProtectionWrite {
      /** Legionella protection or comfort hot water temperature */
      value: temp10;
    }

    /** Charging pump overrun mode 05-005 */
    @inherit(r)
    @ext(0x05, 0x85, 0x00, 0x4e)
    model HwcModeChargingPumpOverrun {
      ...limits<SIN>;

      /** Mode of the charging pump control */
      @values(Values_HwcModeChargingPumpOverrun)
      value: status;
    }

    /** Charging pump overrun mode 05-005 */
    @inherit(w)
    @ext(0x05, 0x85, 0x00, 0x4e)
    model HwcModeChargingPumpOverrunWrite {
      /** Mode of the charging pump control */
      @values(Values_HwcModeChargingPumpOverrun)
      value: status;
    }

    /** Circulation pump 05-006 */
    @inherit(r)
    @ext(0x05, 0x86, 0x00, 0x4e)
    model HwcCirculationPumpOperatingMode {
      ...limits<SIN>;

      /** Enables the circulation pump function */
      @values(Values_HwcCirculationPumpOperatingMode)
      value: status;
    }

    /** Circulation pump 05-006 */
    @inherit(w)
    @ext(0x05, 0x86, 0x00, 0x4e)
    model HwcCirculationPumpOperatingModeWrite {
      /** Enables the circulation pump function */
      @values(Values_HwcCirculationPumpOperatingMode)
      value: status;
    }

    /** Pump request hot water charging 05-007 */
    @inherit(r)
    @ext(0x05, 0x87, 0x00, 0x4e)
    model HwcPump {
      ...limits<SIN>;

      /** Enables the heating circuit pump for hot water charging */
      @values(Values_HwcPump)
      value: status;
    }

    /** Pump request hot water charging 05-007 */
    @inherit(w)
    @ext(0x05, 0x87, 0x00, 0x4e)
    model HwcPumpWrite {
      /** Enables the heating circuit pump for hot water charging */
      @values(Values_HwcPump)
      value: status;
    }

    /** Recharging enable temperature 05-010 */
    @inherit(r)
    @ext(0x05, 0x8a, 0x00, 0x4e)
    model HwcTempEnableRechargingTime {
      ...limits<temp10>;

      /** Above this hot water temperature the charging request to the central heat generator is switched off and an internal hot water charging is switched on */
      value: temp10;
    }

    /** Recharging enable temperature 05-010 */
    @inherit(w)
    @ext(0x05, 0x8a, 0x00, 0x4e)
    model HwcTempEnableRechargingTimeWrite {
      /** Above this hot water temperature the charging request to the central heat generator is switched off and an internal hot water charging is switched on */
      value: temp10;
    }

    /** Hot water charging mode 05-011 */
    @inherit(r)
    @ext(0x05, 0x8b, 0x00, 0x4e)
    model HwcModeCharging {
      ...limits<SIN>;

      /** Hot water mode */
      @values(Values_HwcModeCharging)
      value: status;
    }

    /** Hot water charging mode 05-011 */
    @inherit(w)
    @ext(0x05, 0x8b, 0x00, 0x4e)
    model HwcModeChargingWrite {
      /** Hot water mode */
      @values(Values_HwcModeCharging)
      value: status;
    }

    /** Hot water setpoint reduction on fault 05-013 */
    @inherit(r)
    @ext(0x05, 0x8d, 0x00, 0x4e)
    model HwcReductionTempOnError {
      ...limits1<temp2K_uch>;

      /** On a heat generator fault the hot water setpoint is reduced by this value */
      value: temp2K_uch;

      @maxLength(1) ign: IGN;
    }

    /** Hot water setpoint reduction on fault 05-013 */
    @inherit(w)
    @ext(0x05, 0x8d, 0x00, 0x4e)
    model HwcReductionTempOnErrorWrite {
      /** On a heat generator fault the hot water setpoint is reduced by this value */
      value: temp2K_uch;

      @maxLength(1) ign: IGN;
    }

    /** Forced energy number 05-039 */
    @inherit(r)
    @ext(0x05, 0xa7, 0x00, 0x4e)
    model HwcForcedEnergyNumber {
      ...limits<SIN>;

      /** Reaction of the hot water circuit to forced energy */
      @values(Values_ForcedEnergyNumber)
      value: status;
    }

    /** Forced energy number 05-039 */
    @inherit(w)
    @ext(0x05, 0xa7, 0x00, 0x4e)
    model HwcForcedEnergyNumberWrite {
      /** Reaction of the hot water circuit to forced energy */
      @values(Values_ForcedEnergyNumber)
      value: status;
    }

    /** Hot water fault duration 05-040 */
    @inherit(r)
    @ext(0x05, 0xa8, 0x00, 0x4e)
    model HwcErrorDuration {
      ...limits1<hours10_uch>;

      /** A fault is raised when the hot water temperature stays more than 5 K below its setpoint for longer than this time. 0=no fault */
      value: hours10_uch;

      @maxLength(1) ign: IGN;
    }

    /** Hot water fault duration 05-040 */
    @inherit(w)
    @ext(0x05, 0xa8, 0x00, 0x4e)
    model HwcErrorDurationWrite {
      /** A fault is raised when the hot water temperature stays more than 5 K below its setpoint for longer than this time. 0=no fault */
      value: hours10_uch;

      @maxLength(1) ign: IGN;
    }

    /** Maximum hot water setpoint limit 05-057 */
    @inherit(r)
    @ext(0x05, 0xb9, 0x00, 0x4e)
    model HwcTempMaxLimit {
      ...limits<SIN>;

      /** Limits the range of the hot water setpoint (05-051). */
      @unit("°C")
      value: UIN;
    }

    /** Maximum hot water setpoint limit 05-057 */
    @inherit(w)
    @ext(0x05, 0xb9, 0x00, 0x4e)
    model HwcTempMaxLimitWrite {
      /** Limits the range of the hot water setpoint (05-051). */
      @unit("°C")
      value: UIN;
    }

    /** Maximum hot water charging time 05-081 */
    @inherit(r)
    @ext(0x05, 0xd1, 0x00, 0x4e)
    model HwcChargingTimeMax {
      ...limits1<hours2_uch>;

      /** When the maximum charging time is exceeded, charging stops and only starts again when the switch-on differential (05-000) is exceeded. */
      value: hours2_uch;

      @maxLength(1) ign: IGN;
    }

    /** Maximum hot water charging time 05-081 */
    @inherit(w)
    @ext(0x05, 0xd1, 0x00, 0x4e)
    model HwcChargingTimeMaxWrite {
      /** When the maximum charging time is exceeded, charging stops and only starts again when the switch-on differential (05-000) is exceeded. */
      value: hours2_uch;

      @maxLength(1) ign: IGN;
    }

    /** Maximum recharging time after charging stop 05-082 */
    @inherit(r)
    @ext(0x05, 0xd2, 0x00, 0x4e)
    model HwcRechargingTimeMax {
      ...limits1<hours2_uch>;

      /** With hot water mode (05-011) 6 or 7, recharging ends after this time. 0 disables recharging. */
      value: hours2_uch;

      @maxLength(1) ign: IGN;
    }

    /** Maximum recharging time after charging stop 05-082 */
    @inherit(w)
    @ext(0x05, 0xd2, 0x00, 0x4e)
    model HwcRechargingTimeMaxWrite {
      /** With hot water mode (05-011) 6 or 7, recharging ends after this time. 0 disables recharging. */
      value: hours2_uch;

      @maxLength(1) ign: IGN;
    }
  }
  /** Heating circuit */
  namespace Hk {
    /** default *r */
    @zz(0x15)
    @base(0x06, 0x21)
    model r {}

    /** default *r for block reads (0622) */
    @zz(0x15)
    @base(0x06, 0x22)
    model r22 {}

    /** default *w */
    @write
    @zz(0x10)
    @base(0x06, 0x23)
    model w {}

    /** Room temperature 00-001 */
    @inherit(r)
    @ext(0x00, 0x81, 0x00, 0x4a)
    model HcRoomTemp {
      ...limits<temp10>;

      /** Room temperature of a heating circuit */
      value: temp10;
    }

    /** Heating time program 1 03-061 */
    @inherit(r22)
    @ext(0x03, 0xbd, 0x00, 0x4a)
    @chain(
      10,
      #[0x03, 0xbd, 0x01, 0x4a],
      #[0x03, 0xbd, 0x02, 0x4a],
      #[0x03, 0xbd, 0x03, 0x4a],
      #[0x03, 0xbd, 0x04, 0x4a],
      #[0x03, 0xbd, 0x05, 0x4a],
      #[0x03, 0xbd, 0x06, 0x4a],
      #[0x03, 0xbd, 0x07, 0x4a],
      #[0x03, 0xbd, 0x08, 0x4a],
      #[0x03, 0xbd, 0x09, 0x4a]
    )
    model HcSchedule1 is schedule;

    /** Heating time program 1 03-061, write part 0 (assignment, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbd, 0x00, 0x4a)
    model HcSchedule1WritePart0 is writePart10;

    /** Heating time program 1 03-061, write part 1 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbd, 0x01, 0x4a)
    model HcSchedule1WritePart1 is writePart10;

    /** Heating time program 1 03-061, write part 2 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbd, 0x02, 0x4a)
    model HcSchedule1WritePart2 is writePart10;

    /** Heating time program 1 03-061, write part 3 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbd, 0x03, 0x4a)
    model HcSchedule1WritePart3 is writePart10;

    /** Heating time program 1 03-061, write part 4 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbd, 0x04, 0x4a)
    model HcSchedule1WritePart4 is writePart10;

    /** Heating time program 1 03-061, write part 5 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbd, 0x05, 0x4a)
    model HcSchedule1WritePart5 is writePart10;

    /** Heating time program 1 03-061, write part 6 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbd, 0x06, 0x4a)
    model HcSchedule1WritePart6 is writePart10;

    /** Heating time program 1 03-061, write part 7 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbd, 0x07, 0x4a)
    model HcSchedule1WritePart7 is writePart10;

    /** Heating time program 1 03-061, write part 8 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbd, 0x08, 0x4a)
    model HcSchedule1WritePart8 is writePart10;

    /** Heating time program 1 03-061, write part 9 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbd, 0x09, 0x4a)
    model HcSchedule1WritePart9 is writePart4;

    /** Heating time program 2 03-062 */
    @inherit(r22)
    @ext(0x03, 0xbe, 0x00, 0x4a)
    @chain(
      10,
      #[0x03, 0xbe, 0x01, 0x4a],
      #[0x03, 0xbe, 0x02, 0x4a],
      #[0x03, 0xbe, 0x03, 0x4a],
      #[0x03, 0xbe, 0x04, 0x4a],
      #[0x03, 0xbe, 0x05, 0x4a],
      #[0x03, 0xbe, 0x06, 0x4a],
      #[0x03, 0xbe, 0x07, 0x4a],
      #[0x03, 0xbe, 0x08, 0x4a],
      #[0x03, 0xbe, 0x09, 0x4a]
    )
    model HcSchedule2 is schedule;

    /** Heating time program 2 03-062, write part 0 (assignment, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbe, 0x00, 0x4a)
    model HcSchedule2WritePart0 is writePart10;

    /** Heating time program 2 03-062, write part 1 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbe, 0x01, 0x4a)
    model HcSchedule2WritePart1 is writePart10;

    /** Heating time program 2 03-062, write part 2 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbe, 0x02, 0x4a)
    model HcSchedule2WritePart2 is writePart10;

    /** Heating time program 2 03-062, write part 3 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbe, 0x03, 0x4a)
    model HcSchedule2WritePart3 is writePart10;

    /** Heating time program 2 03-062, write part 4 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbe, 0x04, 0x4a)
    model HcSchedule2WritePart4 is writePart10;

    /** Heating time program 2 03-062, write part 5 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbe, 0x05, 0x4a)
    model HcSchedule2WritePart5 is writePart10;

    /** Heating time program 2 03-062, write part 6 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbe, 0x06, 0x4a)
    model HcSchedule2WritePart6 is writePart10;

    /** Heating time program 2 03-062, write part 7 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbe, 0x07, 0x4a)
    model HcSchedule2WritePart7 is writePart10;

    /** Heating time program 2 03-062, write part 8 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbe, 0x08, 0x4a)
    model HcSchedule2WritePart8 is writePart10;

    /** Heating time program 2 03-062, write part 9 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbe, 0x09, 0x4a)
    model HcSchedule2WritePart9 is writePart4;

    /** Heating time program 3 03-063 */
    @inherit(r22)
    @ext(0x03, 0xbf, 0x00, 0x4a)
    @chain(
      10,
      #[0x03, 0xbf, 0x01, 0x4a],
      #[0x03, 0xbf, 0x02, 0x4a],
      #[0x03, 0xbf, 0x03, 0x4a],
      #[0x03, 0xbf, 0x04, 0x4a],
      #[0x03, 0xbf, 0x05, 0x4a],
      #[0x03, 0xbf, 0x06, 0x4a],
      #[0x03, 0xbf, 0x07, 0x4a],
      #[0x03, 0xbf, 0x08, 0x4a],
      #[0x03, 0xbf, 0x09, 0x4a]
    )
    model HcSchedule3 is schedule;

    /** Heating time program 3 03-063, write part 0 (assignment, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbf, 0x00, 0x4a)
    model HcSchedule3WritePart0 is writePart10;

    /** Heating time program 3 03-063, write part 1 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbf, 0x01, 0x4a)
    model HcSchedule3WritePart1 is writePart10;

    /** Heating time program 3 03-063, write part 2 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbf, 0x02, 0x4a)
    model HcSchedule3WritePart2 is writePart10;

    /** Heating time program 3 03-063, write part 3 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbf, 0x03, 0x4a)
    model HcSchedule3WritePart3 is writePart10;

    /** Heating time program 3 03-063, write part 4 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbf, 0x04, 0x4a)
    model HcSchedule3WritePart4 is writePart10;

    /** Heating time program 3 03-063, write part 5 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbf, 0x05, 0x4a)
    model HcSchedule3WritePart5 is writePart10;

    /** Heating time program 3 03-063, write part 6 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbf, 0x06, 0x4a)
    model HcSchedule3WritePart6 is writePart10;

    /** Heating time program 3 03-063, write part 7 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbf, 0x07, 0x4a)
    model HcSchedule3WritePart7 is writePart10;

    /** Heating time program 3 03-063, write part 8 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbf, 0x08, 0x4a)
    model HcSchedule3WritePart8 is writePart10;

    /** Heating time program 3 03-063, write part 9 (day programs, write all parts 0..9 in this order) */
    @inherit(w)
    @ext(0x03, 0xbf, 0x09, 0x4a)
    model HcSchedule3WritePart9 is writePart4;

    /** Room temperature setpoint 01-001 */
    @inherit(r)
    @ext(0x01, 0x81, 0x00, 0x4a)
    model HcRoomTempSetpoint {
      ...limits<temp10>;

      /** Calculated setpoint for the room temperature */
      value: temp10;
    }

    /** Heating circuit flow temperature 00-002 */
    @inherit(r)
    @ext(0x00, 0x82, 0x00, 0x4a)
    model HcFlowTempActual {
      ...limits<temp10>;

      /** Flow temperature of a heating circuit */
      value: temp10;
    }

    /** Heating circuit flow temperature setpoint 01-002 */
    @inherit(r)
    @ext(0x01, 0x82, 0x00, 0x4a)
    model HcFlowTempSetpoint {
      ...limits<temp10>;

      /** Calculated setpoint for the heating circuit flow temperature */
      value: temp10;
    }

    /** Average outside temperature 02-020 */
    @inherit(r)
    @ext(0x02, 0x94, 0x00, 0x4a)
    model HcOutsideTempAverage {
      ...limits<temp10>;

      /** Calculated average outside temperature */
      value: temp10;
    }

    /** Heating circuit control state 02-051 */
    @inherit(r)
    @ext(0x02, 0xb3, 0x00, 0x4a)
    model HcOperatingState {
      ...limits<SIN>;

      /** Heating circuit control state */
      @values(Values_HcOperatingState)
      value: status;
    }

    /** Room protection temperature 03-000 */
    @inherit(r)
    @ext(0x03, 0x80, 0x00, 0x4a)
    model HcRoomProtectionTemp is readTemp10;

    /** Room protection temperature 03-000 */
    @inherit(w)
    @ext(0x03, 0x80, 0x00, 0x4a)
    model HcRoomProtectionTempWrite is writeTemp10;

    /** Design flow temperature 03-013 */
    @inherit(r)
    @ext(0x03, 0x8d, 0x00, 0x4a)
    model HcDesignFlowTemp {
      ...limits1<temp2_uch>;
      value: temp2_uch;
      @maxLength(1) ign: IGN;
    }

    /** Design flow temperature 03-013 */
    @inherit(w)
    @ext(0x03, 0x8d, 0x00, 0x4a)
    model HcDesignFlowTempWrite {
      value: temp2_uch;
      @maxLength(1) ign: IGN;
    }

    /** Heating limit normal mode 03-021 */
    @inherit(r)
    @ext(0x03, 0x95, 0x00, 0x4a)
    model HcComfortHeatingThresholdTemp is readTemp10;

    /** Heating limit normal mode 03-021 */
    @inherit(w)
    @ext(0x03, 0x95, 0x00, 0x4a)
    model HcComfortHeatingThresholdTempWrite is writeTemp10;

    /** Heating operating mode 03-050 */
    @inherit(r)
    @ext(0x03, 0xb2, 0x00, 0x4a)
    model HcOperatingMode {
      ...limits<SIN>;

      @values(Values_HcOperatingMode)
      value: status;
    }

    /** Heating operating mode 03-050 */
    @inherit(w)
    @ext(0x03, 0xb2, 0x00, 0x4a)
    model HcOperatingModeWrite {
      @values(Values_HcOperatingMode)
      value: status;
    }

    /** Normal room temperature heating 03-051 */
    @inherit(r)
    @ext(0x03, 0xb3, 0x00, 0x4a)
    model HcComfortRoomTempSetpoint is readTemp10;

    /** Normal room temperature heating 03-051 */
    @inherit(w)
    @ext(0x03, 0xb3, 0x00, 0x4a)
    model HcComfortRoomTempSetpointWrite is writeTemp10;

    /** Reduced room temperature heating 03-053 */
    @inherit(r)
    @ext(0x03, 0xb5, 0x00, 0x4a)
    model HcReducedRoomTempSetpoint is readTemp10;

    /** Reduced room temperature heating 03-053 */
    @inherit(w)
    @ext(0x03, 0xb5, 0x00, 0x4a)
    model HcReducedRoomTempSetpointWrite is writeTemp10;

    /** Comfort adjustment 03-058 */
    @inherit(r)
    @ext(0x03, 0xba, 0x00, 0x4a)
    model HcComfortAdjustment is readTemp10;

    /** Comfort adjustment 03-058 */
    @inherit(w)
    @ext(0x03, 0xba, 0x00, 0x4a)
    model HcComfortAdjustmentWrite is writeTemp10;

    /** Manual mode setpoint 07-009 */
    @inherit(r)
    @ext(0x07, 0x89, 0x00, 0x4a)
    model HcManualTempSetpoint is readTemp10;

    /** Manual mode setpoint 07-009 */
    @inherit(w)
    @ext(0x07, 0x89, 0x00, 0x4a)
    model HcManualTempSetpointWrite is writeTemp10;

    /** Heating circuit application type 07-076 */
    @inherit(r)
    @ext(0x07, 0xcc, 0x00, 0x4a)
    model HcApplicationType {
      ...limits<SIN>;

      @values(Values_HcApplicationType)
      value: status;
    }

    /** Heating circuit application type 07-076 */
    @inherit(w)
    @ext(0x07, 0xcc, 0x00, 0x4a)
    model HcApplicationTypeWrite {
      @values(Values_HcApplicationType)
      value: status;
    }

    /** Heating circuit pump 01-020 */
    @inherit(r)
    @ext(0x01, 0x94, 0x00, 0x4a)
    model HcPump {
      ...limits<SIN>;

      /** Output for a heating circuit pump */
      @values(Values_OnOff)
      value: status;
    }

    /** Mixer 01-021 */
    @inherit(r)
    @ext(0x01, 0x95, 0x00, 0x4a)
    model HcMixer {
      ...limits1<SCH>;

      /** Output for a heating circuit mixing valve */
      @unit("%")
      value: SCH;
    }

    /** Heating circuit holidays 03-071 */
    @inherit(r22)
    @ext(0x03, 0xc7, 0x00, 0x4a)
    @chain(10, #[0x03, 0xc7, 0x01, 0x4a], #[0x03, 0xc7, 0x02, 0x4a])
    model HcHoliday is holidays;

    /** Heating circuit holidays 03-071 period 1 (write) */
    @inherit(w)
    @ext(0x03, 0xc7, 0x00, 0x4a)
    model HcHoliday1Write is holiday;

    /** Heating circuit holidays 03-071 period 2 (write) */
    @inherit(w)
    @ext(0x03, 0xc7, 0x01, 0x4a)
    model HcHoliday2Write is holiday;

    /** Heating circuit holidays 03-071 period 3 (write) */
    @inherit(w)
    @ext(0x03, 0xc7, 0x02, 0x4a)
    model HcHoliday3Write is holiday;
  }
  @condition(Globals.GlobalAccessLevel.value, "'expert'")
  namespace Hk.expertlevel {
    /** Flow temperature base point heating 03-001 */
    @inherit(r)
    @ext(0x03, 0x81, 0x00, 0x4a)
    model HcTempFlowBasePoint is readTemp10;

    /** Flow temperature base point heating 03-001 */
    @inherit(w)
    @ext(0x03, 0x81, 0x00, 0x4a)
    model HcTempFlowBasePointWrite is writeTemp10;

    /** Heating limit reduced mode 03-002 */
    @inherit(r)
    @ext(0x03, 0x82, 0x00, 0x4a)
    model HcHeatingThresholdTempReduced is readTemp10;

    /** Heating limit reduced mode 03-002 */
    @inherit(w)
    @ext(0x03, 0x82, 0x00, 0x4a)
    model HcHeatingThresholdTempReducedWrite is writeTemp10;

    /** Start optimization lead time 03-006 */
    @inherit(r)
    @ext(0x03, 0x86, 0x00, 0x4a)
    model HcStartOptimizationHoldTime {
      ...limits<SIN>;

      @unit("min")
      @divisor(10)
      value: UIN;
    }

    /** Start optimization lead time 03-006 */
    @inherit(w)
    @ext(0x03, 0x86, 0x00, 0x4a)
    model HcStartOptimizationHoldTimeWrite is writeMinutes10;

    /** Room temperature compensation 03-007 */
    @inherit(r)
    @ext(0x03, 0x87, 0x00, 0x4a)
    model HcTempRoomCompensation {
      ...limits<SIN>;

      @divisor(10)
      value: UIN;
    }

    /** Room temperature compensation 03-007 */
    @inherit(w)
    @ext(0x03, 0x87, 0x00, 0x4a)
    model HcTempRoomCompensationWrite {
      @divisor(10)
      value: UIN;
    }

    /** Design outside temperature heating 03-012 */
    @inherit(r)
    @ext(0x03, 0x8c, 0x00, 0x4a)
    model HcTempOutsideTempDesign {
      ...limits1<temp1_sch>;
      value: temp1_sch;
      @maxLength(1) ign: IGN;
    }

    /** Design outside temperature heating 03-012 */
    @inherit(w)
    @ext(0x03, 0x8c, 0x00, 0x4a)
    model HcTempOutsideTempDesignWrite {
      value: temp1_sch;
      @maxLength(1) ign: IGN;
    }

    /** Time constant for the average outside temperature 03-020 */
    @inherit(r)
    @ext(0x03, 0x94, 0x00, 0x4a)
    model HcTimeConstantOutsideTempAverage {
      ...limits<SIN>;

      @unit("h")
      value: UIN;
    }

    /** Time constant for the average outside temperature 03-020 */
    @inherit(w)
    @ext(0x03, 0x94, 0x00, 0x4a)
    model HcTimeConstantOutsideTempAverageWrite {
      @unit("h")
      value: UIN;
    }

    /** Outside temperature frost limit 03-023 */
    @inherit(r)
    @ext(0x03, 0x97, 0x00, 0x4a)
    model HcTempOutsideTempFrostThresholdTemp is readTemp10;

    /** Outside temperature frost limit 03-023 */
    @inherit(w)
    @ext(0x03, 0x97, 0x00, 0x4a)
    model HcTempOutsideTempFrostThresholdTempWrite is writeTemp10;

    /** Time constant for R 03-024 */
    @inherit(r)
    @ext(0x03, 0x98, 0x00, 0x4a)
    model HcTimeConstant is readNumber;

    /** Time constant for R 03-024 */
    @inherit(w)
    @ext(0x03, 0x98, 0x00, 0x4a)
    model HcTimeConstantWrite {
      value: UIN;
    }

    /** Deviation forced heating 03-025 */
    @inherit(r)
    @ext(0x03, 0x99, 0x00, 0x4a)
    model HcDeviationHeatingOn {
      ...limits1<temp10K_sch>;
      value: temp10K_sch;
      @maxLength(1) ign: IGN;
    }

    /** Deviation forced heating 03-025 */
    @inherit(w)
    @ext(0x03, 0x99, 0x00, 0x4a)
    model HcDeviationHeatingOnWrite {
      value: temp10K_sch;
      @maxLength(1) ign: IGN;
    }

    /** Deviation heating off 03-026 */
    @inherit(r)
    @ext(0x03, 0x9a, 0x00, 0x4a)
    model HcDeviationHeatingOff {
      ...limits1<temp10K_sch>;
      value: temp10K_sch;
      @maxLength(1) ign: IGN;
    }

    /** Deviation heating off 03-026 */
    @inherit(w)
    @ext(0x03, 0x9a, 0x00, 0x4a)
    model HcDeviationHeatingOffWrite {
      value: temp10K_sch;
      @maxLength(1) ign: IGN;
    }

    /** Room controller integral time 03-030 */
    @inherit(r)
    @ext(0x03, 0x9e, 0x00, 0x4a)
    model HcIntegralTimeRoomController {
      ...limits<SIN>;

      @divisor(10)
      value: UIN;
    }

    /** Room controller integral time 03-030 */
    @inherit(w)
    @ext(0x03, 0x9e, 0x00, 0x4a)
    model HcIntegralTimeRoomControllerWrite {
      @divisor(10)
      value: UIN;
    }

    /** Remote control present 03-091 */
    @inherit(r)
    @ext(0x03, 0xdb, 0x00, 0x4a)
    model HcRemoteControl is readStatus;

    /** Remote control present 03-091 */
    @inherit(w)
    @ext(0x03, 0xdb, 0x00, 0x4a)
    model HcRemoteControlWrite is writeStatus;

    /** Holiday zone assignment 03-092 */
    @inherit(r)
    @ext(0x03, 0xdc, 0x00, 0x4a)
    model HcZoneHoliday {
      ...limits<SIN>;

      /** Use the local holiday program or that of an existing heating circuit */
      value: status;
    }

    /** Holiday zone assignment 03-092 */
    @inherit(w)
    @ext(0x03, 0xdc, 0x00, 0x4a)
    model HcZoneHolidayWrite {
      /** Use the local holiday program or that of an existing heating circuit */
      value: status;
    }

    /** Timer zone assignment 03-093 */
    @inherit(r)
    @ext(0x03, 0xdd, 0x00, 0x4a)
    model HcZoneTimer {
      ...limits<SIN>;

      /** Use the local timer functions or those of an existing heating circuit */
      value: status;
    }

    /** Timer zone assignment 03-093 */
    @inherit(w)
    @ext(0x03, 0xdd, 0x00, 0x4a)
    model HcZoneTimerWrite {
      /** Use the local timer functions or those of an existing heating circuit */
      value: status;
    }

    /** Operating mode zone assignment 03-094 */
    @inherit(r)
    @ext(0x03, 0xde, 0x00, 0x4a)
    model HcZoneOperatingMode {
      ...limits<SIN>;

      /** Use the local operating mode or that of an existing heating circuit */
      value: status;
    }

    /** Operating mode zone assignment 03-094 */
    @inherit(w)
    @ext(0x03, 0xde, 0x00, 0x4a)
    model HcZoneOperatingModeWrite {
      /** Use the local operating mode or that of an existing heating circuit */
      value: status;
    }

    /** Time program zone assignment 03-095 */
    @inherit(r)
    @ext(0x03, 0xdf, 0x00, 0x4a)
    model HcZoneProgram {
      ...limits<SIN>;

      /** Use the local time program or that of an existing heating circuit */
      value: status;
    }

    /** Time program zone assignment 03-095 */
    @inherit(w)
    @ext(0x03, 0xdf, 0x00, 0x4a)
    model HcZoneProgramWrite {
      /** Use the local time program or that of an existing heating circuit */
      value: status;
    }

    /** Temperature zone assignment 03-096 */
    @inherit(r)
    @ext(0x03, 0xe0, 0x00, 0x4a)
    model HcZoneTemp is readStatus;

    /** Temperature zone assignment 03-096 */
    @inherit(w)
    @ext(0x03, 0xe0, 0x00, 0x4a)
    model HcZoneTempWrite is writeStatus;

    /** Minimum system temperature 03-110 */
    @inherit(r)
    @ext(0x03, 0xee, 0x00, 0x4a)
    model HcTempSystemFlowMin is readTemp10;

    /** Minimum system temperature 03-110 */
    @inherit(w)
    @ext(0x03, 0xee, 0x00, 0x4a)
    model HcTempSystemFlowMinWrite is writeTemp10;

    /** System temperature switch-off differential 03-111 */
    @inherit(r)
    @ext(0x03, 0xef, 0x00, 0x4a)
    model HcShutdownDifferentialTemp is readTemp10;

    /** System temperature switch-off differential 03-111 */
    @inherit(w)
    @ext(0x03, 0xef, 0x00, 0x4a)
    model HcShutdownDifferentialTempWrite is writeTemp10;

    /** Mixer control proportional band 07-000 */
    @inherit(r)
    @ext(0x07, 0x80, 0x00, 0x4a)
    model HcProportionalBandMixer is readTemp10;

    /** Mixer control proportional band 07-000 */
    @inherit(w)
    @ext(0x07, 0x80, 0x00, 0x4a)
    model HcProportionalBandMixerWrite is writeTemp10;

    /** Heat generator flow setpoint increase 07-001 */
    @inherit(r)
    @ext(0x07, 0x81, 0x00, 0x4a)
    model HcEhpFlowSetpointOffset is readTemp10;

    /** Heat generator flow setpoint increase 07-001 */
    @inherit(w)
    @ext(0x07, 0x81, 0x00, 0x4a)
    model HcEhpFlowSetpointOffsetWrite is writeTemp10;

    /** Minimum flow temperature 07-002 */
    @inherit(r)
    @ext(0x07, 0x82, 0x00, 0x4a)
    model HcTempFlowMin is readTemp10;

    /** Minimum flow temperature 07-002 */
    @inherit(w)
    @ext(0x07, 0x82, 0x00, 0x4a)
    model HcTempFlowMinWrite is writeTemp10;

    /** Heating circuit pump overrun 07-003 */
    @inherit(r)
    @ext(0x07, 0x83, 0x00, 0x4a)
    model HcOverrunTimePump {
      ...limits<temp10>;

      @unit("min")
      @divisor(10)
      value: UIN;
    }

    /** Heating circuit pump overrun 07-003 */
    @inherit(w)
    @ext(0x07, 0x83, 0x00, 0x4a)
    model HcOverrunTimePumpWrite is writeMinutes10;

    /** Heating circuit type 07-005 */
    @inherit(r)
    @ext(0x07, 0x85, 0x00, 0x4a)
    model HcType {
      ...limits<SIN>;

      @values(Values_HcType)
      value: status;
    }

    /** Heating circuit type 07-005 */
    @inherit(w)
    @ext(0x07, 0x85, 0x00, 0x4a)
    model HcTypeWrite {
      @values(Values_HcType)
      value: status;
    }

    /** Maximum flow temperature 07-008 */
    @inherit(r)
    @ext(0x07, 0x88, 0x00, 0x4a)
    model HcTempFlowMax is readTemp10;

    /** Maximum flow temperature 07-008 */
    @inherit(w)
    @ext(0x07, 0x88, 0x00, 0x4a)
    model HcTempFlowMaxWrite is writeTemp10;

    /** Heating circuit increase low tariff 07-031 */
    @inherit(r)
    @ext(0x07, 0x9f, 0x00, 0x4a)
    model HcOffsetLowTariff {
      ...limits1<temp2K_uch>;
      value: temp2K_uch;
      @maxLength(1) ign: IGN;
    }

    /** Heating circuit increase low tariff 07-031 */
    @inherit(w)
    @ext(0x07, 0x9f, 0x00, 0x4a)
    model HcOffsetLowTariffWrite {
      value: temp2K_uch;
      @maxLength(1) ign: IGN;
    }

    /** Forced energy number 07-034 */
    @inherit(r)
    @ext(0x07, 0xa2, 0x00, 0x4a)
    model HcForcedEnergyNumber {
      ...limits<SIN>;

      @values(Values_ForcedEnergyNumber)
      value: status;
    }

    /** Forced energy number 07-034 */
    @inherit(w)
    @ext(0x07, 0xa2, 0x00, 0x4a)
    model HcForcedEnergyNumberWrite {
      @values(Values_ForcedEnergyNumber)
      value: status;
    }

    /** Mixer neutral zone 07-041 */
    @inherit(r)
    @ext(0x07, 0xa9, 0x00, 0x4a)
    model HcMixerNeutralZone {
      ...limits1<temp10K_uch>;
      value: temp10K_uch;
      @maxLength(1) ign: IGN;
    }

    /** Mixer neutral zone 07-041 */
    @inherit(w)
    @ext(0x07, 0xa9, 0x00, 0x4a)
    model HcMixerNeutralZoneWrite {
      value: temp10K_uch;
      @maxLength(1) ign: IGN;
    }
  }
  /** Heat manager */
  namespace Wm {
    /** default *r */
    @zz(0x15)
    @base(0x06, 0x21)
    model r {}

    /** default *w */
    @write
    @zz(0x10)
    @base(0x06, 0x23)
    model w {}

    /** Buffer temperature top 00-015 */
    @inherit(r)
    @ext(0x00, 0x8f, 0x00, 0x50)
    model HmBufferTempTop {
      ...limits<temp10>;

      /** Upper heating buffer temperature (switch-on temperature) */
      value: temp10;
    }

    /** System setpoint hot water 01-097 */
    @inherit(r)
    @ext(0x01, 0xe1, 0x00, 0x50)
    model HmHwSystemFlowTempSetpoint {
      ...limits1<temp1_sch>;

      /** Calculated setpoint for the system flow temperature in hot water charging */
      value: temp1_sch;

      @maxLength(1) ign: IGN;
    }

    /** System temperature 00-107 */
    @inherit(r)
    @ext(0x00, 0xeb, 0x00, 0x50)
    model HmSystemFlowTemp {
      ...limits<temp10>;

      /** System flow temperature for heating (manifold) */
      value: temp10;
    }

    /** System temperature setpoint 01-107 */
    @inherit(r)
    @ext(0x01, 0xeb, 0x00, 0x50)
    model HmSystemFlowTempSetpoint {
      ...limits<temp10>;

      /** Calculated setpoint for the system flow temperature in heating */
      value: temp10;
    }

    /** Heating power heating 02-040 */
    @inherit(r)
    @ext(0x02, 0xa8, 0x00, 0x50)
    model HmHeatingOutput {
      ...limits<num10>;

      /** Calculated total heating power */
      @unit("kW")
      @divisor(10)
      value: SIN;
    }

    /** Heating power hot water 02-041 */
    @inherit(r)
    @ext(0x02, 0xa9, 0x00, 0x50)
    model HmHwOutput {
      ...limits<num10>;

      /** Calculated total hot water charging power */
      @unit("kW")
      @divisor(10)
      value: SIN;
    }

    /** Heat manager state 02-054 */
    @inherit(r)
    @ext(0x02, 0xb6, 0x00, 0x50)
    model HmOperatingState {
      ...limits<SIN>;

      /** Heat manager state */
      @values(Values_HmOperatingState)
      value: status;
    }

    /** Heat manager operating mode 06-015 */
    @inherit(r)
    @ext(0x06, 0x8f, 0x00, 0x50)
    model HmOperatingMode {
      ...limits<SIN>;

      @values(Values_HmOperatingMode)
      value: status;
    }

    /** Heat manager operating mode 06-015 */
    @inherit(w)
    @ext(0x06, 0x8f, 0x00, 0x50)
    model HmOperatingModeWrite {
      @values(Values_HmOperatingMode)
      value: status;
    }

    /** Manual mode setpoint 06-016 */
    @inherit(r)
    @ext(0x06, 0x90, 0x00, 0x50)
    model HmManualModeTempSetpoint {
      ...limits1<temp1_sch>;

      /** Setpoint for the heat generator flow temperature in manual mode. */
      value: temp1_sch;

      @maxLength(1) ign: IGN;
    }

    /** Manual mode setpoint 06-016 */
    @inherit(w)
    @ext(0x06, 0x90, 0x00, 0x50)
    model HmManualModeTempSetpointWrite {
      /** Setpoint for the heat generator flow temperature in manual mode. */
      value: temp1_sch;

      @maxLength(1) ign: IGN;
    }

    /** Heat manager application type 06-076 */
    @inherit(r)
    @ext(0x06, 0xcc, 0x00, 0x50)
    model HmApplicationType {
      ...limits<SIN>;

      /** Loads a predefined parameter set for the heat pump function */
      @values(Values_HmApplicationType)
      value: status;
    }

    /** Heat manager application type 06-076 */
    @inherit(w)
    @ext(0x06, 0xcc, 0x00, 0x50)
    model HmApplicationTypeWrite {
      /** Loads a predefined parameter set for the heat pump function */
      @values(Values_HmApplicationType)
      value: status;
    }
  }
  @condition(Globals.GlobalAccessLevel.value, "'expert'")
  namespace Wm.expertlevel {
    /** Maximum system hot water charging power 06-000 */
    @inherit(r)
    @ext(0x06, 0x80, 0x00, 0x50)
    model HmHwMaxOutput is readPower10;

    /** Maximum system hot water charging power 06-000 */
    @inherit(w)
    @ext(0x06, 0x80, 0x00, 0x50)
    model HmHwMaxOutputWrite is writePower10;

    /** Maximum system heating power 06-001 */
    @inherit(r)
    @ext(0x06, 0x81, 0x00, 0x50)
    model HmMaxOutput is readPower10;

    /** Maximum system heating power 06-001 */
    @inherit(w)
    @ext(0x06, 0x81, 0x00, 0x50)
    model HmMaxOutputWrite is writePower10;

    /** Maximum system cooling power 06-002 */
    @inherit(r)
    @ext(0x06, 0x82, 0x00, 0x50)
    model HmMaxCooling is readPower10;

    /** Maximum system cooling power 06-002 */
    @inherit(w)
    @ext(0x06, 0x82, 0x00, 0x50)
    model HmMaxCoolingWrite is writePower10;

    /** Buffer function 06-003 */
    @inherit(r)
    @ext(0x06, 0x83, 0x00, 0x50)
    model HmBuffer {
      ...limits<SIN>;

      @values(Values_HmBuffer)
      value: status;
    }

    /** Buffer function 06-003 */
    @inherit(w)
    @ext(0x06, 0x83, 0x00, 0x50)
    model HmBufferWrite {
      @values(Values_HmBuffer)
      value: status;
    }

    /** Heat generator setpoint increase 06-004 */
    @inherit(r)
    @ext(0x06, 0x84, 0x00, 0x50)
    model HmEhpOffsetSetpoint is readTemp10;

    /** Heat generator setpoint increase 06-004 */
    @inherit(w)
    @ext(0x06, 0x84, 0x00, 0x50)
    model HmEhpOffsetSetpointWrite is writeTemp10;

    /** Setpoint offset switch-on sensor buffer middle 06-005 */
    @inherit(r)
    @ext(0x06, 0x85, 0x00, 0x50)
    model HmSetpointSensorBufferMiddle is readTemp10;

    /** Setpoint offset switch-on sensor buffer middle 06-005 */
    @inherit(w)
    @ext(0x06, 0x85, 0x00, 0x50)
    model HmSetpointSensorBufferMiddleWrite is writeTemp10;

    /** Buffer minimum temperature 06-006 */
    @inherit(r)
    @ext(0x06, 0x86, 0x00, 0x50)
    model HmTempBufferMin is readTemp10;

    /** Buffer minimum temperature 06-006 */
    @inherit(w)
    @ext(0x06, 0x86, 0x00, 0x50)
    model HmTempBufferMinWrite is writeTemp10;

    /** Heat manager proportional band 06-010 */
    @inherit(r)
    @ext(0x06, 0x8a, 0x00, 0x50)
    model HmProportionalBand {
      ...limits<num10>;

      @unit("K")
      @divisor(10)
      value: SIN;
    }

    /** Heat manager proportional band 06-010 */
    @inherit(w)
    @ext(0x06, 0x8a, 0x00, 0x50)
    model HmProportionalBandWrite is writeTemp10K;

    /** Heat manager integral time 06-011 */
    @inherit(r)
    @ext(0x06, 0x8b, 0x00, 0x50)
    model HmIntegralTime {
      ...limits<num10>;

      @unit("min")
      @divisor(10)
      value: SIN;
    }

    /** Heat manager integral time 06-011 */
    @inherit(w)
    @ext(0x06, 0x8b, 0x00, 0x50)
    model HmIntegralTimeWrite {
      @unit("min")
      @divisor(10)
      value: SIN;
    }

    /** Heat manager derivative time 06-012 */
    @inherit(r)
    @ext(0x06, 0x8c, 0x00, 0x50)
    model HmHoldTime {
      ...limits<num10>;

      @unit("min")
      @divisor(10)
      value: SIN;
    }

    /** Heat manager derivative time 06-012 */
    @inherit(w)
    @ext(0x06, 0x8c, 0x00, 0x50)
    model HmHoldTimeWrite {
      @unit("min")
      @divisor(10)
      value: SIN;
    }

    /** System flow setpoint reduction on fault 06-013 */
    @inherit(r)
    @ext(0x06, 0x8d, 0x00, 0x50)
    model HmReductionSystemFlowSetpointError {
      ...limits<num10>;

      @unit("K")
      @divisor(10)
      value: SIN;
    }

    /** System flow setpoint reduction on fault 06-013 */
    @inherit(w)
    @ext(0x06, 0x8d, 0x00, 0x50)
    model HmReductionSystemFlowSetpointErrorWrite is writeTemp10K;

    /** Maximum setpoint slope heating 06-017 */
    @inherit(r)
    @ext(0x06, 0x91, 0x00, 0x50)
    model HmMaxSetpointHeating {
      ...limits1<gradient10_uch>;
      value: gradient10_uch;
      @maxLength(1) ign: IGN;
    }

    /** Maximum setpoint slope heating 06-017 */
    @inherit(w)
    @ext(0x06, 0x91, 0x00, 0x50)
    model HmMaxSetpointHeatingWrite {
      value: gradient10_uch;
      @maxLength(1) ign: IGN;
    }

    /** Maximum setpoint slope hot water 06-018 */
    @inherit(r)
    @ext(0x06, 0x92, 0x00, 0x50)
    model HmHwMaxSetpoint {
      ...limits1<gradient10_uch>;
      value: gradient10_uch;
      @maxLength(1) ign: IGN;
    }

    /** Maximum setpoint slope hot water 06-018 */
    @inherit(w)
    @ext(0x06, 0x92, 0x00, 0x50)
    model HmHwMaxSetpointWrite {
      value: gradient10_uch;
      @maxLength(1) ign: IGN;
    }

    /** Sequence change time 06-020 */
    @inherit(r)
    @ext(0x06, 0x94, 0x00, 0x50)
    model HmSequenceChangeTime {
      ...limits<SIN>;

      @values(Values_HmSequenceChangeTime)
      value: status;
    }

    /** Sequence change time 06-020 */
    @inherit(w)
    @ext(0x06, 0x94, 0x00, 0x50)
    model HmSequenceChangeTimeWrite {
      @values(Values_HmSequenceChangeTime)
      value: status;
    }

    /** Buffer setpoint for forced energy 06-025 */
    @inherit(r)
    @ext(0x06, 0x99, 0x00, 0x50)
    model HmTempBufferSetpointEnergyConstraint is readTemp10;

    /** Buffer setpoint for forced energy 06-025 */
    @inherit(w)
    @ext(0x06, 0x99, 0x00, 0x50)
    model HmTempBufferSetpointEnergyConstraintWrite is writeTemp10;

    /** Buffer maximum temperature 06-026 */
    @inherit(r)
    @ext(0x06, 0x9a, 0x00, 0x50)
    model HmTempBufferMax is readTemp10;

    /** Buffer maximum temperature 06-026 */
    @inherit(w)
    @ext(0x06, 0x9a, 0x00, 0x50)
    model HmTempBufferMaxWrite is writeTemp10;

    /** Buffer setpoint for special enable 06-027 */
    @inherit(r)
    @ext(0x06, 0x9b, 0x00, 0x50)
    model HmTempBufferSetpointSpecial is readTemp10;

    /** Buffer setpoint for special enable 06-027 */
    @inherit(w)
    @ext(0x06, 0x9b, 0x00, 0x50)
    model HmTempBufferSetpointSpecialWrite is writeTemp10;

    /** Special enable overrun time 06-028 */
    @inherit(r)
    @ext(0x06, 0x9c, 0x00, 0x50)
    model HmOverrunTimeSpecial {
      ...limits<SIN>;

      @unit("h")
      value: SIN;
    }

    /** Special enable overrun time 06-028 */
    @inherit(w)
    @ext(0x06, 0x9c, 0x00, 0x50)
    model HmOverrunTimeSpecialWrite {
      @unit("h")
      value: SIN;
    }

    /** Hot water maximum temperature solar charging 08-059 */
    @inherit(r)
    @ext(0x08, 0xbb, 0x00, 0x50)
    model HmHwTempMaxSolar is readTemp10;

    /** Hot water maximum temperature solar charging 08-059 */
    @inherit(w)
    @ext(0x08, 0xbb, 0x00, 0x50)
    model HmHwTempMaxSolarWrite is writeTemp10;

    /** Setpoint reduction with active solar 08-072 */
    @inherit(r)
    @ext(0x08, 0xc8, 0x00, 0x50)
    model HmSetpointSolarOffset {
      ...limits<SIN>;

      @unit("K")
      value: SIN;
    }

    /** Setpoint reduction with active solar 08-072 */
    @inherit(w)
    @ext(0x08, 0xc8, 0x00, 0x50)
    model HmSetpointSolarOffsetWrite {
      @unit("K")
      value: SIN;
    }

    /** Solar power for setpoint reduction 08-073 */
    @inherit(r)
    @ext(0x08, 0xc9, 0x00, 0x50)
    model HmOutputSetpointOffset is readPower10;

    /** Solar power for setpoint reduction 08-073 */
    @inherit(w)
    @ext(0x08, 0xc9, 0x00, 0x50)
    model HmOutputSetpointOffsetWrite is writePower10;

    /** Hot water minimum temperature with active solar 08-079 */
    @inherit(r)
    @ext(0x08, 0xcf, 0x00, 0x50)
    model HmHwTempMinSolar is readTemp10;

    /** Hot water minimum temperature with active solar 08-079 */
    @inherit(w)
    @ext(0x08, 0xcf, 0x00, 0x50)
    model HmHwTempMinSolarWrite is writeTemp10;

    /** Buffer diverter valve 22-065 */
    @inherit(r)
    @ext(0x16, 0xc1, 0x00, 0x50)
    model HmDiverterValveBuffer {
      ...limits<SIN>;

      /** Output for the buffer diverter valve */
      @values(Values_OnOff)
      value: status;
    }
  }
  /** Global functions */
  namespace Gf {
    /** default *r */
    @zz(0x15)
    @base(0x06, 0x21)
    model r {}

    /** Date 02-070 */
    @inherit(r)
    @ext(0x02, 0xc6, 0x00, 0x40)
    model GlobalDate {
      ...limits<SIN>;

      /** Date */
      value: temdate;
    }

    /** Time 02-072 */
    @inherit(r)
    @ext(0x02, 0xc8, 0x00, 0x40)
    model GlobalTime {
      ...limits<MIN>;

      /** Time */
      value: MIN;
    }

    /** Weekday 02-073 */
    @inherit(r)
    @ext(0x02, 0xc9, 0x00, 0x40)
    model GlobalWeekday {
      ...limits1<BDY>;

      /** Weekday */
      value: BDY;
    }

    /** Save sensor configuration 04-000 */
    @inherit(r)
    @ext(0x04, 0x80, 0x00, 0x40)
    model GlobalSensorSave is readStatus;

    /** Commands 04-045 */
    @inherit(r)
    @ext(0x04, 0xad, 0x00, 0x40)
    model GlobalCommands {
      ...limits<SIN>;

      @values(Values_GlobalCommands)
      value: status;
    }

    /** Screed drying program mode 04-060 */
    @inherit(r)
    @ext(0x04, 0xbc, 0x00, 0x40)
    model GlobalModeDrying is readStatus;

    /** Global function application type 04-076 */
    @inherit(r)
    @ext(0x04, 0xcc, 0x00, 0x40)
    model GlobalApplicationType is readStatus;

    /** Hydraulic application 04-077 */
    @inherit(r)
    @ext(0x04, 0xcd, 0x00, 0x40)
    model GlobalHydraulicApplication is readStatus;

    /** Software version 04-092 */
    @inherit(r)
    @ext(0x04, 0xdc, 0x00, 0x40)
    model GlobalVersionSoftware {
      ...limits<SIN>;

      @divisor(100)
      value: UIN;
    }

    /** Hardware version 04-093 */
    @inherit(r)
    @ext(0x04, 0xdd, 0x00, 0x40)
    model GlobalVersionHardware {
      ...limits<SIN>;

      @divisor(100)
      value: UIN;
    }

    /** Software ID 04-094 */
    @inherit(r)
    @ext(0x04, 0xde, 0x00, 0x40)
    model GlobalIdNumberSoftware is readNumber;

    /** Collective fault 01-099 */
    @inherit(r)
    @ext(0x01, 0xe3, 0x00, 0x40)
    model GlobalCollectiveError {
      ...limits<SIN>;

      /** Collective fault output */
      @values(Values_OnOff)
      value: status;
    }
  }
  @condition(Globals.GlobalAccessLevel.value, "'expert'")
  namespace Gf.expertlevel {
    /** Setpoint input function assignment 04-002 */
    @inherit(r)
    @ext(0x04, 0x82, 0x00, 0x40)
    model GlobalAssignmentSetpointInlet is readNumber;

    /** eBUS unit number 04-020 */
    @inherit(r)
    @ext(0x04, 0x94, 0x00, 0x40)
    model GlobalUnitNumber is readStatus;

    /** Multi-function output MFA 1 04-030 */
    @inherit(r)
    @ext(0x04, 0x9e, 0x00, 0x40)
    model GlobalMultiFunctionOutput1 is readStatus;

    /** Multi-function output MFA 2 04-031 */
    @inherit(r)
    @ext(0x04, 0x9f, 0x00, 0x40)
    model GlobalMultiFunctionOutput2 is readStatus;

    /** Setpoint output function assignment 04-037 */
    @inherit(r)
    @ext(0x04, 0xa5, 0x00, 0x40)
    model GlobalAssignmentSetpointOutlet is readStatus;

    /** Minimum DC output 1 04-038 */
    @inherit(r)
    @ext(0x04, 0xa6, 0x00, 0x40)
    model GlobalMinDcOutput1 is readVoltage10;

    /** Maximum DC output 1 04-039 */
    @inherit(r)
    @ext(0x04, 0xa7, 0x00, 0x40)
    model GlobalMaxDcOutput1 is readVoltage10;

    /** Service password 04-040 */
    @inherit(r)
    @ext(0x04, 0xa8, 0x00, 0x40)
    model GlobalServicePassword is readNumber;

    /** Flow setpoint rise heat-up phase 04-061 */
    @inherit(r)
    @ext(0x04, 0xbd, 0x00, 0x40)
    model GlobalFlowSetpointSlopeHeatUpPhase {
      ...limits<num10>;

      @unit("K/d")
      @divisor(10)
      value: SIN;
    }

    /** Flow setpoint drop cool-down phase 04-062 */
    @inherit(r)
    @ext(0x04, 0xbe, 0x00, 0x40)
    model GlobalFlowSetpointDropCooling {
      ...limits<num10>;

      @unit("K/d")
      @divisor(10)
      value: SIN;
    }

    /** Flow setpoint hold phase 04-063 */
    @inherit(r)
    @ext(0x04, 0xbf, 0x00, 0x40)
    model GlobalFlowSetpointHoldPhase is readTemp10;

    /** Duration hold phase 04-064 */
    @inherit(r)
    @ext(0x04, 0xc0, 0x00, 0x40)
    model GlobalDurationHoldPhase {
      ...limits1<days10_uch>;
      value: days10_uch;
      @maxLength(1) ign: IGN;
    }

    /** Setpoint output function assignment 2 04-107 */
    @inherit(r)
    @ext(0x04, 0xeb, 0x00, 0x40)
    model GlobalAssignmentSetpointOut2 is readStatus;

    /** Minimum DC output 2 04-108 */
    @inherit(r)
    @ext(0x04, 0xec, 0x00, 0x40)
    model GlobalMinDcOutput2 is readVoltage10;

    /** Maximum DC output 2 04-109 */
    @inherit(r)
    @ext(0x04, 0xed, 0x00, 0x40)
    model GlobalMaxDcOutput2 is readVoltage10;

    /** Pulse input unit 17-000 */
    @inherit(r)
    @ext(0x11, 0x80, 0x00, 0x40)
    model GlobalUnitPulseRate is readStatus;

    /** Pulse rate 17-001 */
    @inherit(r)
    @ext(0x11, 0x81, 0x00, 0x40)
    model GlobalPulseRate is readNumber;

    /** District line pump 01-063 */
    @inherit(r)
    @ext(0x01, 0xbf, 0x00, 0x40)
    model GlobalRemoteLinePump {
      ...limits<SIN>;

      /** Output for the district line pump */
      @values(Values_OnOff)
      value: status;
    }
  }
}
