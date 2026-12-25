import "@ebusd/ebus-typespec";
import "./_templates.tsp";
using Ebus;
using Ebus.Num;
using Ebus.Dtm;
using Ebus.Str;
namespace Encon;

// @zz(0x09)
namespace Valve {
  // ## BRINK zone valve (demand ventilation with two zones)
  // #
  // # Sniffed from a Brink Air Control and confirmed on a real valve with the Air Control disconnected:
  // # https://github.com/pvyleta/ebusd-brink-hru/issues/3
  // # Only messages that were tried on that valve are listed here. The remaining parameters from the
  // # Brink Service Tool are in https://github.com/pvyleta/ebusd-brink-hru
  // #
  // # Do NOT add a read of 40a1 without data: the valve takes it as "both zones" and moves there.
  // # Without any message for HeartbeatTimeout the valve returns to SafePosition, reads keep it alive as well.

  /** default *r */
  model r {}

  /** default *w */
  @write
  model w {}

  /** Zone valve */
  @write
  @id(MF, 0xa1)
  model ZoneValve {
    /** Zone1 = living zone; Zone2 = sleeping (quiet) zone; repeat every 1-2 min or the valve returns to SafePosition after HeartbeatTimeout */
    @values(Values_ZoneValve)
    value: UCH;
  }
  // # Current state ##

  /** default *r */
  @base(MF, 0x22)
  model r_1 {}

  /** Valve status */
  @inherit(r_1)
  @ext(0x82)
  model ValveStatus {
    @values(Values_ValveStatus)
    value: UCH;
  }

  /** Valve position */
  @inherit(r_1)
  @ext(0x81)
  model ValvePosition {
    /** 0 = both zones, 1 = zone 1, 3 = zone 2 on the tested valve */
    value: UCH;
  }

  /** Position step count */
  @inherit(r_1)
  @ext(0x8a)
  model PositionStepCount {
    value: UIR;
  }

  /** End position step count */
  @inherit(r_1)
  @ext(0x89)
  model EndPositionStepCount {
    value: UIR;
  }

  /** Run direction */
  @inherit(r_1)
  @ext(0x8b)
  model RunDirection {
    @values(Values_RunDirection)
    value: UCH;
  }

  /** Zone configuration valid */
  @inherit(r_1)
  @ext(0x8c)
  model ZoneConfigurationValid {
    value: UCH;
  }
  // # Configuration parameters ## (values in brackets next to field are definitions of those fields values from Brink Service Tool.)

  /** default *r */
  @base(MF, 0x50)
  model r_2 {}

  /** default *w */
  @write
  @base(MF, 0x80)
  model w_1 {}

  /** Heartbeat timeout */
  @inherit(r_2, w_1)
  @ext(0xd2)
  model HeartbeatTimeout {
    @minValue(0)
    @maxValue(60)
    @step(1)
    @unit("min")
    value: UIR;

    /** [min:0] */
    @unit("min")
    min?: UIR;

    /** [max:60] */
    @unit("min")
    max?: UIR;

    /** [step:1] */
    @unit("min")
    step?: UIR;

    /** [default:15] */
    @unit("min")
    default?: UIR;
  }

  /** Safe position */
  @inherit(r_2, w_1)
  @ext(0x82)
  model SafePosition {
    @minValue(0)
    @maxValue(3)
    @step(1)
    value: UIR;

    /** [min:0] */
    min?: UIR;

    /** [max:3] */
    max?: UIR;

    /** [step:1] */
    step?: UIR;

    /** [default:0] */
    default?: UIR;
  }

  enum Values_ZoneValve {
    Both: 0,
    Zone1: 1,
    Zone2: 2,
  }

  enum Values_ValveStatus {
    Error: 0,
    NotInitialized: 1,
    NotCalibrated: 2,
    Traveling: 3,
    InPosition: 4,
    Calibrating: 5,
  }

  enum Values_RunDirection {
    CW: 0,
    CCW: 1,
  }
}
