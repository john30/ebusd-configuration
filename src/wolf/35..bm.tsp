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

  /** Room comfort temperature setpoint */
  @id(0x5, 0)
  model Roomtempdesired is ReadonlyRegister<stemp10>;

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
}
