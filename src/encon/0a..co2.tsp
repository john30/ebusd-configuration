import "@ebusd/ebus-typespec";
import "./_templates.tsp";
using Ebus;
using Ebus.Num;
using Ebus.Dtm;
using Ebus.Str;
namespace Encon;

// @zz(0x0a)
namespace Co2 {
  // ## BRINK CO2 sensor
  // #
  // # This ebus config is based on information from https://gathering.tweakers.net/forum/list_messages/1979992
  // # The value and the limits were confirmed on real sensors: https://github.com/pvyleta/ebusd-brink-hru/issues/3
  // # Sensor 1 answers at 0a, the sensors 2 to 4 at 0b, 0d and 0e.
  // # Brink CO2 sensor

  /** default *r */
  model r {}

  /** default *w */
  @write
  model w {}
  // ### SENSOR DATA ####

  /** 40a100 */
  @id(MF, 0xa1)
  model SensorValue {
    /** Address */
    uir: UIR;

    uir_1: UIR;

    /** Value */
    @unit("ppm")
    uir_2: UIR;
  }

  /** default *r */
  @base(MF, 0x50)
  model r_1 {}

  /** default *w */
  @write
  @base(MF, 0x80)
  model w_1 {}

  /** 4080039103e8 */
  @inherit(r_1, w_1)
  @ext(0x91)
  model SensorUpperLimit {
    @minValue(0)
    @maxValue(2000)
    @step(10)
    @unit("ppm")
    value: UIR;

    /** [min:0] */
    @unit("ppm")
    min?: UIR;

    /** [max:2000] */
    @unit("ppm")
    max?: UIR;

    /** [step:10] */
    @unit("ppm")
    step?: UIR;

    /** [default:1000] */
    @unit("ppm")
    default?: UIR;
  }

  /** 4080039002bc */
  @inherit(r_1, w_1)
  @ext(0x90)
  model SensorLowerLimit {
    @minValue(0)
    @maxValue(2000)
    @step(10)
    @unit("ppm")
    value: UIR;

    /** [min:0] */
    @unit("ppm")
    min?: UIR;

    /** [max:2000] */
    @unit("ppm")
    max?: UIR;

    /** [step:10] */
    @unit("ppm")
    step?: UIR;

    /** [default:800] */
    @unit("ppm")
    default?: UIR;
  }
}
