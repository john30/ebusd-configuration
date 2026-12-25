import "@ebusd/ebus-typespec";
import "./_templates.tsp";
using Ebus;
using Ebus.Num;
using Ebus.Dtm;
using Ebus.Str;
namespace Vaillant;

namespace Solsyshared_inc {
  // values the auroMATIC 620 remote unit (0x10) repeatedly sends to its own circuits

  /** default *uw */
  @write
  @passive
  @base(MF, 0x5)
  model uw {}

  /** system parameters */
  @inherit(uw)
  @ext(0x2b)
  model SetSysParams {
    /** maximum pre-shutdown time */
    preshutdowntime: minutes0;

    /** frost protection delay */
    frostprotectdelay: hours;

    /** flow temperature increase */
    tempincrease: calibration0;

    @maxLength(4)
    ign: IGN;
  }
}
