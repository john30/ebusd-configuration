import "@ebusd/ebus-typespec";
import "./_templates.tsp";

using Ebus;
using Ebus.Num;
using Ebus.Dtm;
using Ebus.Str;

namespace Wolf;

/** Wolf Bedienmodul BM at slave 0x35, identifies with empty ID and SW 0x0204 */
@zz(0x35)
namespace bm {
  /** Room temperature at the BM */
  @id(0x11, 0)
  model Roomtemp is ReadonlyRegister<stemp10>;

  /** Room comfort temperature setpoint, write verified live on the bus: raising it makes the BM request heat immediately (boiler target follows within a minute) */
  @inherit(regr, regw_same)
  @id(0x5, 0)
  model Roomtempdesired {
    value: stemp10;
  }

  /** operating mode of the BM, verified by watching the display: 1=off, 2=time controlled auto, 3=continuous heating, 4=continuous setback, 5=hot water only */
  enum Values_opmode {
    off: 0x01,
    autoclock: 0x02,
    heat: 0x03,
    eco: 0x04,
    hwc_only: 0x05,
  }

  /** default *w for write to the same slave address (no source pendant) */
  @write
  @base(MF, 0x23, 0x00)
  model regw_same {}

  /** Operating mode (Programmwahl), write verified as sent to the same slave address without suffix */
  @inherit(regr, regw_same)
  @id(0x12, 0x1)
  model Opmode {
    @values(Values_opmode)
    value: UIN;
  }

  /** heating curve slope of the boiler circuit (A-params menu: 0-3.0, factory 1.2), write verified live: raising it raised the boiler target by ~2 K within a minute */
  @inherit(regr, regw_same)
  @id(0xe, 1)
  model Heatingcurve {
    @divisor(100)
    value: SIN;
  }

  /** room influence A00 in K/K (1-20, factory 4), write verified live by read-back */
  @inherit(regr, regw_same)
  @id(0xf, 1)
  model Roominfluence {
    @unit("K/K")
    value: UIN;
  }

  /** room sensor calibration A05 in K (-5 to +5, factory 0), write verified live by read-back */
  @inherit(regr, regw_same)
  @id(0x9, 1)
  model Roomsensoroffset {
    @unit("K")
    @divisor(10)
    value: SIN;
  }

  /** maximum pre-heating time A02 in min (0-180), write verified live by read-back */
  @inherit(regr, regw_same)
  @id(0x10, 1)
  model Preheatmaxtime {
    value: minutes;
  }

  /** pre-heating optimization A01. Reads verified; writes via eBUS are silently ignored by the BM (frames get ACKed but the value stays unchanged), so kept read-only */
  enum Values_preheat {
    off: 0x00,
    outdoor: 0x01,
    room: 0x02,
  }

  /** pre-heating optimization A01 (0=off, 1=outdoor temperature dependent, 2=room temperature dependent); writes via eBUS are silently ignored by the BM, so read-only */
  @inherit(regr)
  @id(0x3, 1)
  model Preheatmode {
    @values(Values_preheat)
    value: UIN;
  }
}
